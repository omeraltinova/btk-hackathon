import 'json.dart';

class Category {
  const Category({
    required this.id,
    required this.name,
    this.userId,
    this.icon,
    this.parentId,
    this.budgetMonthly,
  });

  final String id;
  final String name;
  final String? userId;
  final String? icon;
  final String? parentId;
  final String? budgetMonthly;

  bool get isSystem => userId == null;
  bool get isEnvelopeManaged => budgetMonthly != null;
  bool get hasOpenBudget =>
      budgetMonthly != null && (double.tryParse(budgetMonthly!) ?? 0) > 0;

  factory Category.fromJson(Map<String, dynamic> json) => Category(
    id: asString(json['id']),
    name: asString(json['name']),
    userId: asStringOrNull(json['user_id']),
    icon: asStringOrNull(json['icon']),
    parentId: asStringOrNull(json['parent_id']),
    budgetMonthly: asStringOrNull(json['budget_monthly']),
  );
}
