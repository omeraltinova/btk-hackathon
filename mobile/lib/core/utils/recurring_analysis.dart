import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/models/finance_models.dart';

String _textToken(String? value) => turkishLower((value ?? '').trim());

bool isPastTransaction(TransactionModel transaction) {
  final occurred = tryParseIsoDateTime(transaction.occurredAt);
  if (occurred == null) return false;
  return occurred.millisecondsSinceEpoch <=
      DateTime.now().toUtc().millisecondsSinceEpoch;
}

/// Authoritative `subscription_id` FK check first; falls back to legacy
/// heuristic matching only when `subscription_id == null`.
bool isSubscriptionPaymentCandidate(
  TransactionModel transaction,
  SubscriptionModel subscription,
) {
  if (transaction.subscriptionId == subscription.id) return true;
  if (transaction.subscriptionId != null) return false;

  if (transaction.userId != subscription.userId ||
      transaction.type != subscription.type) {
    return false;
  }
  if (!isPastTransaction(transaction)) return false;

  final subMerchant = _textToken(subscription.merchant);
  final subName = _textToken(subscription.name);
  final txMerchant = _textToken(transaction.merchant);
  final txDesc = _textToken(transaction.description);

  final merchantMatches =
      subMerchant.isNotEmpty &&
      txMerchant.isNotEmpty &&
      (txMerchant.contains(subMerchant) || subMerchant.contains(txMerchant));
  final nameMatches =
      subName.isNotEmpty &&
      (txMerchant.contains(subName) || txDesc.contains(subName));
  final amountMatches =
      amountToKurus(transaction.amount) == amountToKurus(subscription.amount);

  return transaction.source == 'recurring' ||
      merchantMatches ||
      nameMatches ||
      amountMatches;
}

List<TransactionModel> subscriptionPaymentHistory(
  List<TransactionModel> transactions,
  SubscriptionModel subscription,
) {
  final matches = transactions
      .where((tx) => isSubscriptionPaymentCandidate(tx, subscription))
      .toList();
  matches.sort((a, b) {
    final aTime =
        tryParseIsoDateTime(a.occurredAt)?.millisecondsSinceEpoch ?? 0;
    final bTime =
        tryParseIsoDateTime(b.occurredAt)?.millisecondsSinceEpoch ?? 0;
    return bTime.compareTo(aTime);
  });
  return matches;
}

int subscriptionPaidTotal(
  List<TransactionModel> transactions,
  SubscriptionModel subscription,
) {
  return subscriptionPaymentHistory(
    transactions,
    subscription,
  ).fold<int>(0, (sum, tx) => sum + amountToKurus(tx.amount));
}

int? subscriptionLatestIncrease(
  List<TransactionModel> transactions,
  SubscriptionModel subscription,
) {
  final history = subscriptionPaymentHistory(transactions, subscription);
  if (history.length < 2) return null;
  return amountToKurus(history[0].amount) - amountToKurus(history[1].amount);
}
