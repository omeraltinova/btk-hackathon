import '../models/models.dart';
import 'datetime_tr.dart';
import 'money.dart';

/// Parity with `frontend/lib/recurring-analysis.ts` and recurring math in `dashboard-client.tsx`.

int subscriptionMonthlyEstimateKurus(Subscription sub) {
  final base = amountToKurus(sub.amount);
  final interval = sub.recurrenceInterval > 0 ? sub.recurrenceInterval : 1;
  switch (sub.recurrenceUnit) {
    case 'day':
      return ((base * 30) / interval).round();
    case 'week':
      return ((base * 4.33) / interval).round();
    case 'year':
      return (base / (12 * interval)).round();
    case 'month':
    default:
      return (base / interval).round();
  }
}

bool isSubscriptionPaymentCandidate(Subscription sub, AppTransaction tx) {
  if (tx.subscriptionId != null) {
    return tx.subscriptionId == sub.id;
  }
  if (tx.userId != sub.userId) return false;
  if (tx.type != sub.type) return false;

  final txTime = tryParseDateTime(tx.occurredAt);
  if (txTime == null || txTime.isAfter(DateTime.now().toUtc())) {
    return false;
  }

  final txMerchant = (tx.merchant ?? '').trim().toLowerCase();
  final txDesc = (tx.description ?? '').trim().toLowerCase();
  final subMerchant = (sub.merchant ?? '').trim().toLowerCase();
  final subName = sub.name.trim().toLowerCase();

  if (subMerchant.isNotEmpty &&
      (txMerchant == subMerchant ||
          txMerchant.contains(subMerchant) ||
          subMerchant.contains(txMerchant))) {
    return true;
  }
  if (subName.isNotEmpty &&
      (txMerchant.contains(subName) || txDesc.contains(subName))) {
    return true;
  }
  return sub.categoryId != null &&
      tx.categoryId == sub.categoryId &&
      amountToKurus(tx.amount) == amountToKurus(sub.amount);
}

List<AppTransaction> subscriptionPaymentHistory(
  Subscription sub,
  List<AppTransaction> transactions,
) {
  final matches = transactions
      .where((tx) => isSubscriptionPaymentCandidate(sub, tx))
      .toList();
  matches.sort((a, b) {
    final ta = tryParseDateTime(a.occurredAt) ?? DateTime.fromMillisecondsSinceEpoch(0);
    final tb = tryParseDateTime(b.occurredAt) ?? DateTime.fromMillisecondsSinceEpoch(0);
    return tb.compareTo(ta);
  });
  return matches;
}

int subscriptionPaidTotalKurus(
  Subscription sub,
  List<AppTransaction> transactions,
) {
  return subscriptionPaymentHistory(sub, transactions)
      .fold(0, (sum, tx) => sum + amountToKurus(tx.amount));
}

({int deltaKurus, double? percent})? subscriptionLatestIncrease(
  Subscription sub,
  List<AppTransaction> transactions,
) {
  final history = subscriptionPaymentHistory(sub, transactions);
  if (history.length < 2) return null;
  final latest = amountToKurus(history[0].amount);
  final previous = amountToKurus(history[1].amount);
  final delta = latest - previous;
  final percent = previous == 0 ? null : (delta / previous) * 100;
  return (deltaKurus: delta, percent: percent);
}

int monthDiff(DateTime start, DateTime end) {
  final years = end.year - start.year;
  final months = end.month - start.month;
  return (years * 12 + months) <= 0 ? 1 : years * 12 + months;
}
