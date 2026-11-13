import 'package:cuzdan_kocu/core/models/finance_models.dart';

/// The category a tasarruf goal targets: the current choice when it is still listed,
/// otherwise the first category. The web's select lists every category and starts on the
/// first one.
Category? selectedGoalCategory(List<Category> categories, String? selectedId) {
  for (final category in categories) {
    if (category.id == selectedId) return category;
  }
  return categories.isEmpty ? null : categories.first;
}
