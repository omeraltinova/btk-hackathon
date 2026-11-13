import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/features/dashboard/application/dashboard_calculations.dart';
import 'package:cuzdan_kocu/features/dashboard/data/dashboard_api.dart';

/// Runs the recurring materializer once per visible profile before the overview
/// reads (web: loadDashboardData). Failures are ignored so the overview still loads.
/// Every provider here watches [activeScopeProvider], so a profile switch refetches.
final dashboardMaterializeProvider = FutureProvider<void>((ref) async {
  ref.watch(activeScopeProvider);
  try {
    await ref.read(dashboardApiProvider).materializeRecurring();
  } on ApiException catch (_) {
    // Non-fatal: the reads below still run with whatever is already stored.
    return;
  }
});

final dashboardSummaryProvider = FutureProvider<TransactionSummary>((ref) async {
  ref.watch(activeScopeProvider);
  await ref.watch(dashboardMaterializeProvider.future);
  return ref.read(dashboardApiProvider).summary();
});

final dashboardTransactionsProvider = FutureProvider<List<Transaction>>((ref) async {
  ref.watch(activeScopeProvider);
  await ref.watch(dashboardMaterializeProvider.future);
  return ref.read(dashboardApiProvider).transactions();
});

final dashboardSubscriptionsProvider = FutureProvider<List<Subscription>>((ref) async {
  ref.watch(activeScopeProvider);
  await ref.watch(dashboardMaterializeProvider.future);
  return ref.read(dashboardApiProvider).subscriptions();
});

final dashboardGoalsProvider = FutureProvider<List<SavingGoal>>((ref) async {
  ref.watch(activeScopeProvider);
  await ref.watch(dashboardMaterializeProvider.future);
  return ref.read(dashboardApiProvider).savingGoals();
});

/// Progress for the active goals on the rail, keyed by goal id. A goal whose progress
/// call fails simply shows its stored target instead.
final dashboardGoalProgressProvider = FutureProvider<Map<String, SavingGoalProgress>>((
  ref,
) async {
  ref.watch(activeScopeProvider);
  final goals = await ref.watch(dashboardGoalsProvider.future);
  final api = ref.read(dashboardApiProvider);
  final active = goals
      .where((goal) => goal.status == 'active')
      .take(dashboardGoalRailLimit)
      .toList(growable: false);
  final entries = await Future.wait(
    active.map((goal) async {
      final progress = await _progressOrNull(api, goal.id);
      return progress == null ? null : MapEntry<String, SavingGoalProgress>(goal.id, progress);
    }),
  );
  return Map<String, SavingGoalProgress>.fromEntries(entries.nonNulls);
});

Future<SavingGoalProgress?> _progressOrNull(DashboardApi api, String goalId) async {
  try {
    return await api.goalProgress(goalId);
  } on ApiException catch (_) {
    return null;
  }
}
