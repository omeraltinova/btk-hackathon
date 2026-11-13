import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';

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

/// The categories a tasarruf goal can target. Same rules as the web's
/// `categoryMatchesType(category, 'expense')` in `frontend/lib/category-groups.ts`.
List<Category> expenseCategoriesFor(List<Category> categories) =>
    categories.where(_isExpenseCategory).toList(growable: false);

/// The expense category to show as selected: the current choice when it is still listed,
/// otherwise the first expense category.
Category? selectedExpenseCategory(List<Category> expenses, String? selectedId) {
  for (final category in expenses) {
    if (category.id == selectedId) return category;
  }
  return expenses.isEmpty ? null : expenses.first;
}

bool _isExpenseCategory(Category category) {
  final name = lowerTr(category.name.trim());
  if (category.userId == null) return _expenseCategoryNames.contains(name);
  final budget = category.budgetMonthly;
  if (budget != null && !_hasOpenBudget(budget)) return false;
  return !_incomeCategoryNames.contains(name) || _expenseCategoryNames.contains(name);
}

/// A zarf (envelope) category with a zero budget is hidden, as on the web.
bool _hasOpenBudget(String budget) {
  final kurus = Money.parseInput(budget);
  return kurus != null && kurus > 0;
}
