import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuzdan_kocu_mobile/app.dart';
import 'package:cuzdan_kocu_mobile/core/format/tr_format.dart';
import 'package:cuzdan_kocu_mobile/data/models/chat_events.dart';
import 'package:cuzdan_kocu_mobile/features/auth/login_screen.dart';
import 'package:cuzdan_kocu_mobile/widgets/simple_markdown.dart';

void main() {
  group('TrFormat (Turkish money/date formatting)', () {
    test('parses backend decimal to kurus', () {
      expect(TrFormat.amountToKurus('1250.50'), 125050);
      expect(TrFormat.amountToKurus('0'), 0);
      expect(TrFormat.amountToKurus('-450.00'), -45000);
      expect(TrFormat.amountToKurus('247,50'), 24750);
      expect(TrFormat.amountToKurus('1.250,50'), 125050);
    });

    test('formats money as 1.250,50 ₺', () {
      expect(TrFormat.formatKurus(125050), '1.250,50 ₺');
      expect(TrFormat.formatKurus(50), '0,50 ₺');
      expect(TrFormat.formatKurus(-45000), '-450,00 ₺');
    });

    test('signed transaction amounts', () {
      expect(
        TrFormat.transactionAmount('100.00', 'income'),
        '100,00 ₺',
      );
      expect(
        TrFormat.transactionAmount('100.00', 'expense'),
        '-100,00 ₺',
      );
    });

    test('percent formatting', () {
      expect(TrFormat.percent(null), 'Karşılaştırma yok');
      expect(TrFormat.percent('12.5'), '+%12,5'.replaceAll('%12,5', '12,5%'));
      expect(TrFormat.percent('-3.0'), '-3%');
    });

    test('normalizes Turkish amount input', () {
      expect(TrFormat.normalizeAmountInput('1.250,50'), '1250.50');
      expect(TrFormat.amountInput('1250.50'), '1250,50');
      expect(TrFormat.isValidAmount('1250.50'), isTrue);
      expect(TrFormat.isValidAmount('1250,50'), isFalse);
    });

    test('initials', () {
      expect(TrFormat.initials('Ayşe Yılmaz'), 'AY');
      expect(TrFormat.initials('Kerem'), 'K');
    });
  });

  group('SSE chat event parsing', () {
    test('parses all event types', () {
      final ChatStreamEvent? start = parseSseBlock(
        'data: {"type":"message_start","conversation_id":"c1","role":"assistant"}',
      );
      expect(start, isA<MessageStartEvent>());

      final ChatStreamEvent? delta = parseSseBlock(
        'data: {"type":"delta","conversation_id":"c1","content":"Merhaba"}',
      );
      expect(delta, isA<DeltaEvent>());
      expect((delta as DeltaEvent).content, 'Merhaba');

      final ChatStreamEvent? toolCall = parseSseBlock(
        'data: {"type":"tool_call","conversation_id":"c1","tool_name":"get_spending","input":{}}',
      );
      expect(toolCall, isA<ToolCallEvent>());

      final ChatStreamEvent? chart = parseSseBlock(
        'data: {"type":"tool_result","conversation_id":"c1","tool_name":"visualize_spending",'
        '"result":{"chart":{"type":"pie","title":"Kategoriler","data":[{"label":"Market","value":4500,"value_formatted":"4.500,00 ₺"}]}}}',
      );
      expect(chart, isA<ToolResultEvent>());
      expect((chart as ToolResultEvent).chart, isNotNull);
      expect(chart.chart!.data.first.label, 'Market');

      final ChatStreamEvent? approval = parseSseBlock(
        'data: {"type":"approval_required","conversation_id":"c1","approval_id":"a1",'
        '"tool_name":"create_envelope_budget","action_label":"Zarf oluştur",'
        '"summary":"Market zarfı 5.000 ₺","details":["Aylık limit 5.000"],"input":{}}',
      );
      expect(approval, isA<ApprovalRequiredEvent>());

      final ChatStreamEvent? done = parseSseBlock(
        'data: {"type":"done","conversation_id":"c1"}',
      );
      expect(done, isA<DoneEvent>());
    });

    test('ignores malformed blocks', () {
      expect(parseSseBlock('data: not-json'), isNull);
      expect(parseSseBlock('event: ping'), isNull);
      expect(parseSseBlock(''), isNull);
    });

    test('multi-line data joins into one payload', () {
      // Two `data:` lines are joined with \n by the SSE spec; a payload split
      // across lines is only valid if the JSON itself stays parseable.
      final ChatStreamEvent? event = parseSseBlock(
        'data: {"type":"delta","conversation_id":"c1",\ndata: "content":"a"}',
      );
      expect(event, isA<DeltaEvent>());
      expect((event as DeltaEvent).content, 'a');
    });
  });

  group('SimpleMarkdown', () {
    testWidgets('renders bold, headers and bullets', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SimpleMarkdown(
              data: '## Başlık\n**Kalın** metin\n- madde bir\n- madde iki',
            ),
          ),
        ),
      );
      expect(find.text('Başlık'), findsOneWidget);
      expect(find.text('madde bir'), findsOneWidget);
      expect(find.text('madde iki'), findsOneWidget);
      expect(find.textContaining('Kalın'), findsOneWidget);
    });
  });

  group('Widget smoke', () {
    testWidgets('SimpleMarkdown empty input renders nothing fatal', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: SimpleMarkdown(data: '')),
        ),
      );
      expect(find.byType(SimpleMarkdown), findsOneWidget);
    });

    testWidgets('app boots to login screen when unauthenticated', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await tester.pumpWidget(const ProviderScope(child: CuzdanKocuApp()));
      // Let the session resolve (SharedPreferences mock) and the router
      // redirect to /login run.
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.byType(LoginScreen), findsOneWidget);
    });
  });
}
