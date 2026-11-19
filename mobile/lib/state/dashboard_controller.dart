import 'dart:async';

import 'package:cuzdan_kocu/core/network/api_error.dart';
import 'package:cuzdan_kocu/core/utils/category_groups.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/models/finance_models.dart';
import 'package:cuzdan_kocu/models/goal_models.dart';
import 'package:cuzdan_kocu/models/insight_models.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:cuzdan_kocu/state/notifications_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DashboardState {
  const DashboardState({
    this.transactions = const <TransactionModel>[],
    this.categories = const <CategoryModel>[],
    this.summary,
    this.subscriptions = const <SubscriptionModel>[],
    this.activeGoals = const <SavingGoalModel>[],
    this.allGoals = const <SavingGoalModel>[],
    this.goalProgressById = const <String, SavingGoalProgressModel>{},
    this.insights = const <ProactiveInsightModel>[],
    this.isLoading = false,
    this.isRefreshingInsights = false,
    this.error,
  });

  final List<TransactionModel> transactions;
  final List<CategoryModel> categories;
  final TransactionSummary? summary;
  final List<SubscriptionModel> subscriptions;
  final List<SavingGoalModel> activeGoals;
  final List<SavingGoalModel> allGoals;
  final Map<String, SavingGoalProgressModel> goalProgressById;
  final List<ProactiveInsightModel> insights;
  final bool isLoading;
  final bool isRefreshingInsights;
  final String? error;

  int get recurringMonthlyIncomeTotal => subscriptions
      .where((s) => s.isActive && s.type == 'income')
      .fold<int>(0, (sum, s) => sum + amountToKurus(s.monthlyEquivalent));

  int get recurringMonthlyExpenseTotal => subscriptions
      .where((s) => s.isActive && s.type == 'expense')
      .fold<int>(0, (sum, s) => sum + amountToKurus(s.monthlyEquivalent));

  int get recurringMonthlyNetTotal =>
      recurringMonthlyIncomeTotal - recurringMonthlyExpenseTotal;

  List<String> get merchantSuggestions {
    final seen = <String, String>{};
    for (final tx in transactions) {
      final m = tx.merchant?.trim();
      if (m != null && m.isNotEmpty) {
        seen.putIfAbsent(turkishLower(m), () => m);
      }
    }
    for (final sub in subscriptions) {
      final m = sub.merchant?.trim();
      if (m != null && m.isNotEmpty) {
        seen.putIfAbsent(turkishLower(m), () => m);
      }
    }
    final list = seen.values.toList();
    list.sort((a, b) => turkishLower(a).compareTo(turkishLower(b)));
    return list;
  }

  String categoryNameById(String? id) {
    if (id == null) return 'Kategorisiz';
    for (final cat in categories) {
      if (cat.id == id) return cat.name;
    }
    return 'Kategorisiz';
  }

  DashboardState copyWith({
    List<TransactionModel>? transactions,
    List<CategoryModel>? categories,
    TransactionSummary? summary,
    List<SubscriptionModel>? subscriptions,
    List<SavingGoalModel>? activeGoals,
    List<SavingGoalModel>? allGoals,
    Map<String, SavingGoalProgressModel>? goalProgressById,
    List<ProactiveInsightModel>? insights,
    bool? isLoading,
    bool? isRefreshingInsights,
    String? error,
    bool clearError = false,
  }) {
    return DashboardState(
      transactions: transactions ?? this.transactions,
      categories: categories ?? this.categories,
      summary: summary ?? this.summary,
      subscriptions: subscriptions ?? this.subscriptions,
      activeGoals: activeGoals ?? this.activeGoals,
      allGoals: allGoals ?? this.allGoals,
      goalProgressById: goalProgressById ?? this.goalProgressById,
      insights: insights ?? this.insights,
      isLoading: isLoading ?? this.isLoading,
      isRefreshingInsights: isRefreshingInsights ?? this.isRefreshingInsights,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class DashboardNotifier extends Notifier<DashboardState> {
  final Map<String, Timer> _pendingInsightDismissals = <String, Timer>{};
  final Map<String, ProactiveInsightModel> _dismissBackups =
      <String, ProactiveInsightModel>{};

  @override
  DashboardState build() {
    ref.onDispose(() {
      for (final timer in _pendingInsightDismissals.values) {
        timer.cancel();
      }
      _pendingInsightDismissals.clear();
      _dismissBackups.clear();
    });

    final auth = ref.watch(authProvider);
    if (auth.isAuthenticated) {
      Future<void>.microtask(load);
    }
    return const DashboardState();
  }

  Future<void> load() async {
    if (!ref.read(authProvider).isAuthenticated) return;
    state = state.copyWith(isLoading: true, clearError: true);
    final api = ref.read(apiClientProvider);

    // Step 1: Non-fatal materialization of due recurring records before reads.
    try {
      await api.postJson('/api/recurring/materialize');
    } catch (_) {
      // Swallowed intentionally so dashboard still renders even if materialize fails.
    }

    // Step 2: Parallel scoped reads.
    try {
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        api.getJson(
          '/api/transactions',
          queryParameters: const {'limit': '100'},
        ),
        api.getJson('/api/categories'),
        api.getJson('/api/transactions/summary'),
        api.getJson('/api/subscriptions'),
        api.getJson('/api/saving-goals'),
        api.getJson('/api/insights'),
      ]);

      final txList = (results[0] as List<dynamic>? ?? const <dynamic>[])
          .map((e) => TransactionModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final catList = sortCategories(
        (results[1] as List<dynamic>? ?? const <dynamic>[])
            .map((e) => CategoryModel.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
      final summary = results[2] is Map<String, dynamic>
          ? TransactionSummary.fromJson(results[2] as Map<String, dynamic>)
          : null;
      final subList = (results[3] as List<dynamic>? ?? const <dynamic>[])
          .map((e) => SubscriptionModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final allGoals = (results[4] as List<dynamic>? ?? const <dynamic>[])
          .map((e) => SavingGoalModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final activeGoals = allGoals.where((g) => g.isActive).toList();
      final insightList = (results[5] as List<dynamic>? ?? const <dynamic>[])
          .map((e) => ProactiveInsightModel.fromJson(e as Map<String, dynamic>))
          .where((i) => !i.isDismissed)
          .toList();

      state = state.copyWith(
        transactions: txList,
        categories: catList,
        summary: summary,
        subscriptions: subList,
        allGoals: allGoals,
        activeGoals: activeGoals,
        insights: insightList,
        isLoading: false,
      );
      ref.read(notificationsProvider.notifier).syncFromInsights(insightList);

      // Step 3: Load progress for active goals in parallel.
      if (activeGoals.isNotEmpty) {
        final progressEntries = await Future.wait<SavingGoalProgressModel?>(
          activeGoals.map((goal) async {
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
        final map = <String, SavingGoalProgressModel>{};
        for (final entry in progressEntries) {
          if (entry != null) map[entry.goal.id] = entry;
        }
        state = state.copyWith(goalProgressById: map);
      } else {
        state = state.copyWith(
          goalProgressById: const <String, SavingGoalProgressModel>{},
        );
      }
    } on ApiError catch (err) {
      state = state.copyWith(isLoading: false, error: err.detail);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        error: 'Bütçe verileri yüklenemedi, biraz sonra tekrar dener misin?',
      );
    }
  }

  Future<void> refreshSummary() async {
    try {
      final raw = await ref
          .read(apiClientProvider)
          .getJson('/api/transactions/summary');
      if (raw is Map<String, dynamic>) {
        state = state.copyWith(summary: TransactionSummary.fromJson(raw));
      }
    } catch (_) {
      // Non-blocking refresh.
    }
  }

  Future<void> refreshInsights({bool surfaceError = false}) async {
    state = state.copyWith(isRefreshingInsights: true);
    try {
      final raw = await ref
          .read(apiClientProvider)
          .postJson('/api/insights/refresh');
      final items = (raw as List<dynamic>? ?? const <dynamic>[])
          .map((e) => ProactiveInsightModel.fromJson(e as Map<String, dynamic>))
          .where((i) => !i.isDismissed)
          .toList();
      state = state.copyWith(
        insights: items,
        isRefreshingInsights: false,
        clearError: surfaceError,
      );
      ref.read(notificationsProvider.notifier).syncFromInsights(items);
    } catch (_) {
      state = state.copyWith(
        isRefreshingInsights: false,
        error: surfaceError
            ? 'Koç notları yenilenemedi, tekrar dener misin?'
            : state.error,
      );
    }
  }

  void dismissInsightWithUndo(
    String insightId, {
    void Function(String errorMessage)? onError,
  }) {
    final idx = state.insights.indexWhere((i) => i.id == insightId);
    if (idx == -1 || _pendingInsightDismissals.containsKey(insightId)) return;
    final target = state.insights[idx];
    _dismissBackups[insightId] = target;
    final remaining = state.insights.where((i) => i.id != insightId).toList();
    state = state.copyWith(insights: remaining);
    ref.read(notificationsProvider.notifier).syncFromInsights(remaining);

    _pendingInsightDismissals[insightId] = Timer(
      const Duration(seconds: 5),
      () async {
        _pendingInsightDismissals.remove(insightId);
        final backup = _dismissBackups.remove(insightId);
        try {
          await ref
              .read(apiClientProvider)
              .patchJson('/api/insights/$insightId/dismiss');
        } catch (_) {
          if (backup != null && !state.insights.any((i) => i.id == insightId)) {
            final restored = <ProactiveInsightModel>[backup, ...state.insights];
            state = state.copyWith(
              insights: restored,
              error: 'Koç notu kapatılamadı, tekrar dener misin?',
            );
            ref.read(notificationsProvider.notifier).syncFromInsights(restored);
          }
          onError?.call('Koç notu kapatılamadı, tekrar dener misin?');
        }
      },
    );
  }

  void undoDismissInsight(String insightId) {
    final timer = _pendingInsightDismissals.remove(insightId);
    timer?.cancel();
    final backup = _dismissBackups.remove(insightId);
    if (backup != null && !state.insights.any((i) => i.id == insightId)) {
      final restored = <ProactiveInsightModel>[backup, ...state.insights];
      state = state.copyWith(insights: restored);
      ref.read(notificationsProvider.notifier).syncFromInsights(restored);
    }
  }

  /// Resolves a typed category name into an existing visible category ID or
  /// creates a new custom category, enforcing opposite-type & envelope guards.
  Future<String?> resolveOrCreateCategory({
    required String rawInput,
    required String type,
  }) async {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return null;
    final folded = turkishLower(trimmed);

    final compatible = categoriesForType(state.categories, type);
    for (final cat in compatible) {
      if (turkishLower(cat.name) == folded) return cat.id;
    }

    // Check if an existing category with that name belongs to the opposite type.
    for (final cat in state.categories) {
      if (turkishLower(cat.name) == folded) {
        if (type == 'income') {
          throw const ApiError(
            422,
            'Bu kategori gider/zarf için ayrılmış; gelir için ayrı bir kategori seç.',
          );
        } else {
          throw const ApiError(
            422,
            'Bu kategori gelir için ayrılmış; gider için ayrı bir kategori seç.',
          );
        }
      }
    }

    if (trimmed.length < 2) {
      throw const ApiError(422, 'Yeni kategori adı en az iki karakter olmalı.');
    }

    try {
      final raw = await ref
          .read(apiClientProvider)
          .postJson(
            '/api/categories',
            body: <String, dynamic>{'name': trimmed},
          );
      final created = CategoryModel.fromJson(raw as Map<String, dynamic>);
      final filtered =
          state.categories
              .where((c) => turkishLower(c.name) != turkishLower(created.name))
              .toList()
            ..add(created);
      state = state.copyWith(categories: sortCategories(filtered));
      return created.id;
    } on ApiError {
      rethrow;
    } catch (_) {
      throw const ApiError(500, 'Kategori eklenemedi, tekrar dener misin?');
    }
  }

  Future<TransactionModel> createTransaction({
    required String amount,
    required String type,
    required String merchant,
    required DateTime occurredAt,
    String? categoryId,
    String? description,
    String source = 'manual',
    String? receiptImageUrl,
    Map<String, dynamic>? rawOcrData,
  }) async {
    final raw = await ref
        .read(apiClientProvider)
        .postJson(
          '/api/transactions',
          body: <String, dynamic>{
            'amount': amount,
            'type': type,
            'category_id': categoryId,
            'merchant': merchant.trim(),
            'description': (description == null || description.trim().isEmpty)
                ? null
                : description.trim(),
            'occurred_at': toUtcIsoString(occurredAt),
            'source': source,
            'receipt_image_url': ?receiptImageUrl,
            'raw_ocr_data': ?rawOcrData,
          },
        );
    final created = TransactionModel.fromJson(raw as Map<String, dynamic>);
    final next = <TransactionModel>[
      created,
      ...state.transactions.where((t) => t.id != created.id),
    ];
    state = state.copyWith(transactions: next);
    unawaited(refreshSummary());
    unawaited(refreshInsights());
    return created;
  }

  void registerConfirmedReceipt(TransactionModel created) {
    final next = <TransactionModel>[
      created,
      ...state.transactions.where((t) => t.id != created.id),
    ];
    state = state.copyWith(transactions: next);
    unawaited(refreshSummary());
    unawaited(refreshInsights());
  }

  Future<TransactionModel> updateTransaction({
    required String id,
    required String amount,
    required String type,
    required String merchant,
    required DateTime occurredAt,
    String? categoryId,
    String? description,
  }) async {
    final raw = await ref
        .read(apiClientProvider)
        .patchJson(
          '/api/transactions/$id',
          body: <String, dynamic>{
            'amount': amount,
            'type': type,
            'category_id': categoryId,
            'merchant': merchant.trim(),
            'description': (description == null || description.trim().isEmpty)
                ? null
                : description.trim(),
            'occurred_at': toUtcIsoString(occurredAt),
          },
        );
    final updated = TransactionModel.fromJson(raw as Map<String, dynamic>);
    state = state.copyWith(
      transactions: state.transactions
          .map((t) => t.id == updated.id ? updated : t)
          .toList(),
    );
    unawaited(refreshSummary());
    unawaited(refreshInsights());
    return updated;
  }

  Future<void> deleteTransaction(String id) async {
    await ref.read(apiClientProvider).deleteJson('/api/transactions/$id');
    state = state.copyWith(
      transactions: state.transactions.where((t) => t.id != id).toList(),
    );
    unawaited(refreshSummary());
    unawaited(refreshInsights());
  }

  Future<SubscriptionModel> createSubscription({
    required String name,
    required String merchant,
    required String amount,
    required String type,
    required String billingCycle,
    int? recurrenceInterval,
    String? recurrenceUnit,
    String? nextBillingDate,
    String? categoryId,
  }) async {
    final raw = await ref
        .read(apiClientProvider)
        .postJson(
          '/api/subscriptions',
          body: <String, dynamic>{
            'name': name.trim(),
            'merchant': merchant.trim(),
            'amount': amount,
            'type': type,
            'billing_cycle': billingCycle,
            'recurrence_interval': billingCycle == 'custom'
                ? recurrenceInterval
                : null,
            'recurrence_unit': billingCycle == 'custom' ? recurrenceUnit : null,
            'next_billing_date':
                (nextBillingDate == null || nextBillingDate.trim().isEmpty)
                ? null
                : nextBillingDate.trim(),
            'category_id': categoryId,
            'is_active': true,
          },
        );
    final created = SubscriptionModel.fromJson(raw as Map<String, dynamic>);
    state = state.copyWith(
      subscriptions: <SubscriptionModel>[created, ...state.subscriptions],
    );
    unawaited(refreshInsights());
    return created;
  }

  Future<SubscriptionModel> updateSubscription({
    required String id,
    required Map<String, dynamic> body,
  }) async {
    final raw = await ref
        .read(apiClientProvider)
        .patchJson('/api/subscriptions/$id', body: body);
    final updated = SubscriptionModel.fromJson(raw as Map<String, dynamic>);
    state = state.copyWith(
      subscriptions: state.subscriptions
          .map((s) => s.id == updated.id ? updated : s)
          .toList(),
    );
    unawaited(refreshInsights());
    return updated;
  }

  Future<void> deleteSubscription(String id) async {
    await ref.read(apiClientProvider).deleteJson('/api/subscriptions/$id');
    state = state.copyWith(
      subscriptions: state.subscriptions.where((s) => s.id != id).toList(),
    );
    unawaited(refreshInsights());
  }
}

final dashboardProvider = NotifierProvider<DashboardNotifier, DashboardState>(
  DashboardNotifier.new,
);
