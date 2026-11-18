import 'dart:async';
import 'dart:convert';

import 'package:cuzdan_kocu_mobile/app.dart';
import 'package:cuzdan_kocu_mobile/core/app_state.dart';
import 'package:cuzdan_kocu_mobile/core/theme.dart';
import 'package:cuzdan_kocu_mobile/models/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class _MockBackendClient extends http.BaseClient {
  final List<Map<String, Object?>> chatPostBodies = <Map<String, Object?>>[];

  static const Map<String, Object?> parentUserJson = <String, Object?>{
    'id': 'parent-1',
    'email': 'selin@demo.tr',
    'name': 'Selin Yılmaz',
    'role': 'parent',
    'parent_id': null,
    'family_id': 'fam-1',
    'birth_date': '1986-03-10',
    'age': 40,
    'age_status': 'adult',
    'finance_level': 'intermediate',
    'is_demo': true,
  };

  static const Map<String, Object?> minorChildUserJson = <String, Object?>{
    'id': 'child-1',
    'email': 'efe@demo.tr',
    'name': 'Efe Yılmaz',
    'role': 'child',
    'parent_id': 'parent-1',
    'family_id': 'fam-1',
    'birth_date': '2015-05-01',
    'age': 11,
    'age_status': 'minor',
    'finance_level': 'child',
    'is_demo': true,
  };

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final path = request.url.path;
    final method = request.method;

    if (method == 'POST' && path == '/api/chat/stream') {
      if (request is http.Request && request.body.isNotEmpty) {
        final decoded = jsonDecode(request.body) as Map<String, Object?>;
        chatPostBodies.add(decoded);
        final isApproval = decoded['approval_decision'] != null;
        final events = isApproval
            ? <String>[
                'data: {"type":"message_start","conversation_id":"conv-1","role":"assistant"}\n\n',
                'data: {"type":"delta","conversation_id":"conv-1","content":"Hedef onaylandı ve kaydedildi."}\n\n',
                'data: {"type":"done","conversation_id":"conv-1"}\n\n',
              ]
            : <String>[
                'data: {"type":"message_start","conversation_id":"conv-1","role":"assistant"}\n\n',
                'data: {"type":"approval_required","conversation_id":"conv-1","approval_id":"ap-1","tool_name":"create_saving_goal","action_label":"Birikim hedefi oluştur","summary":"Bayram için 1.000,00 ₺ hedef","details":["Tutar: 1.000,00 ₺"],"input":{}}\n\n',
                'data: {"type":"delta","conversation_id":"conv-1","content":"Hedefi oluşturmam için onaylar mısın?"}\n\n',
                'data: {"type":"done","conversation_id":"conv-1"}\n\n',
              ];
        return http.StreamedResponse(
          Stream<List<int>>.fromIterable(events.map(utf8.encode)),
          200,
        );
      }
    }

    Object responseJson = const <Object>[];

    if (path == '/api/auth/demo-accounts') {
      responseJson = <Map<String, Object?>>[
        <String, Object?>{
          'email': 'selin@demo.tr',
          'password': 'demo-password',
          'name': 'Selin Yılmaz',
          'role': 'parent',
          'age': 40,
          'age_status': 'adult',
          'finance_level': 'intermediate',
          'family_label': 'Yılmaz Ailesi',
          'tagline': 'Aile bütçesi ve zarf takibi',
        },
        <String, Object?>{
          'email': 'efe@demo.tr',
          'password': 'demo-password',
          'name': 'Efe Yılmaz',
          'role': 'child',
          'age': 11,
          'age_status': 'minor',
          'finance_level': 'child',
          'family_label': 'Yılmaz Ailesi',
          'tagline': 'Mini Cüzdan ve kumbara rozetleri',
        },
      ];
    } else if (path == '/api/auth/login') {
      responseJson = <String, Object?>{
        'access_token': 'jwt-parent',
        'token_type': 'bearer',
        'expires_in_days': 7,
        'user': parentUserJson,
      };
    } else if (path == '/api/recurring/materialize') {
      responseJson = <String, Object?>{'created': 0};
    } else if (path == '/api/transactions/summary') {
      responseJson = <String, Object?>{
        'period_start': '2026-05-01T00:00:00Z',
        'period_end': '2026-05-31T23:59:59Z',
        'income': '42500.00',
        'expense': '14250.50',
        'balance': '28249.50',
        'previous_income': '40000.00',
        'previous_expense': '15000.00',
        'income_change_percent': '6.25',
        'expense_change_percent': '-5.0',
        'category_totals': <Map<String, Object?>>[
          <String, Object?>{
            'category_id': 'cat-market',
            'category_name': 'Market',
            'amount': '6250.50',
            'percentage': '43.8',
          },
          <String, Object?>{
            'category_id': 'cat-fatura',
            'category_name': 'Fatura',
            'amount': '2200.00',
            'percentage': '15.4',
          },
        ],
        'budgeted_month': '12000.00',
        'spent_month': '8450.50',
        'remaining_budget': '3549.50',
        'risky_category': null,
        'envelopes': <Map<String, Object?>>[
          <String, Object?>{
            'slug': 'market',
            'label': 'Market',
            'category_name': 'Market',
            'budget': '7000.00',
            'spent': '6250.50',
            'remaining': '749.50',
            'days_left_in_month': 15,
            'safe_daily_amount': '49.96',
            'used_percent': '89.3',
            'status': 'watch',
            'is_savings_goal': false,
            'is_custom': false,
          },
        ],
      };
    } else if (path == '/api/transactions') {
      responseJson = <Map<String, Object?>>[
        <String, Object?>{
          'id': 'tx-1',
          'user_id': 'parent-1',
          'amount': '1250.50',
          'type': 'expense',
          'category_id': 'cat-market',
          'subscription_id': null,
          'description': 'Haftalık alışveriş',
          'merchant': 'Migros',
          'occurred_at': '2026-05-10T12:00:00Z',
          'source': 'receipt_ocr',
          'receipt_image_url': null,
        },
      ];
    } else if (path == '/api/categories') {
      responseJson = <Map<String, Object?>>[
        <String, Object?>{
          'id': 'cat-market',
          'user_id': null,
          'name': 'Market',
          'icon': null,
          'parent_id': null,
          'budget_monthly': null,
        },
        <String, Object?>{
          'id': 'cat-maas',
          'user_id': null,
          'name': 'Maaş',
          'icon': null,
          'parent_id': null,
          'budget_monthly': null,
        },
      ];
    } else if (path == '/api/subscriptions') {
      responseJson = const <Object>[];
    } else if (path == '/api/saving-goals') {
      responseJson = <Map<String, Object?>>[
        <String, Object?>{
          'id': 'goal-1',
          'user_id': 'parent-1',
          'goal_type': 'accumulation',
          'category_id': null,
          'category_name': 'Genel',
          'title': 'Yaz Tatili Kumbarası',
          'baseline_amount': '0.00',
          'target_spending_amount': '0.00',
          'target_saving_amount': '10000.00',
          'target_amount': '10000.00',
          'current_amount': '5500.00',
          'monthly_contribution': '1500.00',
          'start_date': '2026-01-01',
          'end_date': '2026-08-01',
          'status': 'active',
          'strategy': null,
          'created_by': 'manual',
        },
      ];
    } else if (path.endsWith('/progress')) {
      responseJson = <String, Object?>{
        'goal': <String, Object?>{
          'id': 'goal-1',
          'user_id': 'parent-1',
          'goal_type': 'accumulation',
          'category_id': null,
          'category_name': 'Genel',
          'title': 'Yaz Tatili Kumbarası',
          'baseline_amount': '0.00',
          'target_spending_amount': '0.00',
          'target_saving_amount': '10000.00',
          'target_amount': '10000.00',
          'current_amount': '5500.00',
          'monthly_contribution': '1500.00',
          'start_date': '2026-01-01',
          'end_date': '2026-08-01',
          'status': 'active',
          'strategy': null,
          'created_by': 'manual',
        },
        'actual_spending': '0.00',
        'saved_amount': '5500.00',
        'remaining_limit': '0.00',
        'remaining_amount': '4500.00',
        'progress_percent': '55.0',
        'expected_spending_to_date': '0.00',
        'status_label': 'on_track',
        'tactics': <String>['Maaş günü otomatik 1.500,00 ₺ ayır.'],
      };
    } else if (path == '/api/insights') {
      responseJson = <Map<String, Object?>>[
        <String, Object?>{
          'id': 'ins-1',
          'user_id': 'parent-1',
          'insight_type': 'budget_watch',
          'title': 'Market zarfı %89 seviyesinde',
          'content': 'Ay sonuna kadar günlük güvenli limitin 49,96 ₺.',
          'severity': 'warning',
          'action_label': 'Zarfları incele',
          'is_dismissed': false,
          'created_at': '2026-05-12T10:00:00Z',
          'updated_at': '2026-05-12T10:00:00Z',
        },
      ];
    } else if (path == '/api/conversations') {
      responseJson = const <Object>[];
    } else if (path == '/api/memory') {
      responseJson = const <Object>[];
    }

    final encoded = utf8.encode(jsonEncode(responseJson));
    return http.StreamedResponse(
      Stream<List<int>>.value(encoded),
      200,
      headers: const <String, String>{'content-type': 'application/json'},
    );
  }
}

void main() {
  setUp(() {
    CuzdanTheme.useGoogleFonts = false;
  });

  testWidgets(
    'Login screen renders demo profiles and logs into Turkish Adult Dashboard cleanly',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      SharedPreferences.setMockInitialValues(<String, Object>{
        'cuzdan-kocu.onboarding-tour': 'skipped',
      });
      final prefs = await SharedPreferences.getInstance();
      final mockHttp = _MockBackendClient();
      final appState = AppState(prefs: prefs, httpClient: mockHttp);

      await tester.pumpWidget(CuzdanKocuApp(state: appState));
      await tester.pumpAndSettle();

      expect(find.text('Cüzdan Koçu'), findsOneWidget);
      expect(find.text('Tek dokunuşla dene'), findsOneWidget);
      expect(find.textContaining('Selin Yılmaz'), findsOneWidget);

      // Scroll to parent demo profile on mobile viewport and tap to log in.
      final selinFinder = find.textContaining('Selin Yılmaz');
      await tester.ensureVisible(selinFinder);
      await tester.pumpAndSettle();
      await tester.tap(selinFinder);
      await tester.pumpAndSettle();

      expect(find.text('Aylık ev defteri'), findsOneWidget);
      expect(find.text('Market zarfı %89 seviyesinde'), findsOneWidget);

      await tester.drag(find.byType(ListView).first, const Offset(0, -360));
      await tester.pumpAndSettle();

      expect(find.text('42.500,00 ₺'), findsOneWidget);
      expect(find.text('14.250,50 ₺'), findsOneWidget);
    },
  );

  testWidgets(
    'KidLite mode activates automatically for minor child profile (Mini Cüzdan)',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final mockHttp = _MockBackendClient();
      final appState = AppState(prefs: prefs, httpClient: mockHttp);

      await appState.setAuthenticatedSession(
        TokenResponse(
          accessToken: 'jwt-parent',
          tokenType: 'bearer',
          expiresInDays: 7,
          user: AuthUser.fromJson(_MockBackendClient.parentUserJson),
        ),
      );
      await appState.switchActiveChildProfile(
        TokenResponse(
          accessToken: 'jwt-child',
          tokenType: 'bearer',
          expiresInDays: 7,
          user: AuthUser.fromJson(_MockBackendClient.minorChildUserJson),
        ),
      );

      await tester.pumpWidget(CuzdanKocuApp(state: appState));
      await tester.pumpAndSettle();

      expect(find.text('Mini Cüzdan'), findsOneWidget);
      expect(find.text('Aile profili: Efe Yılmaz'), findsOneWidget);
      expect(find.text('Cüzdanım'), findsOneWidget);
      expect(find.text('Hareketler'), findsOneWidget);
      expect(find.text('Hedefim'), findsOneWidget);
      expect(find.text('KAZANDIĞIN ROZETLER'), findsOneWidget);
    },
  );

  testWidgets(
    'Chat streams SSE approval card, sends approval decision, and protects demo account deletion',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      SharedPreferences.setMockInitialValues(<String, Object>{
        'cuzdan-kocu.onboarding-tour': 'completed',
      });
      final prefs = await SharedPreferences.getInstance();
      final mockHttp = _MockBackendClient();
      final appState = AppState(prefs: prefs, httpClient: mockHttp);

      await appState.setAuthenticatedSession(
        TokenResponse(
          accessToken: 'jwt-parent',
          tokenType: 'bearer',
          expiresInDays: 7,
          user: AuthUser.fromJson(_MockBackendClient.parentUserJson),
        ),
      );

      await tester.pumpWidget(CuzdanKocuApp(state: appState));
      await tester.pumpAndSettle();

      // Navigate to Chat via bottom bar.
      await tester.tap(find.text('Sohbet'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('chat-message-input')),
        'Bayram için 1000 TL hedef kur',
      );
      await tester.tap(find.byKey(const Key('chat-send-button')));
      await tester.pumpAndSettle();

      // Inline approval card should appear!
      expect(find.text('Birikim hedefi oluştur'), findsOneWidget);
      expect(find.text('Onayla'), findsOneWidget);

      await tester.tap(find.text('Onayla'));
      await tester.pumpAndSettle();

      expect(mockHttp.chatPostBodies.length, 2);
      expect(mockHttp.chatPostBodies[1]['approval_id'], 'ap-1');
      expect(mockHttp.chatPostBodies[1]['approval_decision'], 'approved');
      expect(
        (mockHttp.chatPostBodies[1]['message'] as String).isNotEmpty,
        isTrue,
      );
      expect(find.text('Hedef onaylandı ve kaydedildi.'), findsOneWidget);

      // Navigate to Account and verify demo delete button is disabled (İK-13).
      appState.navigateTo(AppDestination.account);
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView).first, const Offset(0, -800));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, -800));
      await tester.pumpAndSettle();

      final deleteBtn = tester.widget<ButtonStyleButton>(
        find.byKey(const Key('delete-account-button')),
      );
      expect(deleteBtn.onPressed, isNull);
    },
  );

  testWidgets(
    'Transactions, Income/Expense, Goals, Envelopes, and Learn screens render cleanly on mobile',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      SharedPreferences.setMockInitialValues(<String, Object>{
        'cuzdan-kocu.onboarding-tour': 'completed',
      });
      final prefs = await SharedPreferences.getInstance();
      final mockHttp = _MockBackendClient();
      final appState = AppState(prefs: prefs, httpClient: mockHttp);

      await appState.setAuthenticatedSession(
        TokenResponse(
          accessToken: 'jwt-parent',
          tokenType: 'bearer',
          expiresInDays: 7,
          user: AuthUser.fromJson(_MockBackendClient.parentUserJson),
        ),
      );

      await tester.pumpWidget(CuzdanKocuApp(state: appState));
      await tester.pumpAndSettle();

      // Transactions tab -> switch to Gelir / Gider.
      await tester.tap(find.text('İşlemler'));
      await tester.pumpAndSettle();
      expect(find.text('Tek seferlik'), findsOneWidget);

      await tester.tap(find.text('Gelir / Gider'));
      await tester.pumpAndSettle();
      expect(find.text('Gider dağılımı ve geçmiş'), findsOneWidget);

      // Goals tab -> switch to Zarflar.
      await tester.tap(find.text('Hedefler'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, -550));
      await tester.pumpAndSettle();
      expect(find.text('Yaz Tatili Kumbarası'), findsWidgets);

      await tester.tap(find.text('Zarflar'));
      await tester.pumpAndSettle();
      expect(find.text('Kategoriye aylık üst limit belirle'), findsOneWidget);

      // Learn tab.
      await tester.tap(find.text('Dersler'));
      await tester.pumpAndSettle();
      expect(
        find.text('Seviyene göre ders seç, sohbette başlat'),
        findsOneWidget,
      );
    },
  );
}
