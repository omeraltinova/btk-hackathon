import 'dart:typed_data';

import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';

/// Transaction types as the API sends them.
const String incomeType = 'income';
const String expenseType = 'expense';

/// Receipt photos: the backend accepts JPEG, PNG and WEBP up to 5 MB.
const int receiptMaxBytes = 5 * 1024 * 1024;

/// Default category names the web groups as income or expense (`category-groups.ts`).
const Set<String> _incomeCategoryNames = <String>{
  'maaş',
  'harçlık',
  'staj',
  'hediye',
  'freelance',
  'faiz geliri',
  'diğer gelir',
};

const Set<String> _expenseCategoryNames = <String>{
  'market',
  'fatura',
  'ulaşım',
  'kira',
  'eğitim',
  'sağlık',
  'eğlence',
  'giyim',
  'yemek',
  'akaryakıt',
  'telekom',
  'ev',
  'bakım',
  'birikim',
  'diğer',
};

/// Turkish-aware lowercase: dotted and dotless I behave as in `tr-TR`.
String trLower(String value) => value.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();

const String _trAlphabet = 'abcçdefgğhıijklmnoöprsştuüvyz';

int _trRank(int codeUnit) {
  final index = _trAlphabet.indexOf(String.fromCharCode(codeUnit));
  if (index >= 0) return 300 + index;
  if (codeUnit >= 97 && codeUnit <= 122) return 500 + codeUnit;
  return codeUnit;
}

/// Approximates `localeCompare(..., 'tr')` for category and merchant names.
int trCompare(String left, String right) {
  final first = trLower(left);
  final second = trLower(right);
  final length = first.length < second.length ? first.length : second.length;
  for (var index = 0; index < length; index++) {
    final order = _trRank(first.codeUnitAt(index)).compareTo(_trRank(second.codeUnitAt(index)));
    if (order != 0) return order;
  }
  return first.length.compareTo(second.length);
}

/// `1250.50` -> `1250,50`, the form the amount field shows (web `amountInput`).
String amountInputText(String apiAmount) => apiAmount.replaceFirst('.', ',');

bool _isEnvelopeManaged(Category category) => category.budgetMonthly != null;

/// An envelope budget above zero keeps a user category open for expenses.
bool _envelopeBudgetIsOpen(Category category) {
  final raw = category.budgetMonthly;
  if (raw == null) return false;
  return (Money.parseInput(raw) ?? Money.fromApi(raw)) > 0;
}

/// Mirrors `categoryMatchesType` in `frontend/lib/category-groups.ts`.
bool categoryMatchesType(Category category, String type) {
  final name = trLower(category.name.trim());
  if (category.userId != null) {
    if (_isEnvelopeManaged(category) && !_envelopeBudgetIsOpen(category)) return false;
    if (type == incomeType) {
      return !_isEnvelopeManaged(category) && !_expenseCategoryNames.contains(name);
    }
    return !_incomeCategoryNames.contains(name) || _expenseCategoryNames.contains(name);
  }
  return type == incomeType
      ? _incomeCategoryNames.contains(name)
      : _expenseCategoryNames.contains(name);
}

List<Category> categoriesForType(Iterable<Category> categories, String type) =>
    categories.where((category) => categoryMatchesType(category, type)).toList(growable: false);

bool hasCategoryForType(Iterable<Category> categories, String? categoryId, String type) =>
    categoryId != null &&
    categoriesForType(categories, type).any((category) => category.id == categoryId);

/// System categories first, then the user's own, each group sorted by name.
List<Category> sortCategories(Iterable<Category> categories) {
  final sorted = categories.toList();
  sorted.sort((first, second) {
    final ownership = (first.userId != null ? 1 : 0) - (second.userId != null ? 1 : 0);
    if (ownership != 0) return ownership;
    return trCompare(first.name, second.name);
  });
  return sorted;
}

Category? findCategoryByInput(Iterable<Category> categories, String value) {
  final normalized = trLower(value.trim());
  if (normalized.isEmpty) return null;
  for (final category in categories) {
    if (trLower(category.name.trim()) == normalized) return category;
  }
  return null;
}

Map<String, String> categoryNamesById(Iterable<Category> categories) => <String, String>{
  for (final category in categories) category.id: category.name,
};

/// Trimmed, de-duplicated (case-insensitive) and sorted suggestion labels.
List<String> uniqueSuggestions(Iterable<String?> values) {
  final seen = <String>{};
  final result = <String>[];
  for (final value in values) {
    final label = value?.trim() ?? '';
    if (label.isEmpty) continue;
    if (seen.add(trLower(label))) result.add(label);
  }
  result.sort(trCompare);
  return result;
}

List<String> merchantSuggestions(
  Iterable<Transaction> transactions,
  Iterable<Subscription> subscriptions,
) => uniqueSuggestions(<String?>[
  for (final transaction in transactions) transaction.merchant,
  for (final subscription in subscriptions) subscription.merchant,
]);

/// Turkish amount input (`1.250,50`) as kuruş. Null unless it is a positive amount.
int? parseAmountKurus(String raw) {
  final kurus = Money.parseInput(raw);
  if (kurus == null || kurus <= 0) return null;
  return kurus;
}

String unavailableCategoryMessage(String type) => type == incomeType
    ? 'Bu kategori gider/zarf için ayrılmış; gelir için ayrı bir kategori seç.'
    : 'Bu kategori gelir için ayrılmış; gider için ayrı bir kategori seç.';

/// Validation or conflict message that belongs inside a form.
class TransactionFormError implements Exception {
  const TransactionFormError(this.message);

  final String message;
}

/// Turkish text for any failure: API details and form errors are already Turkish.
String transactionErrorText(Object error, String fallback) {
  if (error is TransactionFormError) return error.message;
  if (error is ApiException) return error.message;
  return fallback;
}

String _textToken(String? value) => trLower((value ?? '').trim());

/// Past payments only: a future-dated row is never a recurring payment yet.
bool isPastTransaction(Transaction transaction, DateTime now) =>
    !transaction.occurredAt.isAfter(now);

/// Mirrors `isSubscriptionPaymentCandidate` in `frontend/lib/recurring-analysis.ts`.
bool isSubscriptionPaymentCandidate(
  Transaction transaction,
  Subscription subscription,
  DateTime now,
) {
  if (transaction.subscriptionId == subscription.id) return true;
  if (transaction.subscriptionId != null) return false;
  if (transaction.userId != subscription.userId || transaction.type != subscription.type) {
    return false;
  }
  if (!isPastTransaction(transaction, now)) return false;

  final subscriptionMerchant = _textToken(subscription.merchant);
  final subscriptionName = _textToken(subscription.name);
  final transactionMerchant = _textToken(transaction.merchant);
  final transactionDescription = _textToken(transaction.description);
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
  return transaction.source == 'recurring' || merchantMatches || nameMatches || amountMatches;
}

typedef PaymentCandidates = ({List<Transaction> payments, bool isFallback});

/// Past payments offered for editing one recurring rule: matches first, else the
/// profile's latest records of the same type (up to eight), newest first.
PaymentCandidates candidatePaymentsFor(
  Subscription subscription,
  List<Transaction> transactions,
  DateTime now,
) {
  final sameUser =
      transactions
          .where(
            (transaction) =>
                transaction.userId == subscription.userId &&
                transaction.type == subscription.type &&
                isPastTransaction(transaction, now),
          )
          .toList()
        ..sort((left, right) => right.occurredAt.compareTo(left.occurredAt));
  final matched = sameUser
      .where((transaction) => isSubscriptionPaymentCandidate(transaction, subscription, now))
      .toList(growable: false);
  final source = matched.isEmpty ? sameUser : matched;
  return (payments: source.take(8).toList(growable: false), isFallback: matched.isEmpty);
}

/// Sum of monthly equivalents for active rules of one type, in kuruş.
int recurringTotalKurus(Iterable<Subscription> subscriptions, String type) => subscriptions
    .where((subscription) => subscription.isActive && subscription.type == type)
    .fold<int>(0, (total, subscription) => total + Money.fromApi(subscription.monthlyEquivalent));

/// Receipt images are sniffed by their magic bytes, so the upload always carries
/// the real content type. Returns null for anything the backend would reject.
String? receiptContentType(Uint8List bytes) {
  if (bytes.length >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
    return 'image/jpeg';
  }
  if (bytes.length >= 4 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47) {
    return 'image/png';
  }
  if (bytes.length >= 12 && _hasAscii(bytes, 0, 'RIFF') && _hasAscii(bytes, 8, 'WEBP')) {
    return 'image/webp';
  }
  return null;
}

bool _hasAscii(Uint8List bytes, int offset, String text) {
  for (var index = 0; index < text.length; index++) {
    if (bytes[offset + index] != text.codeUnitAt(index)) return false;
  }
  return true;
}
