import 'dart:async';
import 'dart:convert';

import 'package:cuzdan_kocu_mobile/core/api_client.dart';
import 'package:cuzdan_kocu_mobile/core/app_state.dart';
import 'package:cuzdan_kocu_mobile/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSseHttpClient extends http.BaseClient {
  _FakeSseHttpClient(this.chunks);

  final List<String> chunks;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final byteStream = Stream<List<int>>.fromIterable(
      chunks.map((String c) => utf8.encode(c)),
    );
    return http.StreamedResponse(byteStream, 200);
  }
}

void main() {
  group('SSE ChatStreamEvent & Attachment parsing', () {
    test('parses chunked SSE stream events including charts, reports, and approvals', () async {
      final sseChunks = <String>[
        'data: {"type":"message_start","conversation_id":"conv-42","role":"assistant"}\n\n',
        'data: {"type":"tool_call","conversation_id":"conv-42","tool_name":"visualize_spending","input":{"chart_type":"pie","days":30}}\n\n'
            'data: {"type":"tool_result","conversation_id":"conv-42","tool_name":"visualize_spending","result":{"total_amount_formatted":"3.200,00 ₺","chart":{"type":"pie","title":"Market ve Fatura","data":[{"label":"Market","value":2200,"value_formatted":"2.200,00 ₺"},{"label":"Fatura","value":1000,"value_formatted":"1.000,00 ₺"}]}}}\n\n',
        'data: {"type":"approval_req',
        'uired","conversation_id":"conv-42","approval_id":"app-9","tool_name":"create_saving_goal","action_label":"Birikim hedefi oluştur","summary":"Tatil için 5.000,00 ₺ hedef","details":["Hedef: 5.000,00 ₺"],"input":{}}\n\n',
        'data: {"type":"delta","conversation_id":"conv-42","content":"Onayını bekliyorum."}\n\n'
            'data: {"type":"done","conversation_id":"conv-42"}\n\n',
      ];

      final api = ApiClient(
        tokenResolver: ({required bool useActiveProfile}) => 'jwt-token',
        customBaseUrl: 'http://10.0.2.2:8000',
        httpClient: _FakeSseHttpClient(sseChunks),
      );

      final received = <ChatStreamEvent>[];
      await api.streamChat(
        message: 'Harcamalarımı grafikle göster',
        onEvent: received.add,
      );

      expect(received.length, 6);
      expect(received[0], isA<MessageStartEvent>());
      expect(received[1], isA<ToolCallEvent>());
      expect(received[2], isA<ToolResultEvent>());
      final chart = ChatChartSpec.tryExtract(
        (received[2] as ToolResultEvent).result,
      );
      expect(chart, isNotNull);
      expect(chart!.type, ChatChartType.pie);
      expect(chart.data.length, 2);

      expect(received[3], isA<ApprovalRequiredEvent>());
      expect(
        (received[3] as ApprovalRequiredEvent).approval.approvalId,
        'app-9',
      );
      expect((received[4] as DeltaStreamEvent).content, 'Onayını bekliyorum.');
      expect(received[5], isA<DoneStreamEvent>());
    });

    test('rewrites localhost and minio media URLs to configured Android emulator host', () {
      final api = ApiClient(
        tokenResolver: ({required bool useActiveProfile}) => 'jwt',
        customBaseUrl: 'http://10.0.2.2:8000',
      );

      expect(
        api.resolveMediaUrl('http://localhost:9000/receipts/a.jpg'),
        'http://10.0.2.2:9000/receipts/a.jpg',
      );
      expect(
        api.resolveMediaUrl('http://minio:9000/illustrations/b.png'),
        'http://10.0.2.2:9000/illustrations/b.png',
      );
      expect(
        api.resolveMediaUrl('/api/reports/r1/download'),
        'http://10.0.2.2:8000/api/reports/r1/download',
      );
    });
  });

  group('AppState family token scoping & KidLite auto-switch (İK-4..İK-8)', () {
    test('keeps parent token for family endpoints while using child token for active profile', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final state = AppState(prefs: prefs);

      const parentSession = TokenResponse(
        accessToken: 'parent-jwt',
        tokenType: 'bearer',
        expiresInDays: 7,
        user: AuthUser(
          id: 'p1',
          email: 'ebeveyn@demo.tr',
          name: 'Selin Yılmaz',
          role: UserRole.parent,
          parentId: null,
          familyId: 'fam-1',
          birthDate: '1986-04-12',
          age: 40,
          ageStatus: AgeStatus.adult,
          financeLevel: FinanceLevel.intermediate,
          isDemo: true,
        ),
      );

      const minorChildSession = TokenResponse(
        accessToken: 'child-jwt',
        tokenType: 'bearer',
        expiresInDays: 7,
        user: AuthUser(
          id: 'c1',
          email: 'cocuk@demo.tr',
          name: 'Efe Yılmaz',
          role: UserRole.child,
          parentId: 'p1',
          familyId: 'fam-1',
          birthDate: '2015-09-01',
          age: 11,
          ageStatus: AgeStatus.minor,
          financeLevel: FinanceLevel.child,
          isDemo: true,
        ),
      );

      await state.setAuthenticatedSession(parentSession);
      expect(state.isKidMode, isFalse);
      expect(state.canAccessFamily, isTrue);

      await state.switchActiveChildProfile(minorChildSession);
      expect(state.isKidMode, isTrue);
      expect(state.resolveBackendToken(useActiveProfile: true), 'child-jwt');
      expect(state.resolveBackendToken(useActiveProfile: false), 'parent-jwt');

      await state.clearActiveChildProfile();
      expect(state.isKidMode, isFalse);
      expect(state.resolveBackendToken(useActiveProfile: true), 'parent-jwt');
    });
  });
}
