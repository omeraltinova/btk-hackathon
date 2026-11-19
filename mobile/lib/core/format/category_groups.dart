import '../models/models.dart';
import 'money.dart';

/// Parity with `frontend/lib/category-groups.ts`.
/// Envelopes are categories with a non-null `budget_monthly`.
/// Deleted envelopes set `budget_monthly == 0` as a tombstone so history stays readable
/// while pickers hide closed envelopes.

bool isClosedEnvelope(Category category) {
  if (category.budgetMonthly == null) return false;
  return amountToKurus(category.budgetMonthly) == 0;
}

bool isEnvelopeCategory(Category category) {
  return category.budgetMonthly != null;
}

List<Category> visibleCategories(List<Category> categories) {
  return categories.where((c) => !isClosedEnvelope(c)).toList();
}

List<Category> categoriesForType(List<Category> categories, String type) {
  final visible = visibleCategories(categories);
  if (type == 'expense') {
    return visible;
  }
  // Income transactions/recurring pickers hide envelope categories (`budget_monthly != null`).
  return visible.where((c) => !isEnvelopeCategory(c)).toList();
}

bool hasCategoryForType(List<Category> categories, String? categoryId, String type) {
  if (categoryId == null || categoryId.isEmpty) return false;
  return categoriesForType(categories, type).any((c) => c.id == categoryId);
}

String defaultCategoryForType(
  List<Category> categories,
  String type, {
  String currentId = '',
}) {
  final options = categoriesForType(categories, type);
  if (options.isEmpty) return '';
  if (currentId.isNotEmpty && options.any((c) => c.id == currentId)) {
    return currentId;
  }
  if (type == 'income') {
    final maas = options.where(
      (c) => c.name.toLowerCase().contains('maaş') || c.name.toLowerCase().contains('harçlık'),
    );
    if (maas.isNotEmpty) return maas.first.id;
  } else {
    final market = options.where((c) => c.name.toLowerCase().contains('market'));
    if (market.isNotEmpty) return market.first.id;
  }
  return options.first.id;
}

List<Category> sortCategories(List<Category> categories) {
  final copy = [...categories];
  copy.sort((first, second) {
    final ownership = (first.userId != null ? 1 : 0) - (second.userId != null ? 1 : 0);
    if (ownership != 0) return ownership;
    return first.name.toLowerCase().compareTo(second.name.toLowerCase());
  });
  return copy;
}
