/// Categories, Transactions, Subscriptions, and Monthly Summary models.
/// All monetary fields stay strings (`Decimal` on backend) and are formatted
/// via integer kuruş math (İK-2).
class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.name,
    this.userId,
    this.icon,
    this.parentId,
    this.budgetMonthly,
  });

  final String id;
  final String? userId;
  final String name;
  final String? icon;
  final String? parentId;
  final String? budgetMonthly;

  bool get isCustom => userId != null;

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: json['id'] as String,
      userId: json['user_id'] as String?,
      name: json['name'] as String,
      icon: json['icon'] as String?,
      parentId: json['parent_id'] as String?,
      budgetMonthly: json['budget_monthly']?.toString(),
    );
  }
}

class TransactionModel {
  const TransactionModel({
    required this.id,
    required this.userId,
    required this.amount,
    required this.type,
    required this.occurredAt,
    required this.source,
    this.categoryId,
    this.subscriptionId,
    this.description,
    this.merchant,
    this.receiptImageUrl,
  });

  final String id;
  final String userId;
  final String amount;
  final String type; // 'income' | 'expense'
  final String? categoryId;
  final String? subscriptionId;
  final String? description;
  final String? merchant;
  final String occurredAt;
  final String source; // 'manual' | 'receipt_ocr' | 'recurring'
  final String? receiptImageUrl;

  factory TransactionModel.fromJson(Map<String, dynamic> json) {
    return TransactionModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      amount: json['amount'].toString(),
      type: json['type'] as String,
      categoryId: json['category_id'] as String?,
      subscriptionId: json['subscription_id'] as String?,
      description: json['description'] as String?,
      merchant: json['merchant'] as String?,
      occurredAt: json['occurred_at'] as String,
      source: (json['source'] as String?) ?? 'manual',
      receiptImageUrl: json['receipt_image_url'] as String?,
    );
  }
}

class TransactionCategoryTotal {
  const TransactionCategoryTotal({
    required this.categoryName,
    required this.amount,
    required this.percentage,
    this.categoryId,
  });

  final String? categoryId;
  final String categoryName;
  final String amount;
  final String percentage;

  factory TransactionCategoryTotal.fromJson(Map<String, dynamic> json) {
    return TransactionCategoryTotal(
      categoryId: json['category_id'] as String?,
      categoryName: json['category_name'] as String,
      amount: json['amount'].toString(),
      percentage: json['percentage'].toString(),
    );
  }
}

class TransactionRiskyCategory {
  const TransactionRiskyCategory({
    required this.slug,
    required this.label,
    required this.categoryName,
    required this.budget,
    required this.spent,
    required this.remaining,
    required this.usedPercent,
  });

  final String slug;
  final String label;
  final String categoryName;
  final String budget;
  final String spent;
  final String remaining;
  final String usedPercent;

  factory TransactionRiskyCategory.fromJson(Map<String, dynamic> json) {
    return TransactionRiskyCategory(
      slug: json['slug'] as String,
      label: json['label'] as String,
      categoryName: json['category_name'] as String,
      budget: json['budget'].toString(),
      spent: json['spent'].toString(),
      remaining: json['remaining'].toString(),
      usedPercent: json['used_percent'].toString(),
    );
  }
}

class TransactionBudgetEnvelope {
  const TransactionBudgetEnvelope({
    required this.slug,
    required this.label,
    required this.categoryName,
    required this.budget,
    required this.spent,
    required this.remaining,
    required this.daysLeftInMonth,
    required this.safeDailyAmount,
    required this.status,
    required this.isSavingsGoal,
    required this.isCustom,
    this.usedPercent,
  });

  final String slug;
  final String label;
  final String categoryName;
  final String budget;
  final String spent;
  final String remaining;
  final int daysLeftInMonth;
  final String safeDailyAmount;
  final String? usedPercent;
  final String status; // 'safe' | 'watch' | 'over'
  final bool isSavingsGoal;
  final bool isCustom;

  factory TransactionBudgetEnvelope.fromJson(Map<String, dynamic> json) {
    return TransactionBudgetEnvelope(
      slug: json['slug'] as String,
      label: json['label'] as String,
      categoryName: json['category_name'] as String,
      budget: json['budget'].toString(),
      spent: json['spent'].toString(),
      remaining: json['remaining'].toString(),
      daysLeftInMonth: (json['days_left_in_month'] as num?)?.toInt() ?? 0,
      safeDailyAmount: json['safe_daily_amount'].toString(),
      usedPercent: json['used_percent']?.toString(),
      status: (json['status'] as String?) ?? 'safe',
      isSavingsGoal: (json['is_savings_goal'] as bool?) ?? false,
      isCustom: (json['is_custom'] as bool?) ?? false,
    );
  }
}

class TransactionSummary {
  const TransactionSummary({
    required this.periodStart,
    required this.periodEnd,
    required this.income,
    required this.expense,
    required this.balance,
    required this.previousIncome,
    required this.previousExpense,
    required this.categoryTotals,
    required this.budgetedMonth,
    required this.spentMonth,
    required this.remainingBudget,
    required this.envelopes,
    this.incomeChangePercent,
    this.expenseChangePercent,
    this.riskyCategory,
  });

  final String periodStart;
  final String periodEnd;
  final String income;
  final String expense;
  final String balance;
  final String previousIncome;
  final String previousExpense;
  final String? incomeChangePercent;
  final String? expenseChangePercent;
  final List<TransactionCategoryTotal> categoryTotals;
  final String budgetedMonth;
  final String spentMonth;
  final String remainingBudget;
  final TransactionRiskyCategory? riskyCategory;
  final List<TransactionBudgetEnvelope> envelopes;

  factory TransactionSummary.fromJson(Map<String, dynamic> json) {
    return TransactionSummary(
      periodStart: json['period_start'] as String,
      periodEnd: json['period_end'] as String,
      income: json['income'].toString(),
      expense: json['expense'].toString(),
      balance: json['balance'].toString(),
      previousIncome: json['previous_income'].toString(),
      previousExpense: json['previous_expense'].toString(),
      incomeChangePercent: json['income_change_percent']?.toString(),
      expenseChangePercent: json['expense_change_percent']?.toString(),
      categoryTotals: (json['category_totals'] as List<dynamic>? ?? const [])
          .map(
            (e) => TransactionCategoryTotal.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
      budgetedMonth: json['budgeted_month'].toString(),
      spentMonth: json['spent_month'].toString(),
      remainingBudget: json['remaining_budget'].toString(),
      riskyCategory: json['risky_category'] != null
          ? TransactionRiskyCategory.fromJson(
              json['risky_category'] as Map<String, dynamic>,
            )
          : null,
      envelopes: (json['envelopes'] as List<dynamic>? ?? const [])
          .map(
            (e) =>
                TransactionBudgetEnvelope.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}

class SubscriptionModel {
  const SubscriptionModel({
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
  final String? merchant;
  final String amount;
  final String type; // 'income' | 'expense'
  final String billingCycle; // 'weekly' | 'monthly' | 'yearly' | 'custom'
  final int recurrenceInterval;
  final String recurrenceUnit; // 'day' | 'week' | 'month' | 'year'
  final String recurrenceLabel;
  final String? nextBillingDate;
  final String? categoryId;
  final bool isActive;
  final bool detectedFromTransactions;
  final String? usageScore;
  final String monthlyEquivalent;

  factory SubscriptionModel.fromJson(Map<String, dynamic> json) {
    return SubscriptionModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      name: json['name'] as String,
      merchant: json['merchant'] as String?,
      amount: json['amount'].toString(),
      type: (json['type'] as String?) ?? 'expense',
      billingCycle: (json['billing_cycle'] as String?) ?? 'monthly',
      recurrenceInterval: (json['recurrence_interval'] as num?)?.toInt() ?? 1,
      recurrenceUnit: (json['recurrence_unit'] as String?) ?? 'month',
      recurrenceLabel: (json['recurrence_label'] as String?) ?? 'Ayda bir',
      nextBillingDate: json['next_billing_date'] as String?,
      categoryId: json['category_id'] as String?,
      isActive: (json['is_active'] as bool?) ?? true,
      detectedFromTransactions:
          (json['detected_from_transactions'] as bool?) ?? false,
      usageScore: json['usage_score']?.toString(),
      monthlyEquivalent: json['monthly_equivalent'].toString(),
    );
  }
}
