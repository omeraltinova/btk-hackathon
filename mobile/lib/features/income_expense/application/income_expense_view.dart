import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';

import 'category_groups.dart';
import 'income_expense_providers.dart';
import 'income_expense_range.dart';
import 'income_expense_type.dart';
import 'recurring_analysis.dart';
import 'stable_sort.dart';

const int _monthsShown = 6;

/// Income and expense for one Istanbul month.
final class MonthlyTotals {
  const MonthlyTotals({
    required this.year,
    required this.month,
    required this.income,
    required this.expense,
  });

  final int year;
  final int month;
  final int income;
  final int expense;

  int get net => income - expense;
}

/// One category's share of the selected range. [percent] is rounded half up.
final class CategoryShare {
  const CategoryShare({required this.name, required this.kurus, required this.percent});

  final String name;
  final int kurus;
  final int percent;
}

/// Rows of one Istanbul calendar day, in the order the API returned them.
final class DayRecords {
  const DayRecords({required this.dayKey, required this.items});

  /// `yyyy-MM-dd` in Istanbul time.
  final String dayKey;
  final List<Transaction> items;
}

/// A subscription with the payments that match it inside the selected range.
final class SubscriptionAnalysis {
  const SubscriptionAnalysis({
    required this.subscription,
    required this.history,
    required this.paidKurus,
    required this.latestIncreaseKurus,
  });

  final Subscription subscription;

  /// Newest first.
  final List<Transaction> history;
  final int paidKurus;

  /// Null with fewer than two matched payments.
  final int? latestIncreaseKurus;
}

/// Everything the detail screen shows, derived from the fetched rows and the local
/// filters. Amounts stay in integer kuruş.
final class IncomeExpenseView {
  const IncomeExpenseView({
    required this.isRangeInverted,
    required this.rangeTyped,
    required this.rangeTotalKurus,
    required this.allTimeTotalKurus,
    required this.categorySetCount,
    required this.recurringIncomeKurus,
    required this.recurringExpenseKurus,
    required this.months,
    required this.categoryShares,
    required this.dayGroups,
    required this.subscriptions,
    required this.selectedSubscription,
    required this.categoryNames,
  });

  factory IncomeExpenseView.compute({
    required IncomeExpenseSnapshot snapshot,
    required IncomeExpenseType type,
    required IncomeExpenseDateRange range,
    required DateTime now,
    String? selectedSubscriptionId,
  }) {
    final categoryNames = <String, String>{
      for (final category in snapshot.categories) category.id: category.name,
    };
    final isRangeInverted = range.isInverted;
    final rangeAll = isRangeInverted
        ? const <Transaction>[]
        : snapshot.transactions
              .where((transaction) => range.containsDay(istanbulDayKey(transaction.occurredAt)))
              .toList(growable: false);
    final rangeTyped = rangeAll
        .where((transaction) => transaction.type == type.apiValue)
        .toList(growable: false);
    final allTyped = snapshot.transactions.where(
      (transaction) => transaction.type == type.apiValue,
    );

    final monthBuckets = <String, _MonthBucket>{};
    for (final transaction in rangeAll) {
      final key = istanbulDayKey(transaction.occurredAt).substring(0, 7);
      final bucket = monthBuckets.putIfAbsent(key, () => _MonthBucket());
      final kurus = Money.fromApi(transaction.amount);
      if (transaction.isIncome) {
        bucket.income += kurus;
      } else {
        bucket.expense += kurus;
      }
    }
    final sortedMonths = stableSorted(
      monthBuckets.entries,
      (left, right) => right.key.compareTo(left.key),
    );
    final months = [
      for (final entry in sortedMonths.take(_monthsShown))
        MonthlyTotals(
          year: int.parse(entry.key.substring(0, 4)),
          month: int.parse(entry.key.substring(5, 7)),
          income: entry.value.income,
          expense: entry.value.expense,
        ),
    ];

    final categoryTotals = <String, int>{};
    for (final transaction in rangeTyped) {
      final name = _categoryNameOf(transaction, categoryNames);
      categoryTotals[name] = (categoryTotals[name] ?? 0) + Money.fromApi(transaction.amount);
    }
    final categorySum = categoryTotals.values.fold<int>(0, (total, value) => total + value);
    final categoryShares = [
      for (final entry in stableSorted(
        categoryTotals.entries,
        (left, right) => right.value.compareTo(left.value),
      ))
        CategoryShare(
          name: entry.key,
          kurus: entry.value,
          percent: _roundedPercent(entry.value, categorySum),
        ),
    ];

    final dayBuckets = <String, List<Transaction>>{};
    for (final transaction in rangeTyped) {
      dayBuckets
          .putIfAbsent(istanbulDayKey(transaction.occurredAt), () => <Transaction>[])
          .add(transaction);
    }
    final dayGroups = [
      for (final entry in dayBuckets.entries) DayRecords(dayKey: entry.key, items: entry.value),
    ];

    final subscriptions = [
      for (final subscription in snapshot.subscriptions)
        _analyzeSubscription(subscription, rangeAll, now),
    ];
    SubscriptionAnalysis? selected;
    for (final analysis in subscriptions) {
      if (analysis.subscription.id == selectedSubscriptionId) {
        selected = analysis;
        break;
      }
    }
    selected ??= subscriptions.isEmpty ? null : subscriptions.first;

    var recurringIncome = 0;
    var recurringExpense = 0;
    for (final subscription in snapshot.subscriptions) {
      if (!subscription.isActive) continue;
      final monthly = Money.fromApi(subscription.monthlyEquivalent);
      if (subscription.type == IncomeExpenseType.income.apiValue) {
        recurringIncome += monthly;
      } else if (subscription.type == IncomeExpenseType.expense.apiValue) {
        recurringExpense += monthly;
      }
    }

    return IncomeExpenseView(
      isRangeInverted: isRangeInverted,
      rangeTyped: rangeTyped,
      rangeTotalKurus: _sumKurus(rangeTyped),
      allTimeTotalKurus: _sumKurus(allTyped),
      categorySetCount: categoriesForType(snapshot.categories, type).length,
      recurringIncomeKurus: recurringIncome,
      recurringExpenseKurus: recurringExpense,
      months: months,
      categoryShares: categoryShares,
      dayGroups: dayGroups,
      subscriptions: subscriptions,
      selectedSubscription: selected,
      categoryNames: categoryNames,
    );
  }

  final bool isRangeInverted;

  /// Range-filtered rows of the active type, in API order (newest first).
  final List<Transaction> rangeTyped;
  final int rangeTotalKurus;

  /// Active-type total of the latest 100 rows, ignoring the range.
  final int allTimeTotalKurus;
  final int categorySetCount;
  final int recurringIncomeKurus;
  final int recurringExpenseKurus;

  /// Newest month first, at most six months.
  final List<MonthlyTotals> months;

  /// Largest first.
  final List<CategoryShare> categoryShares;
  final List<DayRecords> dayGroups;
  final List<SubscriptionAnalysis> subscriptions;
  final SubscriptionAnalysis? selectedSubscription;
  final Map<String, String> categoryNames;

  int get recurringNetKurus => recurringIncomeKurus - recurringExpenseKurus;

  String categoryNameOf(Transaction transaction) => _categoryNameOf(transaction, categoryNames);
}

final class _MonthBucket {
  int income = 0;
  int expense = 0;
}

String _categoryNameOf(Transaction transaction, Map<String, String> names) {
  final categoryId = transaction.categoryId;
  if (categoryId == null || categoryId.isEmpty) return 'Kategorisiz';
  return names[categoryId] ?? 'Kategori';
}

SubscriptionAnalysis _analyzeSubscription(
  Subscription subscription,
  List<Transaction> transactions,
  DateTime now,
) {
  final history = subscriptionPaymentHistory(transactions, subscription, now);
  return SubscriptionAnalysis(
    subscription: subscription,
    history: history,
    paidKurus: subscriptionPaidTotalKurus(history),
    latestIncreaseKurus: subscriptionLatestIncreaseKurus(history),
  );
}

int _sumKurus(Iterable<Transaction> transactions) =>
    transactions.fold<int>(0, (total, transaction) => total + Money.fromApi(transaction.amount));

/// Round-half-up percentage in integer math, matching `Math.round` on the web.
int _roundedPercent(int part, int whole) => whole == 0 ? 0 : (200 * part + whole) ~/ (2 * whole);
