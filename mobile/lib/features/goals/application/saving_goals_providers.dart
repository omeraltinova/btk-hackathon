import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/features/goals/data/saving_goals_repository.dart';

final savingGoalsRepositoryProvider = Provider<SavingGoalsRepository>(
  (ref) => SavingGoalsRepository(ref.watch(apiClientProvider)),
);

/// Every goal with its progress. Watches the active profile, so it refetches after a switch.
final savingGoalsProvider = FutureProvider<List<SavingGoalProgress>>((ref) {
  ref.watch(activeScopeProvider);
  return ref.watch(savingGoalsRepositoryProvider).goalsWithProgress();
});

final goalCategoriesProvider = FutureProvider<List<Category>>((ref) {
  ref.watch(activeScopeProvider);
  return ref.watch(savingGoalsRepositoryProvider).categories();
});

/// Only needed while a tasarruf goal's detail is open, so it is dropped with the page.
final goalTransactionsProvider = FutureProvider.autoDispose<List<Transaction>>((ref) {
  ref.watch(activeScopeProvider);
  return ref.watch(savingGoalsRepositoryProvider).recentTransactions();
});

final savingGoalActionsProvider = Provider<SavingGoalActions>((ref) {
  final repository = ref.watch(savingGoalsRepositoryProvider);
  return SavingGoalActions(repository, () => ref.invalidate(savingGoalsProvider));
});

/// Writes to `/api/saving-goals`. A successful write runs [_onChanged] to refresh the goal list.
class SavingGoalActions {
  const SavingGoalActions(this._repository, this._onChanged);

  final SavingGoalsRepository _repository;
  final void Function() _onChanged;

  Future<SavingGoal> createAccumulation(AccumulationGoalInput input) =>
      _committed(() => _repository.createAccumulation(input));

  Future<SavingGoal> createExpenseReduction(ExpenseReductionGoalInput input) =>
      _committed(() => _repository.createExpenseReduction(input));

  Future<SavingGoal> setStatus(String goalId, String status) =>
      _committed(() => _repository.updateStatus(goalId, status));

  Future<SavingGoal> addContribution(String goalId, String amount) =>
      _committed(() => _repository.addContribution(goalId, amount));

  Future<void> delete(String goalId) => _committed(() => _repository.delete(goalId));

  Future<T> _committed<T>(Future<T> Function() write) async {
    final result = await write();
    _onChanged();
    return result;
  }
}
