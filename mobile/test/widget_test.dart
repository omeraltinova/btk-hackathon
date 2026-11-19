import 'dart:convert';
import 'dart:typed_data';

import 'package:cuzdan_kocu/app.dart';
import 'package:cuzdan_kocu/core/models/models.dart';
import 'package:cuzdan_kocu/core/network/api_client.dart';
import 'package:cuzdan_kocu/core/storage/session_store.dart';
import 'package:cuzdan_kocu/theme/ledger_tokens.dart';
import 'package:cuzdan_kocu/widgets/common/receipt_confirm_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _jsonRes(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _demoSummaryJson() => <String, dynamic>{
  'period_start': '2026-05-01T00:00:00+03:00',
  'period_end': '2026-05-31T23:59:59+03:00',
  'income': '1500.00',
  'expense': '450.00',
  'balance': '1050.00',
  'previous_income': '1200.00',
  'previous_expense': '500.00',
  'income_change_percent': '25.0',
  'expense_change_percent': '-10.0',
  'category_totals': [
    {'category_id': 'cat-1', 'category_name': 'Market', 'amount': '450.00', 'percentage': '100.0'},
  ],
  'budgeted_month': '3000.00',
  'spent_month': '450.00',
  'remaining_budget': '2550.00',
  'risky_category': null,
  'envelopes': [
    {
      'slug': 'market',
      'label': 'Market zarfı',
      'category_name': 'Market',
      'budget': '3000.00',
      'spent': '450.00',
      'remaining': '2550.00',
      'days_left_in_month': 15,
      'safe_daily_amount': '170.00',
      'used_percent': '15.0',
      'status': 'safe',
      'is_savings_goal': false,
      'is_custom': false,
    },
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'cuzdan_kocu.onboarding_tour': 'completed',
    });
  });

  testWidgets('LoginScreen loads demo accounts and signs into Kid Lite Dashboard', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final mockHttp = MockClient((req) async {
      final path = req.url.path;
      if (path == '/api/auth/demo-accounts') {
        return _jsonRes([
          {
            'email': 'elif@demo.cuzdan-kocu.app',
            'password': 'child123',
            'name': 'Elif Yılmaz',
            'role': 'child',
            'age': 12,
            'age_status': 'minor',
            'finance_level': 'child',
            'family_label': 'Yılmaz ailesi',
            'tagline': '12 yaşında — çocuk lite mod',
          },
        ]);
      }
      if (path == '/api/auth/login') {
        return _jsonRes({
          'access_token': 'demo-jwt',
          'token_type': 'bearer',
          'expires_in_days': 7,
          'user': {
            'id': 'child-1',
            'email': 'elif@demo.cuzdan-kocu.app',
            'name': 'Elif Yılmaz',
            'role': 'child',
            'parent_id': 'parent-1',
            'family_id': 'parent-1',
            'birth_date': '2014-03-10',
            'age': 12,
            'age_status': 'minor',
            'finance_level': 'child',
            'is_demo': true,
          },
        });
      }
      if (path == '/api/auth/me') {
        return _jsonRes({
          'id': 'child-1',
          'email': 'elif@demo.cuzdan-kocu.app',
          'name': 'Elif Yılmaz',
          'role': 'child',
          'age': 12,
          'age_status': 'minor',
          'finance_level': 'child',
          'is_demo': true,
        });
      }
      if (path == '/api/insights') return _jsonRes([]);
      if (path == '/api/recurring/materialize') return _jsonRes({});
      if (path == '/api/transactions/summary') {
        return _jsonRes(_demoSummaryJson());
      }
      if (path == '/api/transactions') {
        return _jsonRes([
          {
            'id': 'tx-1',
            'user_id': 'child-1',
            'amount': '120.00',
            'type': 'expense',
            'category_id': 'cat-1',
            'merchant': 'Kırtasiye',
            'description': 'Defter',
            'occurred_at': '2026-05-05T10:00:00Z',
            'source': 'receipt_ocr',
            'receipt_image_url': null,
          },
        ]);
      }
      if (path == '/api/categories') {
        return _jsonRes([
          {'id': 'cat-1', 'user_id': null, 'name': 'Market', 'icon': null, 'parent_id': null},
        ]);
      }
      if (path == '/api/saving-goals') return _jsonRes([]);
      if (path == '/api/subscriptions') return _jsonRes([]);
      return _jsonRes({}, 404);
    });

    final store = await SessionStore.create();
    final api = ApiClient(
      baseUrlLookup: () => 'http://127.0.0.1:8000',
      tokenLookup: ({required bool useActiveProfile}) => store.readParentSession()?.accessToken,
      httpClient: mockHttp,
    );

    await tester.pumpWidget(
      CuzdanKocuApp(store: store, apiClient: api, loadGoogleFonts: false),
    );
    await tester.pumpAndSettle();

    expect(find.text('Elif Yılmaz'), findsOneWidget);
    expect(find.text('Aile — 18 yaş altı çocuklar · Otomatik çocuk lite mod'), findsOneWidget);

    await tester.ensureVisible(find.text('Elif Yılmaz'));
    await tester.tap(find.text('Elif Yılmaz'));
    await tester.pumpAndSettle();

    // Kid Lite Mode UI assertions: shows Kumbaram & badges, hides Income/Expense & Family in Menü
    expect(find.text('Kumbaram'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('KAZANDIĞIN ROZETLER'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('KAZANDIĞIN ROZETLER'), findsOneWidget);

    await tester.tap(find.text('Menü'));
    await tester.pumpAndSettle();

    expect(find.text('Öğren'), findsOneWidget);
    expect(find.text('Gelir / Gider'), findsNothing);
    expect(find.text('Aile'), findsNothing);
  });

  testWidgets('ReceiptConfirmSheet validates required merchant and posts receipt transaction', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    Map<String, dynamic>? postedBody;
    final mockHttp = MockClient((req) async {
      if (req.url.path == '/api/transactions' && req.method == 'POST') {
        postedBody = jsonDecode(req.body) as Map<String, dynamic>;
        return _jsonRes({
          'id': 'tx-new',
          'user_id': 'u-1',
          'amount': postedBody!['amount'],
          'type': 'expense',
          'category_id': postedBody!['category_id'],
          'merchant': postedBody!['merchant'],
          'description': postedBody!['description'],
          'occurred_at': postedBody!['occurred_at'],
          'source': 'receipt_ocr',
          'receipt_image_url': null,
        }, 201);
      }
      return _jsonRes({}, 404);
    });

    final api = ApiClient(
      baseUrlLookup: () => 'http://127.0.0.1:8000',
      tokenLookup: ({required bool useActiveProfile}) => 'jwt',
      httpClient: mockHttp,
    );

    AppTransaction? savedResult;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildLedgerTheme(isDark: false, isKid: false, loadGoogleFonts: false),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () async {
                savedResult = await showReceiptConfirmSheet(
                  ctx,
                  api: api,
                  candidate: const ReceiptCandidate(
                    merchant: '',
                    amount: '245.90',
                    occurredAt: '2026-05-10T14:20:00Z',
                    categoryId: 'c-1',
                    categoryName: 'Market',
                    description: 'Market fişi',
                    receiptImageUrl: '',
                    rawOcrData: {},
                    items: [ReceiptItem(name: 'Ekmek', amount: '15.00')],
                    confidence: '0.92',
                  ),
                  categories: const [
                    Category(
                      id: 'c-1',
                      userId: null,
                      name: 'Market',
                      icon: null,
                      parentId: null,
                      budgetMonthly: '2000',
                    ),
                  ],
                );
              },
              child: const Text('Open Sheet'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Sheet'));
    await tester.pumpAndSettle();

    expect(find.text('Güven: %92'), findsOneWidget);
    expect(find.text('Ekmek'), findsOneWidget);

    // Attempt save without merchant -> shows Turkish validation message
    await tester.ensureVisible(find.text('Deftere kaydet'));
    await tester.tap(find.text('Deftere kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Satıcı veya iş yeri adı gerekli.'), findsOneWidget);

    // Enter merchant and submit cleanly
    await tester.ensureVisible(find.widgetWithText(TextField, 'İş yeri / Market *'));
    await tester.enterText(find.widgetWithText(TextField, 'İş yeri / Market *'), 'Migros');
    await tester.ensureVisible(find.text('Deftere kaydet'));
    await tester.tap(find.text('Deftere kaydet'));
    await tester.pumpAndSettle();
    await tester.pump();

    expect(find.text('Deftere kaydet'), findsNothing);
    expect(postedBody, isNotNull);
    expect(postedBody!['merchant'], 'Migros');
    expect(postedBody!['source'], 'receipt_ocr');
    expect(savedResult?.merchant, 'Migros');
  });

  testWidgets('ChatScreen handles SSE stream & ApprovalCard Onayla interaction', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    int chatRequests = 0;
    Map<String, dynamic>? approvalPayload;
    final mockHttp = MockClient.streaming((req, bodyStream) async {
      if (req.url.path == '/api/chat/stream') {
        final rawBody = await bodyStream.bytesToString();
        chatRequests += 1;
        if (chatRequests == 1) {
          const sse =
              'data: {"type":"message_start","conversation_id":"conv-1"}\n\n'
              'data: {"type":"delta","content":"Market kaydını ekleyeyim mi?"}\n\n'
              'data: {"type":"approval_required","approval_id":"app-99","tool_name":"add_transaction","action_label":"Gider kaydı ekle","summary":"Migros · 150,00 ₺","details":["Kategori: Market"],"input":{"amount":"150.00"}}\n\n'
              'data: {"type":"done","conversation_id":"conv-1"}\n\n';
          return http.StreamedResponse(
            Stream.value(Uint8List.fromList(utf8.encode(sse))),
            200,
          );
        } else {
          approvalPayload = jsonDecode(rawBody) as Map<String, dynamic>;
          const sse =
              'data: {"type":"message_start","conversation_id":"conv-1"}\n\n'
              'data: {"type":"delta","content":"Tamam, 150,00 ₺ eklendi!"}\n\n'
              'data: {"type":"done","conversation_id":"conv-1"}\n\n';
          return http.StreamedResponse(
            Stream.value(Uint8List.fromList(utf8.encode(sse))),
            200,
          );
        }
      }
      if (req.url.path == '/api/insights' ||
          req.url.path == '/api/transactions' ||
          req.url.path == '/api/categories' ||
          req.url.path == '/api/saving-goals' ||
          req.url.path == '/api/subscriptions' ||
          req.url.path == '/api/conversations') {
        return http.StreamedResponse(Stream.value(utf8.encode('[]')), 200);
      }
      return http.StreamedResponse(Stream.value(utf8.encode('{}')), 200);
    });

    SharedPreferences.setMockInitialValues(<String, Object>{
      'cuzdan_kocu.onboarding_tour': 'completed',
      'cuzdan_kocu.parent_session': jsonEncode({
        'access_token': 'jwt',
        'token_type': 'bearer',
        'expires_in_days': 7,
        'user': {
          'id': 'u-1',
          'email': 'ayse@demo.app',
          'name': 'Ayşe Yılmaz',
          'role': 'parent',
          'age': 38,
          'age_status': 'adult',
          'finance_level': 'intermediate',
          'is_demo': true,
        },
      }),
    });

    final store = await SessionStore.create();
    final api = ApiClient(
      baseUrlLookup: () => 'http://127.0.0.1:8000',
      tokenLookup: ({required bool useActiveProfile}) => store.readParentSession()?.accessToken,
      httpClient: mockHttp,
    );

    await tester.pumpWidget(
      CuzdanKocuApp(store: store, apiClient: api, loadGoogleFonts: false),
    );
    await tester.pumpAndSettle();

    // Navigate to Koç tab
    await tester.tap(find.text('Koç'));
    await tester.pumpAndSettle();

    // Trigger chat via input send
    await tester.enterText(find.widgetWithText(TextField, 'Koça bir şey sor...'), 'Migros 150 TL ekle');
    await tester.tap(find.byTooltip('Gönder'));
    await tester.pumpAndSettle();

    expect(find.text('Gider kaydı ekle'), findsOneWidget);
    expect(find.text('Onayla'), findsOneWidget);

    await tester.ensureVisible(find.text('Onayla'));
    await tester.tap(find.text('Onayla'));
    await tester.pumpAndSettle();

    expect(find.text('Onaylandı'.toUpperCase()), findsOneWidget);
    expect(find.text('Tamam, 150,00 ₺ eklendi!'), findsOneWidget);
    expect(approvalPayload?['approval_id'], 'app-99');
    expect(approvalPayload?['approval_decision'], 'approved');
  });
}
