import 'dart:convert';

import 'package:cuzdan_kocu/app.dart';
import 'package:cuzdan_kocu/core/api/api_client.dart';
import 'package:cuzdan_kocu/core/storage/token_store.dart';
import 'package:cuzdan_kocu/services/api_service.dart';
import 'package:cuzdan_kocu/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _user({
  required String name,
  required String role,
  String? ageStatus,
  int? age,
  String financeLevel = 'beginner',
}) => {
  'id': 'user-$role-$name',
  'email': '${name.toLowerCase().replaceAll(' ', '.')}@demo.cuzdan-kocu.app',
  'name': name,
  'role': role,
  'parent_id': role == 'child' ? 'parent-1' : null,
  'family_id': role == 'individual' ? null : 'family-1',
  'birth_date': ageStatus == 'minor' ? '2014-09-05' : '1988-01-01',
  'age': age,
  'age_status': ageStatus,
  'finance_level': financeLevel,
  'is_demo': true,
};

final _demoAccounts = [
  {
    'email': 'ayse@demo.cuzdan-kocu.app',
    'password': 'demo123',
    'name': 'Ayşe Yılmaz',
    'role': 'parent',
    'age': 38,
    'age_status': 'adult',
    'finance_level': 'beginner',
    'family_label': 'Yılmaz ailesi',
    'tagline': 'Ev bütçesini yöneten ebeveyn',
  },
  {
    'email': 'elif@demo.cuzdan-kocu.app',
    'password': 'demo123',
    'name': 'Elif Yılmaz',
    'role': 'child',
    'age': 11,
    'age_status': 'minor',
    'finance_level': 'child',
    'family_label': 'Yılmaz ailesi',
    'tagline': '12 yaşında — çocuk lite mod',
  },
];

Map<String, dynamic> _summary() => {
  'period_start': '2026-05-01T00:00:00Z',
  'period_end': '2026-05-18T00:00:00Z',
  'income': '0.00',
  'expense': '0.00',
  'balance': '0.00',
  'previous_income': '0.00',
  'previous_expense': '0.00',
  'income_change_percent': null,
  'expense_change_percent': null,
  'category_totals': [],
  'budgeted_month': '0.00',
  'spent_month': '0.00',
  'remaining_budget': '0.00',
  'risky_category': null,
  'envelopes': [],
};

http.Response _json(Object body, {int status = 200}) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Future<AppState> _buildState() async {
  SharedPreferences.setMockInitialValues({'cuzdan.onboardingSeen': true});
  final store = await TokenStore.create();
  final api = ApiService(
    ApiClient(
      baseUrl: 'http://test.local',
      httpClient: MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/auth/demo-accounts') return _json(_demoAccounts);
        if (path == '/api/auth/login') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final email = body['email'] as String;
          if (email.startsWith('elif')) {
            return _json({
              'access_token': 'child-token',
              'token_type': 'bearer',
              'expires_in_days': 7,
              'user': _user(
                name: 'Elif Yılmaz',
                role: 'child',
                ageStatus: 'minor',
                age: 11,
                financeLevel: 'child',
              ),
            });
          }
          return _json({
            'access_token': 'parent-token',
            'token_type': 'bearer',
            'expires_in_days': 7,
            'user': _user(
              name: 'Ayşe Yılmaz',
              role: 'parent',
              ageStatus: 'adult',
              age: 38,
            ),
          });
        }
        if (path == '/api/auth/me') {
          return _json(
            _user(
              name: 'Ayşe Yılmaz',
              role: 'parent',
              ageStatus: 'adult',
              age: 38,
            ),
          );
        }
        if (path == '/api/recurring/materialize') return _json({'created': 0});
        if (path == '/api/transactions/summary') return _json(_summary());
        if (path == '/api/transactions') return _json([]);
        if (path == '/api/categories') return _json([]);
        if (path == '/api/subscriptions') return _json([]);
        if (path == '/api/saving-goals') return _json([]);
        if (path == '/api/insights') return _json([]);
        if (path == '/api/insights/refresh') return _json([]);
        if (path == '/api/family') return _json([]);
        if (path == '/api/family/overview') {
          return _json({
            'period_start': '2026-05-01T00:00:00Z',
            'period_end': '2026-05-18T00:00:00Z',
            'total_income': '0.00',
            'total_expense': '0.00',
            'total_balance': '0.00',
            'total_recurring_monthly': '0.00',
            'members': [],
          });
        }
        return _json({'detail': 'Test sunucusunda bu yol yok.'}, status: 404);
      }),
    ),
    ApiClient(
      baseUrl: 'http://test.local',
      httpClient: MockClient((request) async {
        if (request.url.path == '/api/auth/me') {
          return _json(
            _user(
              name: 'Ayşe Yılmaz',
              role: 'parent',
              ageStatus: 'adult',
              age: 38,
            ),
          );
        }
        return _json({'detail': 'Test sunucusunda bu yol yok.'}, status: 404);
      }),
    ),
  );
  final state = AppState(api: api, store: store, refreshBus: RefreshBus());
  return state;
}

void main() {
  testWidgets('boots to Turkish login and renders demo personas', (
    tester,
  ) async {
    final state = await _buildState();
    await tester.pumpWidget(
      CuzdanKocuApp(state: state, refreshBus: state.refreshBus),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cüzdan Koçu'), findsWidgets);
    expect(find.text('Cüzdan Koçu’na giriş'), findsOneWidget);
    expect(find.text('Ayşe Yılmaz'), findsOneWidget);
    expect(find.text('Elif Yılmaz'), findsOneWidget);
    expect(find.text('Demo hesaplarla dene'), findsOneWidget);
    expect(find.text('Giriş yap'), findsOneWidget);
  });

  testWidgets('demo login opens the adult dashboard', (tester) async {
    final state = await _buildState();
    await tester.pumpWidget(
      CuzdanKocuApp(state: state, refreshBus: state.refreshBus),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Ayşe Yılmaz'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ayşe Yılmaz'));
    await tester.pumpAndSettle();

    expect(find.text('Bütçe sayfan hazır.'), findsOneWidget);
    expect(find.text('Panel'), findsOneWidget);
    expect(find.text('İşlemler'), findsOneWidget);
    expect(find.text('Koç'), findsOneWidget);
    expect(find.text('Hedefler'), findsOneWidget);
    expect(find.text('Hesap'), findsOneWidget);
  });

  testWidgets('minor demo login switches to kid navigation and palette', (
    tester,
  ) async {
    final state = await _buildState();
    await tester.pumpWidget(
      CuzdanKocuApp(state: state, refreshBus: state.refreshBus),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Elif Yılmaz'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elif Yılmaz'));
    await tester.pumpAndSettle();

    expect(find.text('Cüzdanın bugün nasıl?'), findsOneWidget);
    expect(find.text('Cüzdanım'), findsOneWidget);
    expect(find.text('Hareketler'), findsOneWidget);
    expect(find.text('Hedefim'), findsOneWidget);
    expect(find.text('Profilim'), findsOneWidget);
    expect(find.text('Mini Cüzdan'), findsWidgets);
  });
}
