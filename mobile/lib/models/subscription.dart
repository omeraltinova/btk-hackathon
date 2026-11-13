import 'json.dart';

class Subscription {
  const Subscription({
    required this.id,
    required this.userId,
    required this.name,
    required this.amount,
    required this.type,
    required this.billingCycle,
    required this.recurrenceInterval,
    required this.recurrenceUnit,
    required this.recurrenceLabel,
    required this.isActive,
    required this.detectedFromTransactions,
    required this.monthlyEquivalent,
    this.merchant,
    this.nextBillingDate,
    this.categoryId,
    this.usageScore,
  });

  final String id;
  final String userId;
  final String name;
  final String amount;
  final String type;
  final String billingCycle;
  final int recurrenceInterval;
  final String recurrenceUnit;
  final String recurrenceLabel;
  final bool isActive;
  final bool detectedFromTransactions;
  final String monthlyEquivalent;
  final String? merchant;
  final String? nextBillingDate;
  final String? categoryId;
  final String? usageScore;

  bool get isIncome => type == 'income';
  bool get isExpense => type == 'expense';

  factory Subscription.fromJson(Map<String, dynamic> json) => Subscription(
    id: asString(json['id']),
    userId: asString(json['user_id']),
    name: asString(json['name']),
    amount: asString(json['amount'], fallback: '0'),
    type: asString(json['type'], fallback: 'expense'),
    billingCycle: asString(json['billing_cycle'], fallback: 'monthly'),
    recurrenceInterval: asInt(json['recurrence_interval'], fallback: 1),
    recurrenceUnit: asString(json['recurrence_unit'], fallback: 'month'),
    recurrenceLabel: asString(json['recurrence_label'], fallback: 'Aylık'),
    isActive: asBool(json['is_active'], fallback: true),
    detectedFromTransactions: asBool(json['detected_from_transactions']),
    monthlyEquivalent: asString(json['monthly_equivalent'], fallback: '0'),
    merchant: asStringOrNull(json['merchant']),
    nextBillingDate: asStringOrNull(json['next_billing_date']),
    categoryId: asStringOrNull(json['category_id']),
    usageScore: asStringOrNull(json['usage_score']),
  );
}

class SubscriptionCreateInput {
  const SubscriptionCreateInput({
    required this.name,
    required this.amount,
    required this.billingCycle,
    this.merchant,
    this.type = 'expense',
    this.recurrenceInterval,
    this.recurrenceUnit,
    this.nextBillingDate,
    this.categoryId,
    this.isActive = true,
  });

  final String name;
  final String amount;
  final String billingCycle;
  final String? merchant;
  final String type;
  final int? recurrenceInterval;
  final String? recurrenceUnit;
  final String? nextBillingDate;
  final String? categoryId;
  final bool isActive;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'name': name,
    'amount': amount,
    'billing_cycle': billingCycle,
    'type': type,
    if (merchant != null && merchant!.isNotEmpty) 'merchant': merchant,
    if (recurrenceInterval != null) 'recurrence_interval': recurrenceInterval,
    if (recurrenceUnit != null) 'recurrence_unit': recurrenceUnit,
    if (nextBillingDate != null) 'next_billing_date': nextBillingDate,
    if (categoryId != null) 'category_id': categoryId,
    'is_active': isActive,
  };
}
