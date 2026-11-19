import 'dart:async';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/goals/goals_page.dart';
import 'package:cuzdan_kocu/features/goals/envelopes_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'transactions_flow_test.dart' as fake;
import 'dashboard_layout_test.dart' as dashboard;
import 'goals_flow_test.dart' as goals;

const parent = AuthUser(
  id: 'p',
  email: 'p@example.com',
  name: 'Ayşe',
  role: 'parent',
  financeLevel: 'beginner',
  isDemo: false,
);
const child = AuthUser(
  id: 'c',
  email: 'c@example.com',
  name: 'Elif',
  role: 'child',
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

SavingGoal goal(String id, String title) => SavingGoal(
  id: id,
  userId: id,
  goalType: 'accumulation',
  categoryName: 'Birikim',
  title: title,
  baselineAmount: '0.00',
  targetSpendingAmount: '0.00',
  targetSavingAmount: '0.00',
  targetAmount: '1000.00',
  currentAmount: '100.00',
  startDate: '2026-01-01T00:00:00Z',
  endDate: '2027-01-01T00:00:00Z',
  status: 'active',
  createdBy: 'manual',
);

class DelayedGoals extends SavingGoalService {
  DelayedGoals() : super(fake.fakeApi());
  final requests = <Completer<List<SavingGoal>>>[];
  @override
  Future<List<SavingGoal>> list({String? status}) {
    final request = Completer<List<SavingGoal>>();
    requests.add(request);
    return request.future;
  }

  @override
  Future<SavingGoalProgress> progress(String id) async => SavingGoalProgress(
    goal: goal(id, id),
    actualSpending: '0.00',
    savedAmount: '100.00',
    remainingLimit: '0.00',
    remainingAmount: '900.00',
    progressPercent: '10.00',
    expectedSpendingToDate: '0.00',
    statusLabel: 'on_track',
    tactics: const [],
  );
}

class DeletableGoals extends goals.FakeGoals {
  final deleted = <String>[];
  @override
  Future<void> delete(String id) async {
    deleted.add(id);
  }
}

class DeletableCategories extends fake.FakeCategories {
  final deleted = <String>[];
  @override
  Future<void> deleteEnvelope(String slug) async {
    deleted.add(slug);
  }
}

class DelayedSummaries extends dashboard.DashboardTransactions {
  final requests = <Completer<TransactionSummary>>[];
  @override
  Future<TransactionSummary> summary() {
    final request = Completer<TransactionSummary>();
    requests.add(request);
    return request.future;
  }
}

ProviderContainer providers(
  SavingGoalService goalService,
  TransactionService tx,
) => ProviderContainer(
  overrides: [
    sessionProvider.overrideWith(TestSession.new),
    categoryServiceProvider.overrideWithValue(fake.FakeCategories()),
    transactionServiceProvider.overrideWithValue(tx),
    savingGoalServiceProvider.overrideWithValue(goalService),
  ],
);
Widget app(ProviderContainer container, Widget body) =>
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(home: Scaffold(body: body)),
    );
void main() {
  testWidgets('late goal load cannot replace the new profile', (tester) async {
    final service = DelayedGoals();
    final container = providers(service, fake.FakeTransactions());
    addTearDown(container.dispose);
    await tester.pumpWidget(app(container, const GoalsPage()));
    await tester.pump();
    await tester.pump();
    expect(service.requests, hasLength(1));
    (container.read(sessionProvider.notifier) as TestSession).switchChild();
    await tester.pump();
    await tester.pump();
    expect(service.requests, hasLength(2));
    service.requests[1].complete([goal('c', 'Çocuk hedefi')]);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Çocuk hedefi'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Çocuk hedefi'), findsWidgets);
    service.requests[0].complete([goal('p', 'Ebeveyn hedefi')]);
    await tester.pumpAndSettle();
    expect(find.text('Çocuk hedefi'), findsWidgets);
    expect(find.text('Ebeveyn hedefi'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('goal deletion confirmation cannot act after profile change', (
    tester,
  ) async {
    final service = DeletableGoals();
    final container = providers(service, fake.FakeTransactions());
    addTearDown(container.dispose);
    await tester.pumpWidget(
      app(container, const GoalsPage(initialGoalId: 'goal')),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.widgetWithText(TextButton, 'Sil'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Sil'));
    await tester.pumpAndSettle();
    (container.read(sessionProvider.notifier) as TestSession).switchChild();
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
    await tester.pumpAndSettle();
    expect(service.deleted, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('late envelope summary cannot replace the new profile', (
    tester,
  ) async {
    final service = DelayedSummaries();
    final container = providers(goals.FakeGoals(), service);
    addTearDown(container.dispose);
    await tester.pumpWidget(
      app(container, const SingleChildScrollView(child: EnvelopeBoard())),
    );
    await tester.pump();
    expect(service.requests, hasLength(1));
    (container.read(sessionProvider.notifier) as TestSession).switchChild();
    await tester.pump();
    expect(service.requests, hasLength(2));
    final base = await dashboard.DashboardTransactions().summary();
    service.requests[1].complete(base);
    await tester.pumpAndSettle();
    expect(find.text('Market zarfı'), findsWidgets);
    service.requests[0].complete(
      TransactionSummary(
        periodStart: base.periodStart,
        periodEnd: base.periodEnd,
        income: '0',
        expense: '0',
        balance: '0',
        previousIncome: '0',
        previousExpense: '0',
        budgetedMonth: '0',
        spentMonth: '0',
        remainingBudget: '0',
        categoryTotals: const [],
        envelopes: const [],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Market zarfı'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets(
    'envelope deletion confirmation cannot act after profile change',
    (tester) async {
      final categories = DeletableCategories();
      final container = ProviderContainer(
        overrides: [
          sessionProvider.overrideWith(TestSession.new),
          categoryServiceProvider.overrideWithValue(categories),
          transactionServiceProvider.overrideWithValue(
            dashboard.DashboardTransactions(),
          ),
          savingGoalServiceProvider.overrideWithValue(goals.FakeGoals()),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        app(container, const SingleChildScrollView(child: EnvelopeBoard())),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Zarfı sil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Zarfı sil'));
      await tester.pumpAndSettle();
      (container.read(sessionProvider.notifier) as TestSession).switchChild();
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
      await tester.pumpAndSettle();
      expect(categories.deleted, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
