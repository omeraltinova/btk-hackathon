import 'models.dart';

/// Client-side income/expense category allowlists.
/// Port of `frontend/lib/category-groups.ts`.
const Set<String> _incomeNames = {
  'maaş',
  'harçlık',
  'staj',
  'hediye',
  'freelance',
  'faiz geliri',
  'diğer gelir',
};

const Set<String> _expenseNames = {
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

String _normalized(Category category) => category.name.trim().toLowerCase();

bool _envelopeOpen(Category category) {
  final budget = category.budgetMonthly;
  if (budget == null) return false;
  final normalized = budget.contains(',')
      ? budget.replaceAll('.', '').replaceAll(',', '.')
      : budget;
  final parsed = double.tryParse(normalized);
  return parsed != null && parsed > 0;
}

bool categoryMatchesType(Category category, String type) {
  final name = _normalized(category);
  if (category.userId != null) {
    final managed = category.budgetMonthly != null;
    if (managed && !_envelopeOpen(category)) return false;
    if (type == 'income') {
      return !managed && !_expenseNames.contains(name);
    }
    return !_incomeNames.contains(name) || _expenseNames.contains(name);
  }
  return type == 'income'
      ? _incomeNames.contains(name)
      : _expenseNames.contains(name);
}

List<Category> categoriesForType(List<Category> categories, String type) =>
    categories.where((c) => categoryMatchesType(c, type)).toList();
