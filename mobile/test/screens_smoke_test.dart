import 'dart:convert';

import 'package:cuzdan_kocu/core/api/api_client.dart';
import 'package:cuzdan_kocu/core/storage/token_store.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/theme/app_theme.dart';
import 'package:cuzdan_kocu/screens/account/account_screen.dart';
import 'package:cuzdan_kocu/screens/account/memory_screen.dart';
import 'package:cuzdan_kocu/screens/chat/chat_history_screen.dart';
import 'package:cuzdan_kocu/screens/chat/chat_screen.dart';
import 'package:cuzdan_kocu/screens/family/family_screen.dart';
import 'package:cuzdan_kocu/screens/goals/goals_screen.dart';
import 'package:cuzdan_kocu/screens/income_expense/income_expense_screen.dart';
import 'package:cuzdan_kocu/screens/learn/learn_screen.dart';
import 'package:cuzdan_kocu/screens/shell/shell_controller.dart';
import 'package:cuzdan_kocu/screens/transactions/transactions_screen.dart';
import 'package:cuzdan_kocu/services/api_service.dart';
import 'package:cuzdan_kocu/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object body, {int status = 200}) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _parentUser() => {
  'id': 'parent-1',
  'email': 'ayse@demo.cuzdan-kocu.app',
  'name': 'Ayşe Yılmaz',
  'role': 'parent',
  'parent_id': null,
  'family_id': 'family-1',
  'birth_date': '1988-01-01',
  'age': 38,
  'age_status': 'adult',
  'finance_level': 'beginner',
  'is_demo': true,
};

Map<String, dynamic> _summary() => {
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
      'category_id': 'cat-market',
      'category_name': 'Market',
      'amount': '5000.00',
      'percentage': '23.8',
    },
  ],
  'budgeted_month': '9000.00',
  'spent_month': '5000.00',
  'remaining_budget': '4000.00',
  'risky_category': {
    'slug': 'market',
    'label': 'Market zarfı',
    'category_name': 'Market',
    'budget': '2800.00',
    'spent': '2500.00',
    'remaining': '300.00',
    'used_percent': '89.3',
  },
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
};

Future<AppState> _loggedInState() async {
  SharedPreferences.setMockInitialValues({'cuzdan.onboardingSeen': true});
  final store = await TokenStore.create();
  final handler = MockClient((request) async {
    final path = request.url.path;
    if (path == '/api/auth/login') {
      return _json({
        'access_token': 'parent-token',
        'token_type': 'bearer',
        'expires_in_days': 7,
        'user': _parentUser(),
      });
    }
    if (path == '/api/auth/me') return _json(_parentUser());
    if (path == '/api/recurring/materialize') return _json({'created': 0});
    if (path == '/api/transactions/summary') return _json(_summary());
    if (path == '/api/transactions') {
      return _json([
        {
          'id': 'tx-1',
          'user_id': 'parent-1',
          'amount': '247.50',
          'type': 'expense',
          'category_id': 'cat-market',
          'subscription_id': null,
          'description': 'Haftalık market',
          'merchant': 'Migros',
          'occurred_at': '2026-05-15T09:15:00Z',
          'source': 'manual',
          'receipt_image_url': null,
        },
      ]);
    }
    if (path == '/api/categories') {
      return _json([
        {
          'id': 'cat-market',
          'user_id': null,
          'name': 'Market',
          'icon': 'basket',
          'parent_id': null,
          'budget_monthly': null,
        },
      ]);
    }
    if (path == '/api/subscriptions') return _json([]);
    if (path == '/api/saving-goals') return _json([]);
    if (path == '/api/insights') return _json([]);
    if (path == '/api/insights/refresh') return _json([]);
    if (path == '/api/conversations') return _json([]);
    if (path == '/api/memory') return _json([]);
    if (path == '/api/family') {
      return _json([
        {
          ..._parentUser(),
          'created_at': '2026-05-01T00:00:00Z',
          'updated_at': '2026-05-01T00:00:00Z',
        },
      ]);
    }
    if (path == '/api/family/overview') {
      return _json({
        'period_start': '2026-05-01T00:00:00Z',
        'period_end': '2026-05-18T00:00:00Z',
        'total_income': '45000.00',
        'total_expense': '21000.00',
        'total_balance': '24000.00',
        'total_recurring_monthly': '1200.00',
        'members': [
          {
            'user_id': 'parent-1',
            'name': 'Ayşe Yılmaz',
            'role': 'parent',
            'birth_date': '1988-01-01',
            'age': 38,
            'age_status': 'adult',
            'income': '45000.00',
            'expense': '21000.00',
            'balance': '24000.00',
            'expense_share_percent': '100.0',
            'recurring_monthly': '1200.00',
            'recurring_count': 2,
            'transaction_count': 9,
            'receipt_transaction_count': 1,
            'latest_transaction_at': '2026-05-15T09:15:00Z',
            'latest_transaction_merchant': 'Migros',
            'latest_transaction_amount': '247.50',
            'latest_transaction_type': 'expense',
            'category_breakdown': [
              {
                'category_id': 'cat-market',
                'category_name': 'Market',
                'amount': '5000.00',
                'share_percent': '23.8',
              },
            ],
          },
        ],
      });
    }
    return _json({'detail': 'Test sunucusunda bu yol yok.'}, status: 404);
  });
  final api = ApiService(
    ApiClient(baseUrl: 'http://test.local', httpClient: handler),
    ApiClient(baseUrl: 'http://test.local', httpClient: handler),
  );
  final state = AppState(api: api, store: store, refreshBus: RefreshBus());
  await state.login('ayse@demo.cuzdan-kocu.app', 'demo123');
  return state;
}

Future<void> _pumpScreen(WidgetTester tester, Widget screen) async {
  final state = await _loggedInState();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: state),
        ChangeNotifierProvider<RefreshBus>.value(value: state.refreshBus),
      ],
      child: MaterialApp(
        theme: AppTheme.build(AppPalette.light),
        home: Scaffold(body: screen),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    320,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('transactions screen renders entry modes and ledger', (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      TransactionsScreen(controller: ShellController(), onOpenChat: () {}),
    );
    expect(find.text('Gelir, gider ve tekrarlayanlar'), findsOneWidget);
    expect(find.text('Tek seferlik'), findsOneWidget);
    expect(find.text('Tekrarlayan'), findsOneWidget);
    expect(find.text('Fiş tara'), findsOneWidget);
    expect(find.text('Tek seferlik kayıt'), findsOneWidget);
  });

  testWidgets('goals screen renders goals and envelopes surfaces', (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      GoalsScreen(controller: ShellController(), onOpenChat: () {}),
    );
    expect(find.text('Birikim ve tasarruf planları'), findsOneWidget);
    expect(find.text('Yeni hedef'), findsOneWidget);
    expect(find.text('Hedefler'), findsOneWidget);
    expect(find.text('Zarflar'), findsOneWidget);
  });

  testWidgets('learn screen renders weekly quiz and catalog', (tester) async {
    await _pumpScreen(tester, LearnScreen(onOpenChat: () {}));
    expect(find.text('Finans Okulu'), findsWidgets);
    expect(find.text('Bu haftanın sorusu'), findsOneWidget);
    expect(find.text('Özel ders iste'), findsOneWidget);
  });

  testWidgets('family screen renders parent overview and members', (
    tester,
  ) async {
    await _pumpScreen(tester, const FamilyScreen());
    expect(find.text('Aile finans özeti'), findsOneWidget);
    await _scrollTo(tester, find.text('Yeni profil ekle'));
    expect(find.text('Yeni profil ekle'), findsOneWidget);
    await _scrollTo(tester, find.text('Aile üyeleri'));
    expect(find.text('Aile üyeleri'), findsOneWidget);
    expect(find.text('Ayşe Yılmaz'), findsWidgets);
  });

  testWidgets('account screen renders profile, export and danger zone', (
    tester,
  ) async {
    await _pumpScreen(tester, const AccountScreen());
    expect(find.text('Hesap bilgileri'), findsOneWidget);
    await _scrollTo(tester, find.text('Verilerimi indir (ZIP)'));
    expect(find.text('Verilerimi indir (ZIP)'), findsOneWidget);
    expect(find.text('Koç hafızasını gör'), findsOneWidget);
    await _scrollTo(tester, find.text('Hesabımı sil'));
    expect(find.text('Hesabımı sil'), findsOneWidget);
  });

  testWidgets('income-expense screen renders range and analysis', (
    tester,
  ) async {
    await _pumpScreen(tester, const IncomeExpenseScreen());
    expect(find.text('Gelir ve giderleri ayrı ayrı incele.'), findsOneWidget);
    expect(find.text('Tarih aralığı'), findsOneWidget);
    await _scrollTo(tester, find.text('Son 6 ay'));
    expect(find.text('Son 6 ay'), findsOneWidget);
    await _scrollTo(tester, find.text('Düzenli ödeme geçmişi'));
    expect(find.text('Düzenli ödeme geçmişi'), findsOneWidget);
  });

  testWidgets('chat screen renders empty coach state', (tester) async {
    await _pumpScreen(tester, ChatScreen(controller: ShellController()));
    expect(find.text('Konuşma masası'), findsOneWidget);
    expect(find.text('Koç akışı hazır'), findsOneWidget);
    expect(find.text('Bu ay markete ne kadar harcadım?'), findsOneWidget);
  });

  testWidgets('chat history and memory screens render empty states', (
    tester,
  ) async {
    await _pumpScreen(tester, const ChatHistoryScreen());
    expect(find.text('Sohbet geçmişin'), findsOneWidget);
    expect(find.text('Henüz sohbet yok'), findsOneWidget);

    await _pumpScreen(tester, const MemoryScreen());
    expect(find.text('Koç senin için neleri hatırlıyor?'), findsOneWidget);
    expect(find.text('Henüz kayıt yok'), findsOneWidget);
  });
}
