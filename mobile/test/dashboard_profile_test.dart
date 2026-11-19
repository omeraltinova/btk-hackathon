import 'dart:async';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/dashboard/dashboard_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dashboard_layout_test.dart' as fake;

const parent = AuthUser(
  id: 'parent',
  email: 'p@example.com',
  name: 'Ayşe',
  role: 'parent',
  financeLevel: 'beginner',
  isDemo: false,
);
const child = AuthUser(
  id: 'child',
  email: 'c@example.com',
  name: 'Elif',
  role: 'child',
  ageStatus: 'minor',
  financeLevel: 'child',
  isDemo: false,
);

class TestSession extends SessionController {
  @override
  SessionState build() =>
      const SessionState(user: parent, token: 'p', restoring: false);
  void switchChild() =>
      state = state.copyWith(activeProfileUser: child, activeProfileToken: 'c');
}

class DelayedSummary extends fake.DashboardTransactions {
  final requests = <Completer<TransactionSummary>>[];
  @override
  Future<TransactionSummary> summary() {
    final c = Completer<TransactionSummary>();
    requests.add(c);
    return c.future;
  }
}

TransactionSummary summary(String amount) => TransactionSummary(
  periodStart: '2026-01-01',
  periodEnd: '2026-01-31',
  income: amount,
  expense: '0.00',
  balance: amount,
  previousIncome: '0.00',
  previousExpense: '0.00',
  budgetedMonth: amount,
  spentMonth: '0.00',
  remainingBudget: amount,
  categoryTotals: const [],
  envelopes: const [],
);
void main() {
  testWidgets(
    'dashboard hides old data on profile switch and ignores an old response',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'cuzdan-kocu.onboarding-tour': 'done',
      });
      final transactions = DelayedSummary();
      final container = ProviderContainer(
        overrides: [
          sessionProvider.overrideWith(TestSession.new),
          transactionServiceProvider.overrideWithValue(transactions),
          subscriptionServiceProvider.overrideWithValue(
            fake.DashboardSubscriptions(),
          ),
          savingGoalServiceProvider.overrideWithValue(fake.DashboardGoals()),
          insightServiceProvider.overrideWithValue(fake.DashboardInsights()),
          recurringServiceProvider.overrideWithValue(fake.DashboardRecurring()),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: Scaffold(body: DashboardPage())),
        ),
      );
      await tester.pump();
      expect(transactions.requests, hasLength(1));
      transactions.requests[0].complete(summary('1000.00'));
      await tester.pumpAndSettle();
      expect(find.text('1.000,00 ₺'), findsWidgets);
      (container.read(sessionProvider.notifier) as TestSession).switchChild();
      await tester.pump();
      expect(find.text('1.000,00 ₺'), findsNothing);
      expect(transactions.requests, hasLength(2));
      transactions.requests[1].complete(summary('2000.00'));
      await tester.pumpAndSettle();
      expect(find.text('2.000,00 ₺'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('late parent dashboard response cannot replace child data', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'cuzdan-kocu.onboarding-tour': 'done',
    });
    final transactions = DelayedSummary();
    final container = ProviderContainer(
      overrides: [
        sessionProvider.overrideWith(TestSession.new),
        transactionServiceProvider.overrideWithValue(transactions),
        subscriptionServiceProvider.overrideWithValue(
          fake.DashboardSubscriptions(),
        ),
        savingGoalServiceProvider.overrideWithValue(fake.DashboardGoals()),
        insightServiceProvider.overrideWithValue(fake.DashboardInsights()),
        recurringServiceProvider.overrideWithValue(fake.DashboardRecurring()),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: DashboardPage())),
      ),
    );
    await tester.pump();
    (container.read(sessionProvider.notifier) as TestSession).switchChild();
    await tester.pump();
    expect(transactions.requests, hasLength(2));
    transactions.requests[1].complete(summary('2000.00'));
    await tester.pumpAndSettle();
    expect(find.text('2.000,00 ₺'), findsWidgets);
    transactions.requests[0].complete(summary('1000.00'));
    await tester.pumpAndSettle();
    expect(find.text('2.000,00 ₺'), findsWidgets);
    expect(find.text('1.000,00 ₺'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
