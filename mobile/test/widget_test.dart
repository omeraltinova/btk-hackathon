import 'package:cuzdan_kocu_mobile/core/category_groups.dart';
import 'package:cuzdan_kocu_mobile/core/formatters.dart';
import 'package:cuzdan_kocu_mobile/core/recurring_analysis.dart';
import 'package:cuzdan_kocu_mobile/main.dart';
import 'package:cuzdan_kocu_mobile/models/models.dart';
import 'package:cuzdan_kocu_mobile/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Turkish Money & Date Formatters (İK-2, İK-3)', () {
    test('converts decimal strings to integer kuruş and formats as 1.250,50 ₺', () {
      expect(amountToKurus('1250.50'), 125050);
      expect(amountToKurus('1250,5'), 125050);
      expect(amountToKurus('-45.00'), -4500);
      expect(formatKurus(125050), '1.250,50 ₺');
      expect(formatKurus(0), '0,00 ₺');
      expect(formatKurus(-9999), '-99,99 ₺');
      expect(formatMoneyTR('18450.75'), '18.450,75 ₺');
    });

    test('validates and normalizes Turkish decimal inputs', () {
      expect(normalizeMoneyInput('1.250,50'), '1250.50');
      expect(normalizeMoneyInput('350,00'), '350.00');
      expect(isValidPositiveMoneyInput('1.250,50'), isTrue);
      expect(isValidPositiveMoneyInput('0'), isFalse);
      expect(isValidPositiveMoneyInput('-10'), isFalse);
      expect(isValidPositiveMoneyInput('abc'), isFalse);
    });

    test('formats dates as gg.aa.yyyy in Europe/Istanbul', () {
      expect(formatDateTR('2026-04-19'), '19.04.2026');
      expect(formatDateTR('2026-04-19T10:30:00Z'), '19.04.2026');
      expect(getIsoWeekId(DateTime.utc(2026, 4, 19)), '2026-W16');
    });
  });

  group('Category Grouping & Recurring Analysis', () {
    final sampleCategories = <Category>[
      const Category(id: '1', name: 'Market'),
      const Category(id: '2', name: 'Maaş'),
      const Category(id: '3', name: 'Harçlık'),
      const Category(id: '4', name: 'Oyun'),
    ];

    test('splits income and expense categories and prioritizes Kid categories', () {
      final groups = splitCategoriesByType(
        sampleCategories,
        const <TransactionItem>[],
      );
      expect(
        groups.income.map((Category c) => c.name),
        containsAll(<String>['Maaş', 'Harçlık']),
      );
      expect(groups.expense.map((Category c) => c.name), contains('Market'));

      final kidIncome = orderedCategoriesForSelect(
        sampleCategories,
        TransactionType.income,
        isKid: true,
      );
      expect(kidIncome.first.name, 'Harçlık');
    });

    test('calculates monthly equivalent kuruş for recurring items', () {
      const subMonthly = SubscriptionItem(
        id: 's1',
        userId: 'u1',
        name: 'Dijital Platform',
        type: TransactionType.expense,
        amount: '200.00',
        billingCycle: BillingCycle.monthly,
        billingInterval: 1,
        billingUnit: BillingUnit.month,
        isActive: true,
        isDemo: true,
        createdAt: '2026-01-01T00:00:00Z',
      );
      expect(monthlyEquivalentKurus(subMonthly), 20000);
    });
  });

  group('CuzdanKocuMobileApp Widget Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    testWidgets('renders Turkish AuthScreen when unauthenticated', (tester) async {
      final appState = AppState();
      appState.isInitializing = false;

      await tester.pumpWidget(CuzdanKocuMobileApp(appState: appState));
      await tester.pumpAndSettle();

      expect(find.text('Cüzdan Koçu'), findsWidgets);
      expect(find.text('Giriş yap'), findsWidgets);
      expect(find.text('Kayıt ol'), findsOneWidget);
    });

    testWidgets('switches between Adult Ledger Mode and Kid Lite Mode based on age_status',
        (tester) async {
      final appState = AppState();
      appState.isInitializing = false;
      appState.onboardingCompleted = true;
      appState.currentUser = const AuthUser(
        id: 'parent-1',
        email: 'ayse@demo.tr',
        name: 'Ayşe Yılmaz',
        role: UserRole.parent,
        age: 38,
        ageStatus: AgeStatus.adult,
        financeLevel: FinanceLevel.intermediate,
        isDemo: true,
      );
      appState.api.setTokens(authToken: 'test-token');

      await tester.pumpWidget(CuzdanKocuMobileApp(appState: appState));
      await tester.pumpAndSettle();

      // Verify Kid Lite Mode triggers strictly on age_status == minor
      expect(appState.isKid, isFalse);

      appState.activeProfile = const ActiveProfile(
        accessToken: 'child-token',
        user: AuthUser(
          id: 'child-1',
          email: 'elif@demo.tr',
          name: 'Elif Yılmaz',
          role: UserRole.child,
          parentId: 'parent-1',
          age: 11,
          ageStatus: AgeStatus.minor,
          financeLevel: FinanceLevel.child,
          isDemo: true,
        ),
      );
      expect(appState.isKid, isTrue);

      // Navigate to adult-only tab while in Kid Mode -> redirected to dashboard
      appState.navigateTo(AppTab.family);
      expect(appState.currentTab, AppTab.dashboard);
    });
  });
}
