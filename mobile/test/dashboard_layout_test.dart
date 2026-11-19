import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/dashboard/dashboard_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DashboardSession extends SessionController {
  @override
  SessionState build() => const SessionState(
    restoring: false,
    token: 't',
    user: AuthUser(
      id: 'u',
      email: 'u@example.com',
      name: 'Ayşe',
      role: 'parent',
      financeLevel: 'beginner',
      isDemo: false,
    ),
  );
}

class DashboardKidSession extends SessionController {
  @override
  SessionState build() => const SessionState(
    restoring: false,
    token: 't',
    user: AuthUser(
      id: 'c',
      email: 'c@example.com',
      name: 'Elif',
      role: 'child',
      ageStatus: 'minor',
      financeLevel: 'child',
      isDemo: false,
    ),
  );
}

ApiClient fakeApi() => ApiClient(SessionController(), tokenOverride: 'token');

class DashboardTransactions extends TransactionService {
  DashboardTransactions() : super(fakeApi());
  @override
  Future<List<Transaction>> list({int? limit}) async => [
    Transaction(
      id: 't',
      userId: 'u',
      amount: '125.50',
      type: 'expense',
      merchant: 'Market',
      occurredAt: DateTime.now().toUtc().toIso8601String(),
      source: 'manual',
    ),
  ];
  @override
  Future<TransactionSummary> summary() async => const TransactionSummary(
    periodStart: '2026-01-01',
    periodEnd: '2026-01-31',
    income: '1000.00',
    expense: '125.50',
    balance: '874.50',
    previousIncome: '900.00',
    previousExpense: '100.00',
    budgetedMonth: '500.00',
    spentMonth: '125.50',
    remainingBudget: '374.50',
    categoryTotals: [
      TransactionCategoryTotal(
        categoryName: 'Market',
        amount: '125.50',
        percentage: '100.00',
      ),
    ],
    envelopes: [
      TransactionBudgetEnvelope(
        slug: 'market',
        label: 'Market zarfı',
        categoryName: 'Market',
        budget: '500.00',
        spent: '125.50',
        remaining: '374.50',
        daysLeftInMonth: 10,
        safeDailyAmount: '37.45',
        usedPercent: '25.10',
        status: 'safe',
        isSavingsGoal: false,
        isCustom: false,
      ),
    ],
  );
}

class DashboardSubscriptions extends SubscriptionService {
  DashboardSubscriptions() : super(fakeApi());
  @override
  Future<List<Subscription>> list() async => [];
}

class DashboardGoals extends SavingGoalService {
  DashboardGoals() : super(fakeApi());
  @override
  Future<List<SavingGoal>> list({String? status}) async => [];
}

class DashboardInsights extends InsightService {
  DashboardInsights() : super(fakeApi());
  @override
  Future<List<ProactiveInsight>> list() async => [];
}

class DashboardRecurring extends RecurringService {
  DashboardRecurring() : super(fakeApi());
  @override
  Future<void> materialize() async {}
}

void main() {
  for (final kid in [false, true]) {
    for (final size in [const Size(320, 568), const Size(568, 320)]) {
      testWidgets('dashboard scrolls at $size, kid=$kid', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        SharedPreferences.setMockInitialValues({
          'cuzdan-kocu.onboarding-tour': 'done',
        });
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sessionProvider.overrideWith(
                kid ? DashboardKidSession.new : DashboardSession.new,
              ),
              transactionServiceProvider.overrideWithValue(
                DashboardTransactions(),
              ),
              subscriptionServiceProvider.overrideWithValue(
                DashboardSubscriptions(),
              ),
              savingGoalServiceProvider.overrideWithValue(DashboardGoals()),
              insightServiceProvider.overrideWithValue(DashboardInsights()),
              recurringServiceProvider.overrideWithValue(DashboardRecurring()),
            ],
            child: const MaterialApp(home: Scaffold(body: DashboardPage())),
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(tester.takeException(), isNull);
        for (var i = 0; i < 25; i++) {
          await tester.drag(find.byType(ListView).first, const Offset(0, -300));
          await tester.pump();
          expect(tester.takeException(), isNull, reason: 'scroll step $i');
        }
      });
    }
  }
}
