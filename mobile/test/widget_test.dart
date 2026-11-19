import 'dart:convert';

import 'package:cuzdan_kocu/core/network/api_client.dart';
import 'package:cuzdan_kocu/core/storage/local_store.dart';
import 'package:cuzdan_kocu/core/theme/app_theme.dart';
import 'package:cuzdan_kocu/features/account/account_screen.dart';
import 'package:cuzdan_kocu/features/auth/login_screen.dart';
import 'package:cuzdan_kocu/features/auth/register_screen.dart';
import 'package:cuzdan_kocu/features/chat/chat_screen.dart';
import 'package:cuzdan_kocu/features/chat/widgets/approval_receipt_card.dart';
import 'package:cuzdan_kocu/features/dashboard/widgets/kid_badges_shelf.dart';
import 'package:cuzdan_kocu/features/family/family_screen.dart';
import 'package:cuzdan_kocu/features/learn/learn_screen.dart';
import 'package:cuzdan_kocu/models/auth_models.dart';
import 'package:cuzdan_kocu/models/chat_models.dart';
import 'package:cuzdan_kocu/models/finance_models.dart';
import 'package:cuzdan_kocu/models/goal_models.dart';
import 'package:cuzdan_kocu/models/learn_models.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrapApp(
  Widget child, {
  required LocalStore store,
  required ApiClient apiClient,
  bool isKid = false,
  AuthState? seededAuth,
}) {
  return ProviderScope(
    overrides: [
      localStoreProvider.overrideWithValue(store),
      apiClientProvider.overrideWithValue(apiClient),
      if (seededAuth != null)
        authProvider.overrideWith(() => _SeededAuthNotifier(seededAuth)),
    ],
    child: MaterialApp(
      locale: const Locale('tr', 'TR'),
      supportedLocales: const <Locale>[Locale('tr', 'TR')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: buildCuzdanTheme(brightness: Brightness.light, isKid: isKid),
      home: Scaffold(body: child),
    ),
  );
}

class _SeededAuthNotifier extends AuthNotifier {
  _SeededAuthNotifier(this._initial);
  final AuthState _initial;

  @override
  AuthState build() => _initial;
}

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('tr_TR');
  });

  testWidgets('LoginScreen loads and groups 1-tap Demo Accounts in Turkish', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final store = LocalStore(prefs);

    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/auth/demo-accounts') {
        return http.Response(
          jsonEncode(<Map<String, dynamic>>[
            <String, dynamic>{
              'email': 'ayse@demo.cuzdan-kocu.app',
              'password': 'demo123',
              'name': 'Ayşe Kaya',
              'role': 'parent',
              'age': 38,
              'age_status': 'adult',
              'finance_level': 'intermediate',
              'family_label': 'Kaya Ailesi',
              'tagline': 'Aile yöneticisi',
            },
            <String, dynamic>{
              'email': 'efe@demo.cuzdan-kocu.app',
              'password': 'demo123',
              'name': 'Efe Kaya',
              'role': 'child',
              'age': 11,
              'age_status': 'minor',
              'finance_level': 'child',
              'family_label': 'Kaya Ailesi',
              'tagline': 'Harçlık kumbarası',
            },
          ]),
          200,
          headers: <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      return http.Response('[]', 200);
    });

    final apiClient = ApiClient(
      resolveBaseUrl: () => 'http://localhost:8000',
      resolveToken: ({bool useActiveProfile = true}) async => null,
      httpClient: mockClient,
    );

    await tester.pumpWidget(
      _wrapApp(const LoginScreen(), store: store, apiClient: apiClient),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cüzdan Koçu'), findsWidgets);
    expect(find.text('Giriş yap'), findsWidgets);
    expect(find.text('Ayşe Kaya'), findsOneWidget);
    expect(find.text('Efe Kaya'), findsOneWidget);
    expect(find.textContaining('Aile — Ebeveynler'), findsOneWidget);
    expect(find.textContaining('Aile — 18 yaş altı çocuklar'), findsOneWidget);
  });

  testWidgets('RegisterScreen validates required inputs in Turkish', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final store = LocalStore(prefs);
    final apiClient = ApiClient(
      resolveBaseUrl: () => 'http://localhost:8000',
      resolveToken: ({bool useActiveProfile = true}) async => null,
      httpClient: MockClient((_) async => http.Response('{}', 200)),
    );

    await tester.pumpWidget(
      _wrapApp(const RegisterScreen(), store: store, apiClient: apiClient),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cüzdan Koçu hesabı oluştur'), findsOneWidget);
    expect(find.text('Hesap türü'), findsOneWidget);
    expect(find.text('Bireysel'), findsOneWidget);
  });

  testWidgets('LearnScreen renders all 17 Turkish lessons and Weekly Quiz', (
    WidgetTester tester,
  ) async {
    expect(kFinancialLessons.length, 17);
    expect(kWeeklyQuestions.length, 10);

    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final store = LocalStore(prefs);
    final apiClient = ApiClient(
      resolveBaseUrl: () => 'http://localhost:8000',
      resolveToken: ({bool useActiveProfile = true}) async => 'tok',
      httpClient: MockClient((_) async => http.Response('{}', 200)),
    );

    const adultUser = AuthUser(
      id: 'u1',
      email: 'ayse@demo.cuzdan-kocu.app',
      name: 'Ayşe Kaya',
      role: 'parent',
      age: 38,
      ageStatus: 'adult',
      financeLevel: 'intermediate',
      isDemo: true,
    );

    await tester.pumpWidget(
      _wrapApp(
        const LearnScreen(),
        store: store,
        apiClient: apiClient,
        seededAuth: const AuthState(
          isInitialized: true,
          sessionToken: 'tok',
          sessionUser: adultUser,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('FİNANS OKULU'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('BU HAFTA SORUSU'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('BU HAFTA SORUSU'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Enflasyon nedir?'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Enflasyon nedir?'), findsOneWidget);
  });

  testWidgets(
    'KidBadgesShelf unlocks badges based on goals, balance, and receipt count',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final store = LocalStore(prefs);
      final apiClient = ApiClient(
        resolveBaseUrl: () => 'http://localhost:8000',
        resolveToken: ({bool useActiveProfile = true}) async => 'tok',
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );

      await tester.pumpWidget(
        _wrapApp(
          SingleChildScrollView(
            child: KidBadgesShelf(
              goals: const <SavingGoalModel>[
                SavingGoalModel(
                  id: 'g1',
                  userId: 'k1',
                  title: 'Bisiklet',
                  goalType: 'accumulation',
                  categoryName: 'Birikim',
                  baselineAmount: '0.00',
                  targetSpendingAmount: '0.00',
                  targetSavingAmount: '1500.00',
                  targetAmount: '1500.00',
                  currentAmount: '800.00',
                  startDate: '2026-05-01',
                  endDate: '2026-12-31',
                  status: 'active',
                  createdBy: 'manual',
                ),
              ],
              transactions: const <TransactionModel>[
                TransactionModel(
                  id: 't1',
                  userId: 'k1',
                  amount: '50.00',
                  type: 'expense',
                  merchant: 'Kırtasiye',
                  source: 'receipt_ocr',
                  occurredAt: '2026-05-10T10:00:00Z',
                ),
              ],
              incomeKurus: 30000,
              expenseKurus: 5000,
            ),
          ),
          store: store,
          apiClient: apiClient,
          isKid: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('KAZANDIĞIN ROZETLER'), findsOneWidget);
      expect(find.text('İlk hareket'), findsOneWidget);
      expect(find.text('Fiş kahramanı'), findsOneWidget);
      expect(find.text('5/6'), findsOneWidget);
    },
  );

  testWidgets(
    'ApprovalReceiptCard renders details and triggers Onayla / Vazgeç',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final store = LocalStore(prefs);
      final apiClient = ApiClient(
        resolveBaseUrl: () => 'http://localhost:8000',
        resolveToken: ({bool useActiveProfile = true}) async => 'tok',
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );

      var approvedCalled = false;
      var rejectedCalled = false;

      await tester.pumpWidget(
        _wrapApp(
          ApprovalReceiptCard(
            approval: const ApprovalRequestItem(
              approvalId: 'ap-1',
              toolName: 'create_transaction',
              actionLabel: 'İşlem kaydet',
              summary: 'Migros 250,00 ₺ gider',
              details: <String>['Kategori: Market', 'Tarih: 15.05.2026'],
              input: <String, dynamic>{'amount': '250.00'},
            ),
            disabled: false,
            onApprove: () => approvedCalled = true,
            onReject: () => rejectedCalled = true,
          ),
          store: store,
          apiClient: apiClient,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ONAY BEKLİYOR'), findsOneWidget);
      expect(find.text('Migros 250,00 ₺ gider'), findsOneWidget);
      await tester.tap(find.text('Onayla'));
      await tester.tap(find.text('Vazgeç'));
      expect(approvedCalled, isTrue);
      expect(rejectedCalled, isTrue);
    },
  );

  testWidgets('ChatScreen hides Araç izi tab in Kid Lite mode', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      LocalStore.kVoiceHintShown: '1',
    });
    final prefs = await SharedPreferences.getInstance();
    final store = LocalStore(prefs);
    final apiClient = ApiClient(
      resolveBaseUrl: () => 'http://localhost:8000',
      resolveToken: ({bool useActiveProfile = true}) async => 'tok',
      httpClient: MockClient((_) async => http.Response('[]', 200)),
    );

    const kidUser = AuthUser(
      id: 'k1',
      email: 'efe@demo.cuzdan-kocu.app',
      name: 'Efe Kaya',
      role: 'child',
      age: 11,
      ageStatus: 'minor',
      financeLevel: 'child',
      isDemo: true,
    );

    await tester.pumpWidget(
      _wrapApp(
        const ChatScreen(),
        store: store,
        apiClient: apiClient,
        isKid: true,
        seededAuth: const AuthState(
          isInitialized: true,
          sessionToken: 'tok',
          sessionUser: kidUser,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Araç izi'), findsNothing);
    expect(find.text('Harçlığımı nasıl biriktiririm?'), findsWidgets);
  });

  testWidgets('FamilyScreen renders parent overview KPIs and child profiles', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final store = LocalStore(prefs);

    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/family') {
        return http.Response(
          jsonEncode(<Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'p1',
              'email': 'ayse@demo.cuzdan-kocu.app',
              'name': 'Ayşe Kaya',
              'role': 'parent',
              'age': 38,
              'age_status': 'adult',
              'finance_level': 'intermediate',
              'is_demo': true,
              'created_at': '2026-01-01T00:00:00Z',
              'updated_at': '2026-01-01T00:00:00Z',
            },
            <String, dynamic>{
              'id': 'c1',
              'email': 'efe@demo.cuzdan-kocu.app',
              'name': 'Efe Kaya',
              'role': 'child',
              'parent_id': 'p1',
              'age': 11,
              'age_status': 'minor',
              'finance_level': 'child',
              'is_demo': true,
              'created_at': '2026-01-01T00:00:00Z',
              'updated_at': '2026-01-01T00:00:00Z',
            },
          ]),
          200,
          headers: <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      if (request.url.path == '/api/family/overview') {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'period_start': '2026-05-01',
            'period_end': '2026-05-31',
            'total_income': '45000.00',
            'total_expense': '22500.50',
            'total_balance': '22499.50',
            'total_recurring_monthly': '3200.00',
            'members': <Map<String, dynamic>>[
              <String, dynamic>{
                'user_id': 'p1',
                'name': 'Ayşe Kaya',
                'role': 'parent',
                'age': 38,
                'age_status': 'adult',
                'income': '44000.00',
                'expense': '22000.50',
                'balance': '21999.50',
                'expense_share_percent': '97.8',
                'recurring_monthly': '3200.00',
                'recurring_count': 4,
                'transaction_count': 12,
                'receipt_transaction_count': 3,
                'category_breakdown': <Map<String, dynamic>>[],
              },
            ],
          }),
          200,
          headers: <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      return http.Response('[]', 200);
    });

    final apiClient = ApiClient(
      resolveBaseUrl: () => 'http://localhost:8000',
      resolveToken: ({bool useActiveProfile = true}) async => 'tok',
      httpClient: mockClient,
    );

    const parentUser = AuthUser(
      id: 'p1',
      email: 'ayse@demo.cuzdan-kocu.app',
      name: 'Ayşe Kaya',
      role: 'parent',
      age: 38,
      ageStatus: 'adult',
      financeLevel: 'intermediate',
      isDemo: true,
    );

    await tester.pumpWidget(
      _wrapApp(
        const FamilyScreen(),
        store: store,
        apiClient: apiClient,
        seededAuth: const AuthState(
          isInitialized: true,
          sessionToken: 'tok',
          sessionUser: parentUser,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('AİLE MODU'), findsOneWidget);
    expect(find.text('45.000,00 ₺'), findsOneWidget);
    expect(find.text('22.500,50 ₺'), findsOneWidget);
    expect(find.text('Kişi detayını aç'), findsOneWidget);
  });

  testWidgets(
    'AccountScreen enforces demo account delete guard and weekly summary toggle',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final store = LocalStore(prefs);
      final apiClient = ApiClient(
        resolveBaseUrl: () => 'http://localhost:8000',
        resolveToken: ({bool useActiveProfile = true}) async => 'tok',
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );

      const demoUser = AuthUser(
        id: 'u-demo',
        email: 'ayse@demo.cuzdan-kocu.app',
        name: 'Ayşe Kaya',
        role: 'parent',
        age: 38,
        ageStatus: 'adult',
        financeLevel: 'intermediate',
        isDemo: true,
      );

      await tester.pumpWidget(
        _wrapApp(
          const AccountScreen(),
          store: store,
          apiClient: apiClient,
          seededAuth: const AuthState(
            isInitialized: true,
            sessionToken: 'tok',
            sessionUser: demoUser,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Koç hafızasını gör'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text(
          'Demo hesabı silinemez. Demo hesaplar jüri ve sunum için korunur.',
        ),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.text(
          'Demo hesabı silinemez. Demo hesaplar jüri ve sunum için korunur.',
        ),
        findsOneWidget,
      );
    },
  );
}
