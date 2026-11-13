import 'dart:convert';

import 'package:cuzdan_kocu/core/api/api_client.dart';
import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/models/auth.dart';
import 'package:cuzdan_kocu/models/chat.dart';
import 'package:cuzdan_kocu/models/transaction.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('ApiClient', () {
    test('decodes JSON and attaches the bearer token', () async {
      late http.Request captured;
      final client = ApiClient(
        baseUrl: 'http://test.local',
        httpClient: MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode({
              'id': 'u1',
              'email': 'a@b.com',
              'name': 'Ayşe',
              'role': 'parent',
              'finance_level': 'beginner',
              'is_demo': true,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
        tokenProvider: () => 'token-123',
      );

      final data = await client.get('/api/auth/me');
      expect(captured.headers['Authorization'], 'Bearer token-123');
      expect((data as Map<String, dynamic>)['name'], 'Ayşe');
    });

    test('maps backend detail into a Turkish ApiException', () async {
      final client = ApiClient(
        baseUrl: 'http://test.local',
        httpClient: MockClient(
          (request) async => http.Response(
            jsonEncode({'detail': 'Bu işlem için yetkin yok.'}),
            403,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );

      expect(
        () => client.get('/api/family'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.status, 'status', 403)
              .having((e) => e.message, 'message', 'Bu işlem için yetkin yok.'),
        ),
      );
    });

    test('parses SSE frames', () async {
      final client = ApiClient(
        baseUrl: 'http://test.local',
        httpClient: MockClient(
          (request) async => http.Response(
            'data: {"type":"delta","conversation_id":"c1","content":"Merhaba"}\n\n'
            'data: {"type":"done","conversation_id":"c1"}\n\n',
            200,
            headers: {'content-type': 'text/event-stream'},
          ),
        ),
      );

      final events = await client.streamPost('/api/chat/stream', {
        'message': 'selam',
      }).toList();
      expect(events.length, 2);
      expect(events.first['type'], 'delta');
      expect(events.last['type'], 'done');
    });
  });

  group('Models', () {
    test('AuthUser parses snake_case and derives role helpers', () {
      final user = AuthUser.fromJson({
        'id': 'u1',
        'email': 'elif@demo.cuzdan-kocu.app',
        'name': 'Elif Yılmaz',
        'role': 'child',
        'parent_id': 'p1',
        'family_id': 'f1',
        'birth_date': '2014-09-05',
        'age': 11,
        'age_status': 'minor',
        'finance_level': 'child',
        'is_demo': true,
      });
      expect(user.isChild, isTrue);
      expect(user.isMinor, isTrue);
      expect(user.roleLabel, 'Çocuk profili');
      expect(user.financeLevelLabel, 'Çocuk dili');
    });

    test('TransactionSummary parses envelopes and money strings', () {
      final summary = TransactionSummary.fromJson({
        'period_start': '2026-05-01T00:00:00Z',
        'period_end': '2026-05-18T00:00:00Z',
        'income': '45000.00',
        'expense': '21000.00',
        'balance': '24000.00',
        'previous_income': '42000.00',
        'previous_expense': '20000.00',
        'income_change_percent': '7.1',
        'expense_change_percent': '5.0',
        'category_totals': [
          {
            'category_id': 'c1',
            'category_name': 'Market',
            'amount': '5000.00',
            'percentage': '23.8',
          },
        ],
        'budgeted_month': '9000.00',
        'spent_month': '5000.00',
        'remaining_budget': '4000.00',
        'risky_category': null,
        'envelopes': [
          {
            'slug': 'market',
            'label': 'Market zarfı',
            'category_name': 'Market',
            'budget': '2800.00',
            'spent': '1400.00',
            'remaining': '1400.00',
            'days_left_in_month': 13,
            'safe_daily_amount': '107.69',
            'used_percent': '50.0',
            'status': 'safe',
            'is_savings_goal': false,
            'is_custom': false,
          },
        ],
      });
      expect(summary.income, '45000.00');
      expect(summary.categoryTotals.single.categoryName, 'Market');
      expect(summary.activeEnvelopes.single.label, 'Market zarfı');
      expect(summary.activeEnvelopes.single.progress, closeTo(0.5, 0.001));
    });

    test('TransactionUpdateInput sends explicit nulls to clear fields', () {
      final json = const TransactionUpdateInput(
        amount: '10.00',
        type: 'expense',
        categoryId: null,
        description: null,
        merchant: 'Migros',
        occurredAt: '2026-05-15T09:15:00Z',
      ).toJson();
      expect(json.containsKey('category_id'), isTrue);
      expect(json['category_id'], isNull);
      expect(json.containsKey('description'), isTrue);
      expect(json['description'], isNull);
      expect(json['amount'], '10.00');
    });

    test('ChatStreamEvent parses every documented event', () {
      expect(
        ChatStreamEvent.fromJson({
          'type': 'message_start',
          'conversation_id': 'c1',
        }),
        isA<MessageStartEvent>(),
      );
      expect(
        ChatStreamEvent.fromJson({
          'type': 'tool_call',
          'conversation_id': 'c1',
          'tool_name': 'get_spending',
          'input': {'days': 30},
        }),
        isA<ToolCallEvent>(),
      );
      expect(
        ChatStreamEvent.fromJson({
          'type': 'approval_required',
          'conversation_id': 'c1',
          'approval_id': 'a1',
          'tool_name': 'create_saving_goal',
          'action_label': 'Hedef oluştur',
          'summary': 'Market hedefi',
          'details': ['Limit 1000'],
          'input': {'amount': '1000'},
        }),
        isA<ApprovalRequiredEvent>(),
      );
      expect(
        ChatStreamEvent.fromJson({'type': 'unknown', 'conversation_id': 'c1'}),
        isNull,
      );
    });
  });
}
