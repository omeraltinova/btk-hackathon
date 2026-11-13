import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';

import 'stable_sort.dart';
import 'package:cuzdan_kocu/core/format/text_case.dart';

// Port of frontend/lib/recurring-analysis.ts. A row linked by subscription_id is an
// exact match; the heuristics below only ever apply to unlinked rows.

String _token(String? value) => lowerTr((value ?? '').trim());

bool isSubscriptionPaymentCandidate(
  Transaction transaction,
  Subscription subscription,
  DateTime now,
) {
  final linkedId = transaction.subscriptionId;
  if (linkedId != null) return linkedId == subscription.id;
  if (transaction.userId != subscription.userId || transaction.type != subscription.type) {
    return false;
  }
  if (transaction.occurredAt.isAfter(now)) return false;

  final subscriptionMerchant = _token(subscription.merchant);
  final subscriptionName = _token(subscription.name);
  final transactionMerchant = _token(transaction.merchant);
  final transactionDescription = _token(transaction.description);
  final merchantMatches =
      subscriptionMerchant.isNotEmpty &&
      transactionMerchant.isNotEmpty &&
      (transactionMerchant.contains(subscriptionMerchant) ||
          subscriptionMerchant.contains(transactionMerchant));
  final nameMatches =
      subscriptionName.isNotEmpty &&
      (transactionMerchant.contains(subscriptionName) ||
          transactionDescription.contains(subscriptionName));
  final amountMatches = Money.fromApi(transaction.amount) == Money.fromApi(subscription.amount);

  return transaction.isRecurring || merchantMatches || nameMatches || amountMatches;
}

/// Matched payments for [subscription], newest first.
List<Transaction> subscriptionPaymentHistory(
  List<Transaction> transactions,
  Subscription subscription,
  DateTime now,
) {
  final matches = transactions
      .where((transaction) => isSubscriptionPaymentCandidate(transaction, subscription, now))
      .toList(growable: false);
  return stableSorted(matches, (left, right) => right.occurredAt.compareTo(left.occurredAt));
}

int subscriptionPaidTotalKurus(List<Transaction> history) =>
    history.fold<int>(0, (total, transaction) => total + Money.fromApi(transaction.amount));

/// Newest minus the previous matched payment; null with fewer than two payments.
int? subscriptionLatestIncreaseKurus(List<Transaction> history) {
  if (history.length < 2) return null;
  return Money.fromApi(history[0].amount) - Money.fromApi(history[1].amount);
}
