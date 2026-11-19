import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/goals/goals_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'transactions_flow_test.dart' as fake;
import 'dashboard_layout_test.dart' as dashboard;

const goal = SavingGoal(
  id: 'goal',
  userId: 'u',
  goalType: 'accumulation',
  categoryName: 'Birikim',
  title: 'Tatil birikimi',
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

class FakeGoals extends SavingGoalService {
  FakeGoals() : super(fake.fakeApi());
  Map<String, dynamic>? lastUpdate;
  Map<String, dynamic>? lastCreate;
  @override
  Future<SavingGoal> create(Map<String, dynamic> payload) async {
    lastCreate = payload;
    return goal;
  }

  @override
  Future<List<SavingGoal>> list({String? status}) async => [goal];
  @override
  Future<SavingGoalProgress> progress(String id) async =>
      const SavingGoalProgress(
        goal: goal,
        actualSpending: '0.00',
        savedAmount: '100.00',
        remainingLimit: '0.00',
        remainingAmount: '900.00',
        progressPercent: '10.00',
        expectedSpendingToDate: '0.00',
        statusLabel: 'on_track',
        tactics: [],
      );
  @override
  Future<SavingGoal> update(String id, Map<String, dynamic> payload) async {
    lastUpdate = payload;
    return goal;
  }
}

class EnvelopeCategories extends fake.FakeCategories {
  String? savedSlug;
  String? savedBudget;
  String? createdBudget;
  @override
  Future<Category> createEnvelope(String name, String budgetMonthly) async {
    createdBudget = budgetMonthly;
    return Category(
      id: 'new',
      name: name,
      userId: 'u',
      budgetMonthly: budgetMonthly,
    );
  }

  @override
  Future<void> updateEnvelope(String slug, String budgetMonthly) async {
    savedSlug = slug;
    savedBudget = budgetMonthly;
  }
}

void main() {
  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('goal details and contribution work at $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final goals = FakeGoals();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith(fake.TransactionSession.new),
            categoryServiceProvider.overrideWithValue(fake.FakeCategories()),
            transactionServiceProvider.overrideWithValue(
              fake.FakeTransactions(),
            ),
            savingGoalServiceProvider.overrideWithValue(goals),
          ],
          child: const MaterialApp(
            home: Scaffold(body: GoalsPage(initialGoalId: 'goal')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Katkı ekle'),
        280,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final contribution = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == 'Katkı tutarı',
      );
      await tester.enterText(
        contribution,
        size.width == 320 ? '125.50' : '125,50',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Katkı ekle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Katkı ekle'));
      await tester.pumpAndSettle();
      expect(goals.lastUpdate?['contribution_amount'], '125.50');
      expect(tester.takeException(), isNull);
    });
  }
  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('envelope board scrolls without overflow at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith(fake.TransactionSession.new),
            categoryServiceProvider.overrideWithValue(fake.FakeCategories()),
            transactionServiceProvider.overrideWithValue(
              dashboard.DashboardTransactions(),
            ),
            savingGoalServiceProvider.overrideWithValue(FakeGoals()),
          ],
          child: const MaterialApp(
            home: Scaffold(body: GoalsPage(initialTab: GoalsTab.envelopes)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (var i = 0; i < 25; i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -300));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'scroll $i');
      }
    });
  }

  testWidgets('envelope limit update sends the selected slug and amount', (
    tester,
  ) async {
    final categories = EnvelopeCategories();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(fake.TransactionSession.new),
          categoryServiceProvider.overrideWithValue(categories),
          transactionServiceProvider.overrideWithValue(
            dashboard.DashboardTransactions(),
          ),
          savingGoalServiceProvider.overrideWithValue(FakeGoals()),
        ],
        child: const MaterialApp(
          home: Scaffold(body: GoalsPage(initialTab: GoalsTab.envelopes)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Limiti güncelle'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    final limit = find.byWidgetPredicate(
      (w) => w is TextField && w.controller?.text == '500,00',
    );
    expect(limit, findsOneWidget);
    await tester.enterText(limit, '750.25');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Limiti güncelle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Limiti güncelle'));
    await tester.pumpAndSettle();
    expect(categories.savedSlug, 'market');
    expect(categories.savedBudget, '750.25');
  });
  testWidgets('goal creation preserves dot-decimal amounts', (tester) async {
    final goals = FakeGoals();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(fake.TransactionSession.new),
          categoryServiceProvider.overrideWithValue(fake.FakeCategories()),
          transactionServiceProvider.overrideWithValue(fake.FakeTransactions()),
          savingGoalServiceProvider.overrideWithValue(goals),
        ],
        child: const MaterialApp(home: Scaffold(body: GoalsPage())),
      ),
    );
    await tester.pumpAndSettle();
    final target = find.byWidgetPredicate(
      (w) => w is TextField && w.controller?.text == '20000',
    );
    final current = find.byWidgetPredicate(
      (w) => w is TextField && w.controller?.text == '0',
    );
    await tester.enterText(target, '1250.50');
    await tester.enterText(current, '100.25');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.ensureVisible(find.text('Hedef oluştur'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hedef oluştur'));
    await tester.pumpAndSettle();
    expect(goals.lastCreate?['target_amount'], '1250.50');
    expect(goals.lastCreate?['current_amount'], '100.25');
  });
  testWidgets('envelope creation preserves a dot-decimal limit', (
    tester,
  ) async {
    final categories = EnvelopeCategories();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(fake.TransactionSession.new),
          categoryServiceProvider.overrideWithValue(categories),
          transactionServiceProvider.overrideWithValue(
            dashboard.DashboardTransactions(),
          ),
          savingGoalServiceProvider.overrideWithValue(FakeGoals()),
        ],
        child: const MaterialApp(
          home: Scaffold(body: GoalsPage(initialTab: GoalsTab.envelopes)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final name = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == 'Örn. Evcil hayvan',
    );
    final limit = find
        .byWidgetPredicate(
          (w) => w is TextField && w.decoration?.hintText == '2500,00',
        )
        .first;
    await tester.enterText(name, 'Evcil hayvan');
    await tester.enterText(limit, '1250.50');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.ensureVisible(find.text('Zarf ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zarf ekle'));
    await tester.pumpAndSettle();
    expect(categories.createdBudget, '1250.50');
  });
  testWidgets(
    'goal creation rejects zero or already completed starting amounts',
    (tester) async {
      final goals = FakeGoals();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith(fake.TransactionSession.new),
            categoryServiceProvider.overrideWithValue(fake.FakeCategories()),
            transactionServiceProvider.overrideWithValue(
              fake.FakeTransactions(),
            ),
            savingGoalServiceProvider.overrideWithValue(goals),
          ],
          child: const MaterialApp(home: Scaffold(body: GoalsPage())),
        ),
      );
      await tester.pumpAndSettle();
      final target = find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == '20000',
      );
      await tester.enterText(target, '0');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.ensureVisible(find.text('Hedef oluştur'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hedef oluştur'));
      await tester.pumpAndSettle();
      expect(goals.lastCreate, isNull);
      expect(
        find.text('Birikim tutarını 1250,50 biçiminde girer misin?'),
        findsOneWidget,
      );
    },
  );
  testWidgets('expense-reduction percentage accepts a Turkish decimal', (
    tester,
  ) async {
    final goals = FakeGoals();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(fake.TransactionSession.new),
          categoryServiceProvider.overrideWithValue(fake.FakeCategories()),
          transactionServiceProvider.overrideWithValue(fake.FakeTransactions()),
          savingGoalServiceProvider.overrideWithValue(goals),
        ],
        child: const MaterialApp(home: Scaffold(body: GoalsPage())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tasarruf').first);
    await tester.pumpAndSettle();
    final percentage = find.byWidgetPredicate(
      (w) => w is TextField && w.controller?.text == '15',
    );
    await tester.enterText(percentage, '15,5');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.ensureVisible(find.text('Hedef oluştur'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hedef oluştur'));
    await tester.pumpAndSettle();
    expect(goals.lastCreate?['target_reduction_percent'], '15.5');
  });
}
