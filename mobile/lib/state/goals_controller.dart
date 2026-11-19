import 'package:cuzdan_kocu/core/network/api_error.dart';
import 'package:cuzdan_kocu/core/utils/category_groups.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/models/finance_models.dart';
import 'package:cuzdan_kocu/models/goal_models.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:cuzdan_kocu/state/dashboard_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class GoalsState {
  const GoalsState({
    this.goals = const <SavingGoalModel>[],
    this.progressByGoalId = const <String, SavingGoalProgressModel>{},
    this.categories = const <CategoryModel>[],
    this.transactions = const <TransactionModel>[],
    this.summary,
    this.isLoading = false,
    this.isSaving = false,
    this.error,
    this.milestoneAnnouncement,
  });

  final List<SavingGoalModel> goals;
  final Map<String, SavingGoalProgressModel> progressByGoalId;
  final List<CategoryModel> categories;
  final List<TransactionModel> transactions;
  final TransactionSummary? summary;
  final bool isLoading;
  final bool isSaving;
  final String? error;
  final String? milestoneAnnouncement;

  List<SavingGoalModel> get accumulationGoals =>
      goals.where((g) => g.isAccumulation).toList();

  List<SavingGoalModel> get reductionGoals =>
      goals.where((g) => !g.isAccumulation).toList();

  /// Active envelopes with positive budget, sorted by web priority:
  /// over (0) -> watch (1) -> savings_goal (2) -> safe (3).
  List<TransactionBudgetEnvelope> get activeOrderedEnvelopes {
    final raw = summary?.envelopes ?? const <TransactionBudgetEnvelope>[];
    final active = raw.where((e) => amountToKurus(e.budget) > 0).toList();
    int rank(TransactionBudgetEnvelope env) {
      if (amountToKurus(env.budget) <= 0) return 4;
      if (env.status == 'over') return 0;
      if (env.status == 'watch') return 1;
      if (env.isSavingsGoal) return 2;
      return 3;
    }

    final indexed = active.asMap().entries.toList();
    indexed.sort((a, b) {
      final r = rank(a.value).compareTo(rank(b.value));
      return r != 0 ? r : a.key.compareTo(b.key);
    });
    return indexed.map((e) => e.value).toList();
  }

  GoalsState copyWith({
    List<SavingGoalModel>? goals,
    Map<String, SavingGoalProgressModel>? progressByGoalId,
    List<CategoryModel>? categories,
    List<TransactionModel>? transactions,
    TransactionSummary? summary,
    bool? isLoading,
    bool? isSaving,
    String? error,
    bool clearError = false,
    String? milestoneAnnouncement,
    bool clearMilestone = false,
  }) {
    return GoalsState(
      goals: goals ?? this.goals,
      progressByGoalId: progressByGoalId ?? this.progressByGoalId,
      categories: categories ?? this.categories,
      transactions: transactions ?? this.transactions,
      summary: summary ?? this.summary,
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      error: clearError ? null : (error ?? this.error),
      milestoneAnnouncement: clearMilestone
          ? null
          : (milestoneAnnouncement ?? this.milestoneAnnouncement),
    );
  }
}

class GoalsNotifier extends Notifier<GoalsState> {
  final Map<String, double> _previousProgress = <String, double>{};
  bool _hasHydratedOnce = false;

  @override
  GoalsState build() {
    final auth = ref.watch(authProvider);
    _previousProgress.clear();
    _hasHydratedOnce = false;
    if (auth.isAuthenticated) {
      Future<void>.microtask(loadAll);
    }
    return const GoalsState();
  }

  void clearMilestone() {
    if (state.milestoneAnnouncement != null) {
      state = state.copyWith(clearMilestone: true);
    }
  }

  Future<void> loadAll() async {
    if (!ref.read(authProvider).isAuthenticated) return;
    state = state.copyWith(isLoading: true, clearError: true);
    final api = ref.read(apiClientProvider);

    try {
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        api.getJson('/api/categories'),
        api.getJson('/api/saving-goals'),
        api.getJson(
          '/api/transactions',
          queryParameters: const {'limit': '100'},
        ),
        api.getJson('/api/transactions/summary'),
      ]);

      final categories = sortCategories(
        (results[0] as List<dynamic>? ?? const <dynamic>[])
            .map((e) => CategoryModel.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
      final goals = (results[1] as List<dynamic>? ?? const <dynamic>[])
          .map((e) => SavingGoalModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final transactions = (results[2] as List<dynamic>? ?? const <dynamic>[])
          .map((e) => TransactionModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final summary = results[3] is Map<String, dynamic>
          ? TransactionSummary.fromJson(results[3] as Map<String, dynamic>)
          : null;

      final progressList = await Future.wait<SavingGoalProgressModel?>(
        goals.map((goal) async {
          try {
            final raw = await api.getJson(
              '/api/saving-goals/${goal.id}/progress',
            );
            if (raw is Map<String, dynamic>) {
              return SavingGoalProgressModel.fromJson(raw);
            }
          } catch (_) {
            return null;
          }
          return null;
        }),
      );

      final progressMap = <String, SavingGoalProgressModel>{};
      for (final p in progressList) {
        if (p != null) progressMap[p.goal.id] = p;
      }

      String? milestoneMsg;
      if (_hasHydratedOnce) {
        milestoneMsg = _detectMilestoneCrossing(goals, progressMap);
      }
      _previousProgress
        ..clear()
        ..addEntries(
          progressMap.entries.map(
            (e) => MapEntry<String, double>(e.key, e.value.clampedPercent),
          ),
        );
      _hasHydratedOnce = true;

      state = state.copyWith(
        goals: goals,
        progressByGoalId: progressMap,
        categories: categories,
        transactions: transactions,
        summary: summary,
        isLoading: false,
        milestoneAnnouncement: milestoneMsg,
      );
    } on ApiError catch (err) {
      state = state.copyWith(isLoading: false, error: err.detail);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        error: 'Akıllı hedefler yüklenemedi.',
      );
    }
  }

  String? _detectMilestoneCrossing(
    List<SavingGoalModel> goals,
    Map<String, SavingGoalProgressModel> progressMap,
  ) {
    const thresholds = <int>[100, 75, 50, 25];
    for (final goal in goals) {
      final prev = _previousProgress[goal.id];
      final current = progressMap[goal.id]?.clampedPercent;
      if (prev == null || current == null) continue;
      for (final threshold in thresholds) {
        if (prev < threshold && current >= threshold) {
          return switch (threshold) {
            100 => '${goal.title}: Hedef tamamlandı. Harika iş!',
            75 => "${goal.title}: Son düzlük. Hedefin %75'ine ulaştın.",
            50 => "${goal.title}: Yarısını geçtin. Hedefin %50'si tamam.",
            _ => "${goal.title}: Güzel başlangıç! Hedefin %25'ine ulaştın.",
          };
        }
      }
    }
    return null;
  }

  Future<void> createAccumulationGoal({
    required String title,
    required String targetAmount,
    required String currentAmount,
    required DateTime targetDate,
  }) async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      // Match web noon Istanbul (+03:00) timestamp -> UTC 09:00.
      final targetUtc = DateTime.utc(
        targetDate.year,
        targetDate.month,
        targetDate.day,
        9,
        0,
      );
      await ref
          .read(apiClientProvider)
          .postJson(
            '/api/saving-goals',
            body: <String, dynamic>{
              'goal_type': 'accumulation',
              'title': title.trim(),
              'target_amount': targetAmount,
              'current_amount': currentAmount,
              'target_date': targetUtc.toIso8601String(),
            },
          );
      state = state.copyWith(isSaving: false);
      await loadAll();
      await ref.read(dashboardProvider.notifier).load();
    } catch (_) {
      state = state.copyWith(isSaving: false);
      rethrow;
    }
  }

  Future<void> createReductionGoal({
    required String categoryId,
    required String targetReductionPercent,
  }) async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      await ref
          .read(apiClientProvider)
          .postJson(
            '/api/saving-goals',
            body: <String, dynamic>{
              'goal_type': 'expense_reduction',
              'category_id': categoryId,
              'target_reduction_percent': targetReductionPercent,
            },
          );
      state = state.copyWith(isSaving: false);
      await loadAll();
      await ref.read(dashboardProvider.notifier).load();
    } catch (_) {
      state = state.copyWith(isSaving: false);
      rethrow;
    }
  }

  Future<void> contributeToGoal(String goalId, String amount) async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      await ref
          .read(apiClientProvider)
          .patchJson(
            '/api/saving-goals/$goalId',
            body: <String, dynamic>{'contribution_amount': amount},
          );
      state = state.copyWith(isSaving: false);
      await loadAll();
      await ref.read(dashboardProvider.notifier).load();
    } catch (_) {
      state = state.copyWith(isSaving: false);
      rethrow;
    }
  }

  Future<void> updateGoalStatus(String goalId, String status) async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      await ref
          .read(apiClientProvider)
          .patchJson(
            '/api/saving-goals/$goalId',
            body: <String, dynamic>{'status': status},
          );
      state = state.copyWith(isSaving: false);
      await loadAll();
      await ref.read(dashboardProvider.notifier).load();
    } catch (_) {
      state = state.copyWith(isSaving: false);
      rethrow;
    }
  }

  Future<void> deleteGoal(String goalId) async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      await ref.read(apiClientProvider).deleteJson('/api/saving-goals/$goalId');
      state = state.copyWith(isSaving: false);
      await loadAll();
      await ref.read(dashboardProvider.notifier).load();
    } catch (_) {
      state = state.copyWith(isSaving: false);
      rethrow;
    }
  }

  // ---- Envelopes ----

  Future<String?> createEnvelope({
    required String name,
    required String budgetMonthly,
  }) async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      final raw = await ref
          .read(apiClientProvider)
          .postJson(
            '/api/categories/envelopes',
            body: <String, dynamic>{
              'name': name.trim(),
              'budget_monthly': budgetMonthly,
            },
          );
      final created = CategoryModel.fromJson(raw as Map<String, dynamic>);
      state = state.copyWith(isSaving: false);
      await loadAll();
      await ref.read(dashboardProvider.notifier).refreshSummary();
      final matched = state.activeOrderedEnvelopes.where(
        (e) => turkishLower(e.categoryName) == turkishLower(created.name),
      );
      return matched.isNotEmpty ? matched.first.slug : null;
    } catch (_) {
      state = state.copyWith(isSaving: false);
      rethrow;
    }
  }

  Future<void> updateEnvelopeBudget({
    required String slug,
    required String budgetMonthly,
  }) async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      await ref
          .read(apiClientProvider)
          .patchJson(
            '/api/categories/envelopes/$slug',
            body: <String, dynamic>{'budget_monthly': budgetMonthly},
          );
      state = state.copyWith(isSaving: false);
      await loadAll();
      await ref.read(dashboardProvider.notifier).refreshSummary();
    } catch (_) {
      state = state.copyWith(isSaving: false);
      rethrow;
    }
  }

  Future<void> deleteEnvelope(String slug) async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      await ref
          .read(apiClientProvider)
          .deleteJson('/api/categories/envelopes/$slug');
      state = state.copyWith(isSaving: false);
      await loadAll();
      await ref.read(dashboardProvider.notifier).refreshSummary();
    } catch (_) {
      state = state.copyWith(isSaving: false);
      rethrow;
    }
  }
}

final goalsProvider = NotifierProvider<GoalsNotifier, GoalsState>(
  GoalsNotifier.new,
);
