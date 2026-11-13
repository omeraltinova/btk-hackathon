import '../models/models.dart';
import 'category_groups.dart';
import 'formatters.dart';

class RecurringHistoryPoint {
  const RecurringHistoryPoint({
    required this.transactionId,
    required this.occurredAt,
    required this.dateLabel,
    required this.monthLabel,
    required this.amountKurus,
    required this.amountFormatted,
    this.merchant,
  });

  final String transactionId;
  final String occurredAt;
  final String dateLabel;
  final String monthLabel;
  final int amountKurus;
  final String amountFormatted;
  final String? merchant;
}

class RecurringPaymentAnalysis {
  const RecurringPaymentAnalysis({
    required this.subscription,
    required this.categoryName,
    required this.currentAmountKurus,
    required this.monthlyEquivalentKurus,
    required this.cycleLabel,
    required this.history,
    this.previousAmountKurus,
    this.latestTransactionAmountKurus,
    this.deltaKurus,
    this.deltaPercent,
  });

  final SubscriptionItem subscription;
  final String categoryName;
  final int currentAmountKurus;
  final int monthlyEquivalentKurus;
  final String cycleLabel;
  final List<RecurringHistoryPoint> history;
  final int? previousAmountKurus;
  final int? latestTransactionAmountKurus;
  final int? deltaKurus;
  final double? deltaPercent;
}

int monthlyEquivalentKurus(SubscriptionItem subscription) {
  final amount = amountToKurus(subscription.amount);
  switch (subscription.billingCycle) {
    case BillingCycle.weekly:
      return ((amount * 52) / 12).round();
    case BillingCycle.yearly:
      return (amount / 12).round();
    case BillingCycle.custom:
      final interval =
          subscription.billingInterval > 0 ? subscription.billingInterval : 1;
      switch (subscription.billingUnit) {
        case BillingUnit.day:
          return ((amount * 30) / interval).round();
        case BillingUnit.week:
          return ((amount * 52) / (12 * interval)).round();
        case BillingUnit.month:
          return (amount / interval).round();
        case BillingUnit.year:
          return (amount / (12 * interval)).round();
      }
    case BillingCycle.monthly:
      return amount;
  }
}

String cycleText(SubscriptionItem subscription) {
  switch (subscription.billingCycle) {
    case BillingCycle.weekly:
      return 'Haftalık';
    case BillingCycle.monthly:
      return 'Aylık';
    case BillingCycle.yearly:
      return 'Yıllık';
    case BillingCycle.custom:
      final interval =
          subscription.billingInterval > 0 ? subscription.billingInterval : 1;
      return 'Her $interval ${subscription.billingUnit.labelTR}';
  }
}

List<String> _tokenizeName(String value) {
  final cleaned = normalizeTurkishText(value)
      .replaceAll(RegExp(r'[^a-z0-9ğüşıöç\s]+'), ' ');
  return cleaned
      .split(RegExp(r'\s+'))
      .where((token) => token.length >= 3)
      .toList();
}

bool _matchesSubscriptionHeuristic(
  SubscriptionItem subscription,
  TransactionItem tx,
) {
  if (tx.type != subscription.type) return false;
  if (tx.subscriptionId != null && tx.subscriptionId!.isNotEmpty) {
    return tx.subscriptionId == subscription.id;
  }
  final haystack = normalizeTurkishText(
    '${tx.merchant ?? ''} ${tx.description ?? ''}',
  );
  final subName = normalizeTurkishText(subscription.name);
  if (subName.isNotEmpty && haystack.contains(subName)) return true;

  final tokens = _tokenizeName(subscription.name);
  if (tokens.isNotEmpty && tokens.any(haystack.contains)) {
    return true;
  }

  if (subscription.categoryId != null &&
      tx.categoryId == subscription.categoryId &&
      tx.source == TransactionSource.recurring) {
    final subAmount = amountToKurus(subscription.amount);
    final txAmount = amountToKurus(tx.amount);
    final tolerance = (subAmount * 0.35).round().clamp(500, 1000000);
    return (subAmount - txAmount).abs() <= tolerance;
  }

  return false;
}

List<TransactionItem> matchRecurringTransactions(
  SubscriptionItem subscription,
  List<TransactionItem> transactions,
) {
  final exactMatches = transactions
      .where(
        (tx) =>
            tx.type == subscription.type &&
            tx.subscriptionId == subscription.id,
      )
      .toList();
  final candidates = exactMatches.isNotEmpty
      ? exactMatches
      : transactions
          .where((tx) => _matchesSubscriptionHeuristic(subscription, tx))
          .toList();
  candidates.sort(
    (a, b) => a.occurredAt.compareTo(b.occurredAt),
  );
  return candidates;
}

List<RecurringPaymentAnalysis> analyzeRecurringPayments(
  List<SubscriptionItem> subscriptions,
  List<TransactionItem> transactions,
  Map<String, Category> categoryMap,
) {
  return subscriptions.map((subscription) {
    final currentAmountKurus = amountToKurus(subscription.amount);
    final history = matchRecurringTransactions(subscription, transactions)
        .map((tx) {
          final amountKurus = amountToKurus(tx.amount);
          final dt = toIstanbulDateTime(tx.occurredAt);
          return RecurringHistoryPoint(
            transactionId: tx.id,
            occurredAt: tx.occurredAt,
            dateLabel: formatDateTR(tx.occurredAt),
            monthLabel: formatMonthYearTR(dt, shortMonth: true),
            amountKurus: amountKurus,
            amountFormatted: formatKurus(amountKurus),
            merchant: tx.merchant,
          );
        })
        .toList();

    final latestTx =
        history.isNotEmpty ? history.last.amountKurus : null;
    int? previousDiffAmount;
    for (final item in history.reversed) {
      if (item.amountKurus != currentAmountKurus) {
        previousDiffAmount = item.amountKurus;
        break;
      }
    }
    final baseline = previousDiffAmount ??
        (history.length >= 2 ? history[history.length - 2].amountKurus : null);
    final comparedCurrent = latestTx ?? currentAmountKurus;
    final deltaKurus =
        baseline != null ? comparedCurrent - baseline : null;
    final deltaPercent = baseline != null && baseline > 0 && deltaKurus != null
        ? double.parse(((deltaKurus / baseline) * 100).toStringAsFixed(1))
        : null;

    return RecurringPaymentAnalysis(
      subscription: subscription,
      categoryName: subscription.categoryId != null
          ? (categoryMap[subscription.categoryId!]?.name ?? 'Genel')
          : 'Genel',
      currentAmountKurus: currentAmountKurus,
      monthlyEquivalentKurus: monthlyEquivalentKurus(subscription),
      cycleLabel: cycleText(subscription),
      history: history,
      previousAmountKurus: baseline,
      latestTransactionAmountKurus: latestTx,
      deltaKurus: deltaKurus,
      deltaPercent: deltaPercent,
    );
  }).toList();
}
