import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/domain.dart';
import '../data/models/transaction.dart';
import 'providers.dart';

/// Simple fetch-state wrapper for list screens.
class FetchState<T> {
  const FetchState({this.data, this.loading = false, this.error});

  final T? data;
  final bool loading;
  final String? error;

  FetchState<T> copyWith({T? data, bool? loading, String? error, bool clearError = false}) =>
      FetchState(
        data: data ?? this.data,
        loading: loading ?? this.loading,
        error: clearError ? null : (error ?? this.error),
      );
}

/// Transactions + summary + insights + subscriptions, refetched together after
/// mutations via [bumpDataVersion].
final StateProvider<int> dataVersionProvider = StateProvider<int>((ref) => 0);

void bumpDataVersion(WidgetRef ref) {
  ref.read(dataVersionProvider.notifier).state++;
}

/// Pending lesson prompt: the Learn screen hands a lesson request to the chat
/// screen ("Koçtan ders iste" flow).
final StateProvider<String?> lessonPromptProvider = StateProvider<String?>((ref) => null);

final FutureProvider<TransactionSummary> summaryProvider =
    FutureProvider<TransactionSummary>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.read(transactionRepoProvider).summary();
});

final FutureProvider<List<Transaction>> transactionsProvider =
    FutureProvider<List<Transaction>>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.read(transactionRepoProvider).list();
});

final FutureProvider<List<Category>> categoriesProvider =
    FutureProvider<List<Category>>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.read(categoryRepoProvider).list();
});

final FutureProvider<List<Subscription>> subscriptionsProvider =
    FutureProvider<List<Subscription>>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.read(subscriptionRepoProvider).list();
});

final FutureProvider<List<ProactiveInsight>> insightsProvider =
    FutureProvider<List<ProactiveInsight>>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.read(insightRepoProvider).list();
});

final FutureProvider<List<SavingGoal>> goalsProvider =
    FutureProvider<List<SavingGoal>>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.read(goalRepoProvider).list();
});

final FutureProvider<List<MemoryEntry>> memoryProvider =
    FutureProvider<List<MemoryEntry>>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.read(memoryRepoProvider).list();
});

final FutureProvider<List<ConversationListItem>> conversationsProvider =
    FutureProvider<List<ConversationListItem>>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.read(conversationRepoProvider).list();
});
