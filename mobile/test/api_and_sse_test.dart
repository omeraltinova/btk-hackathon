import 'dart:convert';
import 'dart:typed_data';

import 'package:cuzdan_kocu/core/network/api_client.dart';
import 'package:cuzdan_kocu/core/network/api_error.dart';
import 'package:cuzdan_kocu/features/chat/widgets/chat_message_bubble.dart';
import 'package:cuzdan_kocu/models/chat_models.dart';
import 'package:cuzdan_kocu/state/voice_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('SSE Event Parser parity (7 event types)', () {
    test('parses message_start, delta, and done events', () {
      final start = ApiClient.parseSseBlock(
        'event: message_start\ndata: {"type":"message_start","conversation_id":"conv-1","role":"assistant"}',
      );
      expect(start, isA<ChatMessageStartEvent>());
      expect(start!.conversationId, 'conv-1');

      final delta = ApiClient.parseSseBlock(
        'data: {"type":"delta","conversation_id":"conv-1","content":"Merhaba "}',
      );
      expect(delta, isA<ChatDeltaEvent>());
      expect((delta! as ChatDeltaEvent).content, 'Merhaba ');

      final done = ApiClient.parseSseBlock(
        'data: {"type":"done","conversation_id":"conv-1"}',
      );
      expect(done, isA<ChatDoneEvent>());
    });

    test('parses tool_call, tool_result (with chart & DOCX report), image, and approval_required', () {
      final toolCall = ApiClient.parseSseBlock(
        'data: {"type":"tool_call","conversation_id":"c1","tool_name":"get_spending_summary","input":{"period":"this_month"}}',
      );
      expect(toolCall, isA<ChatToolCallEvent>());
      expect((toolCall! as ChatToolCallEvent).toolName, 'get_spending_summary');

      final toolResult = ApiClient.parseSseBlock(
        'data: {"type":"tool_result","conversation_id":"c1","tool_name":"generate_monthly_report","result":{"report_id":"r1","download_url":"/api/reports/r1/download","filename":"rapor.docx","title":"Mayıs 2026 Raporu","format":"docx","chart":{"type":"bar","title":"Kategoriler","data":[{"label":"Market","value":1250.5,"value_formatted":"1.250,50 ₺"}]}}}',
      );
      expect(toolResult, isA<ChatToolResultEvent>());
      final resMap = (toolResult! as ChatToolResultEvent).result;
      final chart = ChatChartSpec.tryExtract(resMap);
      expect(chart, isNotNull);
      expect(chart!.type, 'bar');
      expect(chart.data.first.valueFormatted, '1.250,50 ₺');

      final report = ChatReportAttachment.tryFromToolResult('att-1', resMap);
      expect(report, isNotNull);
      expect(report!.filename, 'rapor.docx');
      expect(report.downloadUrl, '/api/reports/r1/download');

      final image = ApiClient.parseSseBlock(
        'data: {"type":"image","conversation_id":"c1","image_url":"http://localhost:9000/img.png","alt_text":"Kumbara"}',
      );
      expect(image, isA<ChatImageEvent>());
      expect((image! as ChatImageEvent).altText, 'Kumbara');

      final approval = ApiClient.parseSseBlock(
        'data: {"type":"approval_required","conversation_id":"c1","approval_id":"ap-1","tool_name":"create_transaction","action_label":"İşlem ekle","summary":"Migros 450,00 ₺","details":["Kategori: Market"],"input":{"amount":"450.00"}}',
      );
      expect(approval, isA<ChatApprovalRequiredEvent>());
      final ap = approval! as ChatApprovalRequiredEvent;
      expect(ap.approvalId, 'ap-1');
      expect(ap.details, <String>['Kategori: Market']);
    });
  });

  group('ApiClient HTTP & Auth behavior', () {
    test('attaches Bearer token and maps Turkish error details', () async {
      String? seenAuth;
      final mockHttp = MockClient((request) async {
        seenAuth = request.headers['Authorization'];
        if (request.method == 'GET' && request.url.path == '/api/auth/me') {
          return http.Response(
            jsonEncode(<String, dynamic>{'id': 'u1', 'name': 'Ayşe'}),
            200,
            headers: <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        return http.Response(
          jsonEncode(<String, dynamic>{'detail': 'Mevcut şifre hatalı.'}),
          400,
          headers: <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      });

      final client = ApiClient(
        resolveBaseUrl: () => 'http://localhost:8000',
        resolveToken: ({bool useActiveProfile = true}) async => 'jwt-token-123',
        httpClient: mockHttp,
      );

      final res = await client.getJson('/api/auth/me') as Map<String, dynamic>;
      expect(seenAuth, 'Bearer jwt-token-123');
      expect(res['name'], 'Ayşe');

      await expectLater(
        () => client.deleteJson(
          '/api/auth/me',
          body: <String, dynamic>{'current_password': 'wrong'},
        ),
        throwsA(
          isA<ApiError>()
              .having((e) => e.status, 'status', 400)
              .having((e) => e.detail, 'detail', 'Mevcut şifre hatalı.'),
        ),
      );
    });
  });

  group('WAV PCM16 encoding & Coach Markdown sanitization', () {
    test('wraps PCM16 mono bytes in a valid 44-byte RIFF/WAVE header', () {
      final pcm = Uint8List.fromList(<int>[0, 1, 2, 3, 4, 5, 6, 7]);
      final wav = VoiceNotifier.wrapPcm16AsWav(
        pcm,
        sampleRate: 24000,
        channels: 1,
      );
      expect(wav.length, 44 + pcm.length);
      expect(ascii.decode(wav.sublist(0, 4)), 'RIFF');
      expect(ascii.decode(wav.sublist(8, 12)), 'WAVE');
      expect(ascii.decode(wav.sublist(12, 16)), 'fmt ');
      expect(ascii.decode(wav.sublist(36, 40)), 'data');
      final view = ByteData.sublistView(wav);
      expect(view.getUint32(24, Endian.little), 24000);
      expect(view.getUint16(22, Endian.little), 1);
      expect(view.getUint32(40, Endian.little), pcm.length);
    });

    test('strips inline Markdown images and raw /api/reports links', () {
      const raw =
          'Merhaba **Ayşe**!\n![Kumbara](http://localhost:9000/img.png)\n[Raporu indir](/api/reports/r1/download)\nÖzet hazır.';
      final sanitized = sanitizeCoachMarkdown(raw);
      expect(sanitized, contains('Merhaba **Ayşe**!'));
      expect(sanitized, contains('Özet hazır.'));
      expect(sanitized, isNot(contains('localhost:9000')));
      expect(sanitized, isNot(contains('/api/reports/r1/download')));
    });
  });
}
