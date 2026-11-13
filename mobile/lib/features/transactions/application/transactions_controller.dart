import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/features/transactions/application/transaction_rules.dart';
import 'package:cuzdan_kocu/features/transactions/data/transactions_repository.dart';

/// Everything the İşlemler tab shows for the visible profile.
class TransactionsSnapshot {
  const TransactionsSnapshot({
    required this.transactions,
    required this.categories,
    required this.subscriptions,
    this.busySubscriptionIds = const <String>{},
  });

  final List<Transaction> transactions;

  /// Already sorted with [sortCategories].
  final List<Category> categories;
  final List<Subscription> subscriptions;

  /// Recurring rules with a write in flight; their row actions are disabled.
  final Set<String> busySubscriptionIds;

  TransactionsSnapshot copyWith({
    List<Transaction>? transactions,
    List<Category>? categories,
    List<Subscription>? subscriptions,
    Set<String>? busySubscriptionIds,
  }) => TransactionsSnapshot(
    transactions: transactions ?? this.transactions,
    categories: categories ?? this.categories,
    subscriptions: subscriptions ?? this.subscriptions,
    busySubscriptionIds: busySubscriptionIds ?? this.busySubscriptionIds,
  );
}

/// The visible profile's data, or null while it is reloading. A profile switch keeps
/// the previous profile's value in state, and that value must not show up.
TransactionsSnapshot? visibleSnapshot(AsyncValue<TransactionsSnapshot> state) =>
    state.isLoading ? null : state.value;

final transactionsRepositoryProvider = Provider<TransactionsRepository>(
  (ref) => TransactionsRepository(ref.watch(apiClientProvider)),
);

/// Transactions, categories and recurring rules. Rebuilds (and materializes due
/// recurring rules again) whenever the visible profile changes.
final transactionsControllerProvider =
    AsyncNotifierProvider<TransactionsController, TransactionsSnapshot>(TransactionsController.new);

class TransactionsController extends AsyncNotifier<TransactionsSnapshot> {
  @override
  Future<TransactionsSnapshot> build() {
    ref.watch(activeScopeProvider);
    return _load();
  }

  /// Categories of the visible profile; empty until the first load completes.
  List<Category> get visibleCategories => visibleSnapshot(state)?.categories ?? const <Category>[];

  /// Pull-to-refresh. Keeps the current data on screen and rethrows on failure.
  Future<void> refresh() async {
    state = AsyncData(await _load());
  }

  Future<Transaction> createTransaction(TransactionInput input) async {
    final created = await ref.read(transactionsRepositoryProvider).createTransaction(input);
    _patch(
      (current) => current.copyWith(
        transactions: <Transaction>[
          created,
          ...current.transactions.where((item) => item.id != created.id),
        ],
      ),
    );
    return created;
  }

  Future<Transaction> updateTransaction(String id, TransactionInput input) async {
    final updated = await ref.read(transactionsRepositoryProvider).updateTransaction(id, input);
    _patch(
      (current) => current.copyWith(
        transactions: <Transaction>[
          for (final item in current.transactions) item.id == id ? updated : item,
        ],
      ),
    );
    return updated;
  }

  Future<void> deleteTransaction(String id) async {
    await ref.read(transactionsRepositoryProvider).deleteTransaction(id);
    _patch(
      (current) => current.copyWith(
        transactions: current.transactions.where((item) => item.id != id).toList(growable: false),
      ),
    );
  }

  /// Turns the category field into a category id. Matches an allowed category, or
  /// creates a new one. A name that belongs to the other type is refused.
  Future<String?> resolveCategoryId({
    required String input,
    required String type,
    required Iterable<Category> allowed,
  }) async {
    final typed = input.trim();
    if (typed.isEmpty) return null;
    final matched = findCategoryByInput(allowed, typed);
    if (matched != null) return matched.id;
    if (findCategoryByInput(visibleCategories, typed) != null) {
      throw TransactionFormError(unavailableCategoryMessage(type));
    }
    if (typed.length < 2) {
      throw const TransactionFormError('Yeni kategori adı en az iki karakter olmalı.');
    }
    final created = await createCategory(typed);
    return created.id;
  }

  Future<Category> createCategory(String name) async {
    final created = await ref.read(transactionsRepositoryProvider).createCategory(name);
    final createdName = trLower(created.name);
    _patch(
      (current) => current.copyWith(
        categories: sortCategories(<Category>[
          for (final item in current.categories)
            if (item.id != created.id &&
                !(item.userId == null && trLower(item.name) == createdName))
              item,
          created,
        ]),
      ),
    );
    return created;
  }

  Future<Subscription> createSubscription(SubscriptionInput input) async {
    final created = await ref.read(transactionsRepositoryProvider).createSubscription(input);
    _patch(
      (current) => current.copyWith(
        subscriptions: <Subscription>[
          created,
          ...current.subscriptions.where((item) => item.id != created.id),
        ],
      ),
    );
    return created;
  }

  Future<Subscription> updateSubscription(String id, SubscriptionInput input) => _withBusy(
    id,
    () async {
      final updated = await ref.read(transactionsRepositoryProvider).updateSubscription(id, input);
      _replaceSubscription(updated);
      return updated;
    },
  );

  Future<void> toggleSubscription(Subscription subscription) =>
      _withBusy(subscription.id, () async {
        final updated = await ref
            .read(transactionsRepositoryProvider)
            .setSubscriptionActive(subscription.id, isActive: !subscription.isActive);
        _replaceSubscription(updated);
      });

  Future<void> deleteSubscription(String id) => _withBusy(id, () async {
    await ref.read(transactionsRepositoryProvider).deleteSubscription(id);
    _patch(
      (current) => current.copyWith(
        subscriptions: current.subscriptions.where((item) => item.id != id).toList(growable: false),
      ),
    );
  });

  Future<TransactionsSnapshot> _load() async {
    final repository = ref.read(transactionsRepositoryProvider);
    await repository.materialize();
    final (transactions, categories, subscriptions) = await (
      repository.fetchTransactions(),
      repository.fetchCategories(),
      repository.fetchSubscriptions(),
    ).wait;
    return TransactionsSnapshot(
      transactions: transactions,
      categories: sortCategories(categories),
      subscriptions: subscriptions,
    );
  }

  /// Applies a change only once the snapshot exists. Before the first load the
  /// next build fetches fresh data anyway.
  void _patch(TransactionsSnapshot Function(TransactionsSnapshot current) update) {
    final current = visibleSnapshot(state);
    if (current != null) state = AsyncData(update(current));
  }

  void _replaceSubscription(Subscription updated) {
    _patch(
      (current) => current.copyWith(
        subscriptions: <Subscription>[
          for (final item in current.subscriptions) item.id == updated.id ? updated : item,
        ],
      ),
    );
  }

  Future<T> _withBusy<T>(String id, Future<T> Function() action) async {
    _patch(
      (current) =>
          current.copyWith(busySubscriptionIds: <String>{...current.busySubscriptionIds, id}),
    );
    try {
      return await action();
    } finally {
      _patch(
        (current) => current.copyWith(
          busySubscriptionIds: current.busySubscriptionIds.where((item) => item != id).toSet(),
        ),
      );
    }
  }
}
