import 'package:cuzdan_kocu/core/models/finance_models.dart';

import 'income_expense_type.dart';
import 'package:cuzdan_kocu/core/format/text_case.dart';

// Port of frontend/lib/category-groups.ts. Keep the name sets in sync with the web.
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

bool _isEnvelopeManaged(Category category) => category.budgetMonthly != null;

bool _envelopeBudgetIsOpen(Category category) {
  final raw = category.budgetMonthly;
  if (raw == null) return false;
  final normalized = raw.contains(',') ? raw.replaceAll('.', '').replaceFirst(',', '.') : raw;
  final parsed = double.tryParse(normalized.trim());
  return parsed != null && parsed.isFinite && parsed > 0;
}

bool categoryMatchesType(Category category, IncomeExpenseType type) {
  final name = lowerTr(category.name.trim());
  if (category.userId != null) {
    if (_isEnvelopeManaged(category) && !_envelopeBudgetIsOpen(category)) return false;
    if (type == IncomeExpenseType.income) {
      return !_isEnvelopeManaged(category) && !_expenseCategoryNames.contains(name);
    }
    return !_incomeCategoryNames.contains(name) || _expenseCategoryNames.contains(name);
  }
  return type == IncomeExpenseType.income
      ? _incomeCategoryNames.contains(name)
      : _expenseCategoryNames.contains(name);
}

List<Category> categoriesForType(List<Category> categories, IncomeExpenseType type) =>
    categories.where((category) => categoryMatchesType(category, type)).toList(growable: false);
