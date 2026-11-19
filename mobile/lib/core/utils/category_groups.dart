import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/models/finance_models.dart';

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

bool isEnvelopeManagedCategory(CategoryModel category) =>
    category.budgetMonthly != null;

bool envelopeBudgetIsOpen(CategoryModel category) {
  final raw = category.budgetMonthly;
  if (raw == null) return false;
  final normalized = raw.contains(',')
      ? raw.replaceAll('.', '').replaceAll(',', '.')
      : raw;
  final parsed = double.tryParse(normalized);
  return parsed != null && parsed.isFinite && parsed > 0;
}

/// Exact parity with web `frontend/lib/category-groups.ts`.
bool categoryMatchesType(CategoryModel category, String type) {
  final name = turkishLower(category.name.trim());
  if (category.userId != null) {
    if (isEnvelopeManagedCategory(category) &&
        !envelopeBudgetIsOpen(category)) {
      return false;
    }
    if (type == 'income') {
      return !isEnvelopeManagedCategory(category) &&
          !_expenseCategoryNames.contains(name);
    }
    return !_incomeCategoryNames.contains(name) ||
        _expenseCategoryNames.contains(name);
  }
  return type == 'income'
      ? _incomeCategoryNames.contains(name)
      : _expenseCategoryNames.contains(name);
}

List<CategoryModel> categoriesForType(
  List<CategoryModel> categories,
  String type,
) {
  return categories.where((c) => categoryMatchesType(c, type)).toList();
}

bool hasCategoryForType(
  List<CategoryModel> categories,
  String categoryId,
  String type,
) {
  return categoriesForType(categories, type).any((c) => c.id == categoryId);
}

/// Built-in categories (`userId == null`) first, then custom, sorted alphabetically.
List<CategoryModel> sortCategories(List<CategoryModel> categories) {
  final copy = List<CategoryModel>.from(categories);
  copy.sort((a, b) {
    final aCustom = a.userId != null ? 1 : 0;
    final bCustom = b.userId != null ? 1 : 0;
    if (aCustom != bCustom) return aCustom.compareTo(bCustom);
    return turkishLower(a.name).compareTo(turkishLower(b.name));
  });
  return copy;
}
