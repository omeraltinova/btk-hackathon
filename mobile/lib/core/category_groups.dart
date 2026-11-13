import '../models/models.dart';

const List<String> defaultExpenseCategoryNames = <String>[
  'Market',
  'Fatura',
  'Kira',
  'Eğitim',
  'Ulaşım',
  'Yemek',
  'Sağlık',
  'Eğlence',
  'Oyun',
  'Okul',
  'Dijital Abonelik',
  'Giyim',
  'Ev',
  'Diğer Gider',
];

const List<String> defaultIncomeCategoryNames = <String>[
  'Maaş',
  'Kira Geliri',
  'Faiz Geliri',
  'Ek Gelir',
  'Harçlık',
  'Staj',
  'Burs',
  'İade',
  'Hediye',
  'Diğer Gelir',
];

const List<String> kidExpenseCategoryNames = <String>[
  'Oyun',
  'Eğlence',
  'Okul',
  'Yemek',
  'Market',
  'Ulaşım',
  'Diğer Gider',
];

const List<String> kidIncomeCategoryNames = <String>[
  'Harçlık',
  'Hediye',
  'İade',
  'Diğer Gelir',
];

String normalizeTurkishText(String value) {
  return value
      .trim()
      .replaceAll('İ', 'i')
      .replaceAll('I', 'ı')
      .toLowerCase();
}

final Set<String> _incomeSet =
    defaultIncomeCategoryNames.map(normalizeTurkishText).toSet();
final Set<String> _expenseSet =
    defaultExpenseCategoryNames.map(normalizeTurkishText).toSet();

class CategorySplitResult {
  const CategorySplitResult({
    required this.income,
    required this.expense,
  });

  final List<Category> income;
  final List<Category> expense;
}

CategorySplitResult splitCategoriesByType(
  List<Category> categories,
  List<TransactionItem> transactions, {
  List<SubscriptionItem> subscriptions = const <SubscriptionItem>[],
}) {
  final seenIncomeIds = <String>{};
  final seenExpenseIds = <String>{};

  for (final tx in transactions) {
    final catId = tx.categoryId;
    if (catId == null) continue;
    if (tx.type == TransactionType.income) {
      seenIncomeIds.add(catId);
    } else {
      seenExpenseIds.add(catId);
    }
  }

  for (final sub in subscriptions) {
    final catId = sub.categoryId;
    if (catId == null) continue;
    if (sub.type == TransactionType.income) {
      seenIncomeIds.add(catId);
    } else {
      seenExpenseIds.add(catId);
    }
  }

  final income = <Category>[];
  final expense = <Category>[];

  for (final category in categories) {
    final normalized = normalizeTurkishText(category.name);
    final isDefaultIncome = _incomeSet.contains(normalized);
    final isDefaultExpense = _expenseSet.contains(normalized);
    final usedAsIncome = seenIncomeIds.contains(category.id);
    final usedAsExpense = seenExpenseIds.contains(category.id);

    if (isDefaultIncome || usedAsIncome) {
      income.add(category);
    }
    if (isDefaultExpense || usedAsExpense || (!isDefaultIncome && !usedAsIncome)) {
      expense.add(category);
    }
  }

  return CategorySplitResult(income: income, expense: expense);
}

List<String> defaultCategoryNamesForType(
  TransactionType type, {
  bool isKid = false,
}) {
  if (isKid) {
    return type == TransactionType.income
        ? kidIncomeCategoryNames
        : kidExpenseCategoryNames;
  }
  return type == TransactionType.income
      ? defaultIncomeCategoryNames
      : defaultExpenseCategoryNames;
}

Category? findCategoryByName(List<Category> categories, String name) {
  final target = normalizeTurkishText(name);
  if (target.isEmpty) return null;
  for (final category in categories) {
    if (normalizeTurkishText(category.name) == target) {
      return category;
    }
  }
  return null;
}

List<Category> orderedCategoriesForSelect(
  List<Category> categories,
  TransactionType type, {
  List<TransactionItem> transactions = const <TransactionItem>[],
  List<SubscriptionItem> subscriptions = const <SubscriptionItem>[],
  bool isKid = false,
}) {
  final split = splitCategoriesByType(
    categories,
    transactions,
    subscriptions: subscriptions,
  );
  final pool =
      type == TransactionType.income ? split.income : split.expense;
  final preferredNames = defaultCategoryNamesForType(type, isKid: isKid);
  final ordered = <Category>[];
  final seenIds = <String>{};

  for (final name in preferredNames) {
    final matched = findCategoryByName(pool, name) ??
        findCategoryByName(categories, name);
    if (matched != null && !seenIds.contains(matched.id)) {
      ordered.add(matched);
      seenIds.add(matched.id);
    }
  }

  if (isKid) {
    return ordered;
  }

  for (final category in pool) {
    if (!seenIds.contains(category.id)) {
      ordered.add(category);
      seenIds.add(category.id);
    }
  }

  return ordered;
}
