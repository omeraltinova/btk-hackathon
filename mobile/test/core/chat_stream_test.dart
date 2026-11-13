import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:cuzdan_kocu/core/api/chat_stream_client.dart';
import 'package:cuzdan_kocu/core/models/chat_models.dart';

List<ChatEvent> _parseFixture(String name) {
  final raw = File('test/fixtures/sse/$name').readAsStringSync();
  return raw
      .replaceAll('\r\n', '\n')
      .split('\n\n')
      .map(parseSseBlock)
      .whereType<ChatEvent>()
      .toList(growable: false);
}

void main() {
  test('parses a delta block', () {
    final event = parseSseBlock(
      'event: delta\ndata: {"type": "delta", "conversation_id": "c1", "content": "Merhaba"}',
    );
    expect(event, isA<ChatDeltaEvent>());
    expect((event! as ChatDeltaEvent).content, 'Merhaba');
    expect(event.conversationId, 'c1');
  });

  test('ignores blocks without data and unknown event types', () {
    expect(parseSseBlock(': keep-alive'), isNull);
    expect(parseSseBlock('data: {"type": "future_event", "conversation_id": "c"}'), isNull);
    expect(parseSseBlock('data: not-json'), isNull);
  });

  test('parses a spending answer captured from the live backend', () {
    final events = _parseFixture('spending_summary.txt');
    expect(events.first, isA<ChatMessageStartEvent>());
    expect(events.whereType<ChatToolCallEvent>().map((e) => e.toolName), contains('get_spending'));
    expect(events.whereType<ChatToolResultEvent>(), isNotEmpty);
    expect(events.whereType<ChatDeltaEvent>(), isNotEmpty);
    expect(events.last, isA<ChatDoneEvent>());
  });

  test('exposes the chart spec of a monthly tool result', () {
    final events = _parseFixture('chart_monthly.txt');
    final charts = events
        .whereType<ChatToolResultEvent>()
        .map((event) => event.chart)
        .whereType<ChatChartSpec>()
        .toList(growable: false);
    expect(charts, isNotEmpty);
    expect(charts.first.type, 'monthly');
    expect(charts.first.data, isNotEmpty);
    expect(charts.first.data.first.valueFormatted, isNotEmpty);
  });

  test('parses an approval card request', () {
    final events = _parseFixture('approval_required.txt');
    final approval = events.whereType<ChatApprovalRequiredEvent>().single;
    expect(approval.approvalId, isNotEmpty);
    expect(approval.toolName, isNotEmpty);
    expect(approval.actionLabel, isNotEmpty);
  });

  test('builds the stream request body without null fields', () {
    const request = ChatStreamRequest(message: 'Merhaba', approvalId: 'a1', approvalDecision: 'approved');
    expect(request.toJson(), <String, dynamic>{
      'message': 'Merhaba',
      'approval_id': 'a1',
      'approval_decision': 'approved',
    });
  });
}
