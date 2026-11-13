import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/models/json_readers.dart';

/// Rows read by the detail screen: the latest 100 transactions plus the category and
/// subscription lists that label and group them. [scope] is the visible profile the rows
/// belong to, so a stale profile's rows are never shown as the new one's.
final class IncomeExpenseSnapshot {
  const IncomeExpenseSnapshot({
    required this.scope,
    required this.transactions,
    required this.categories,
    required this.subscriptions,
  });

  final String? scope;
  final List<Transaction> transactions;
  final List<Category> categories;
  final List<Subscription> subscriptions;
}

final class IncomeExpenseSummarySnapshot {
  const IncomeExpenseSummarySnapshot({required this.scope, required this.summary});

  final String? scope;
  final TransactionSummary summary;
}

/// Creates recurring rows that fell due, as the web page does on open. Failures are
/// ignored; the reads still run on the rows that already exist.
final incomeExpenseMaterializeProvider = FutureProvider.autoDispose<void>((ref) async {
  ref.watch(activeScopeProvider);
  final api = ref.watch(apiClientProvider);
  try {
    await api.postJson('/api/recurring/materialize');
  } on Exception {
    return;
  }
}, retry: (_, _) => null);

final incomeExpenseSnapshotProvider = FutureProvider.autoDispose<IncomeExpenseSnapshot>((
  ref,
) async {
  final scope = ref.watch(activeScopeProvider);
  final materialized = ref.watch(incomeExpenseMaterializeProvider.future);
  final api = ref.watch(apiClientProvider);
  await materialized;
  final responses = await Future.wait<Object?>(<Future<Object?>>[
    api.getJson('/api/transactions', query: const <String, String>{'limit': '100'}),
    api.getJson('/api/categories'),
    api.getJson('/api/subscriptions'),
  ]);
  return IncomeExpenseSnapshot(
    scope: scope,
    transactions: _readRows(responses[0], Transaction.fromJson),
    categories: _readRows(responses[1], Category.fromJson),
    subscriptions: _readRows(responses[2], Subscription.fromJson),
  );
}, retry: (_, _) => null);

/// Current-month totals for the "Bu ay" strip. It is not affected by the date range.
final incomeExpenseSummaryProvider = FutureProvider.autoDispose<IncomeExpenseSummarySnapshot>((
  ref,
) async {
  final scope = ref.watch(activeScopeProvider);
  final materialized = ref.watch(incomeExpenseMaterializeProvider.future);
  final api = ref.watch(apiClientProvider);
  await materialized;
  final json = await api.getJson('/api/transactions/summary');
  return IncomeExpenseSummarySnapshot(
    scope: scope,
    summary: TransactionSummary.fromJson(json is JsonMap ? json : const <String, dynamic>{}),
  );
}, retry: (_, _) => null);

List<T> _readRows<T>(Object? payload, T Function(JsonMap row) fromJson) {
  if (payload is! List<dynamic>) return <T>[];
  return payload.whereType<JsonMap>().map(fromJson).toList(growable: false);
}
