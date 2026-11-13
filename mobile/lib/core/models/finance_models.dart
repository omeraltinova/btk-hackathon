import 'json_readers.dart';

/// `income` or `expense`.
class Category {
  const Category({
    required this.id,
    required this.name,
    this.userId,
    this.icon,
    this.parentId,
    this.budgetMonthly,
  });

  factory Category.fromJson(JsonMap json) => Category(
    id: readString(json, 'id'),
    name: readString(json, 'name'),
    userId: readStringOrNull(json, 'user_id'),
    icon: readStringOrNull(json, 'icon'),
    parentId: readStringOrNull(json, 'parent_id'),
    budgetMonthly: readDecimalOrNull(json, 'budget_monthly'),
  );

  final String id;
  final String name;
  final String? userId;
  final String? icon;
  final String? parentId;

  /// Non-null means the category is managed as a zarf (envelope), even at 0.00.
  final String? budgetMonthly;
}

class Transaction {
  const Transaction({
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

  factory Transaction.fromJson(JsonMap json) => Transaction(
    id: readString(json, 'id'),
    userId: readString(json, 'user_id'),
    amount: readDecimal(json, 'amount'),
    type: readString(json, 'type', 'expense'),
    categoryId: readStringOrNull(json, 'category_id'),
    subscriptionId: readStringOrNull(json, 'subscription_id'),
    description: readStringOrNull(json, 'description'),
    merchant: readStringOrNull(json, 'merchant'),
    occurredAt: readDateTime(json, 'occurred_at'),
    source: readString(json, 'source', 'manual'),
    receiptImageUrl: readStringOrNull(json, 'receipt_image_url'),
  );

  final String id;
  final String userId;

  /// Decimal string, always positive; the sign comes from [type].
  final String amount;
  final String type;
  final String? categoryId;
  final String? subscriptionId;
  final String? description;
  final String? merchant;
  final DateTime occurredAt;
  final String source;
  final String? receiptImageUrl;

  bool get isIncome => type == 'income';
  bool get isExpense => type == 'expense';
  bool get isRecurring => source == 'recurring';
  bool get isFromReceipt => source == 'receipt_ocr';
}

class TransactionCategoryTotal {
  const TransactionCategoryTotal({
    required this.categoryName,
    required this.amount,
    required this.percentage,
    this.categoryId,
  });

  factory TransactionCategoryTotal.fromJson(JsonMap json) => TransactionCategoryTotal(
    categoryId: readStringOrNull(json, 'category_id'),
    categoryName: readString(json, 'category_name'),
    amount: readDecimal(json, 'amount'),
    percentage: readDecimal(json, 'percentage'),
  );

  final String? categoryId;
  final String categoryName;
  final String amount;
  final String percentage;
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

  factory TransactionRiskyCategory.fromJson(JsonMap json) => TransactionRiskyCategory(
    slug: readString(json, 'slug'),
    label: readString(json, 'label'),
    categoryName: readString(json, 'category_name'),
    budget: readDecimal(json, 'budget'),
    spent: readDecimal(json, 'spent'),
    remaining: readDecimal(json, 'remaining'),
    usedPercent: readDecimal(json, 'used_percent'),
  );

  final String slug;
  final String label;
  final String categoryName;
  final String budget;
  final String spent;
  final String remaining;
  final String usedPercent;
}

/// One zarf (envelope) budget for the current month.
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

  factory TransactionBudgetEnvelope.fromJson(JsonMap json) => TransactionBudgetEnvelope(
    slug: readString(json, 'slug'),
    label: readString(json, 'label'),
    categoryName: readString(json, 'category_name'),
    budget: readDecimal(json, 'budget'),
    spent: readDecimal(json, 'spent'),
    remaining: readDecimal(json, 'remaining'),
    daysLeftInMonth: readInt(json, 'days_left_in_month'),
    safeDailyAmount: readDecimal(json, 'safe_daily_amount'),
    usedPercent: readDecimalOrNull(json, 'used_percent'),
    status: readString(json, 'status', 'safe'),
    isSavingsGoal: readBool(json, 'is_savings_goal'),
    isCustom: readBool(json, 'is_custom'),
  );

  final String slug;
  final String label;
  final String categoryName;
  final String budget;
  final String spent;
  final String remaining;
  final int daysLeftInMonth;
  final String safeDailyAmount;
  final String? usedPercent;

  /// `safe`, `watch` or `over`.
  final String status;
  final bool isSavingsGoal;
  final bool isCustom;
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

  factory TransactionSummary.fromJson(JsonMap json) => TransactionSummary(
    periodStart: readString(json, 'period_start'),
    periodEnd: readString(json, 'period_end'),
    income: readDecimal(json, 'income'),
    expense: readDecimal(json, 'expense'),
    balance: readDecimal(json, 'balance'),
    previousIncome: readDecimal(json, 'previous_income'),
    previousExpense: readDecimal(json, 'previous_expense'),
    incomeChangePercent: readDecimalOrNull(json, 'income_change_percent'),
    expenseChangePercent: readDecimalOrNull(json, 'expense_change_percent'),
    categoryTotals: readJsonList(
      json,
      'category_totals',
    ).map(TransactionCategoryTotal.fromJson).toList(growable: false),
    budgetedMonth: readDecimal(json, 'budgeted_month'),
    spentMonth: readDecimal(json, 'spent_month'),
    remainingBudget: readDecimal(json, 'remaining_budget'),
    riskyCategory: readJsonMapOrNull(json, 'risky_category') == null
        ? null
        : TransactionRiskyCategory.fromJson(readJsonMap(json, 'risky_category')),
    envelopes: readJsonList(
      json,
      'envelopes',
    ).map(TransactionBudgetEnvelope.fromJson).toList(growable: false),
  );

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
}

/// Body of `POST /api/transactions`.
class TransactionCreateInput {
  const TransactionCreateInput({
    required this.amount,
    required this.type,
    required this.occurredAt,
    this.categoryId,
    this.description,
    this.merchant,
    this.source = 'manual',
    this.receiptImageUrl,
    this.rawOcrData,
  });

  /// API decimal string, e.g. `1250.50`.
  final String amount;
  final String type;

  /// UTC ISO-8601 string.
  final String occurredAt;
  final String? categoryId;
  final String? description;
  final String? merchant;
  final String source;

  /// Receipt photo URL and the OCR payload; set only for receipt confirmations.
  final String? receiptImageUrl;
  final JsonMap? rawOcrData;

  JsonMap toJson() => <String, dynamic>{
    'amount': amount,
    'type': type,
    'occurred_at': occurredAt,
    'category_id': categoryId,
    'description': description,
    'merchant': merchant,
    'source': source,
    if (receiptImageUrl != null) 'receipt_image_url': receiptImageUrl,
    if (rawOcrData != null) 'raw_ocr_data': rawOcrData,
  };
}

/// Body of `PATCH /api/transactions/{id}`. Only non-null fields are sent.
class TransactionUpdateInput {
  const TransactionUpdateInput({
    this.amount,
    this.type,
    this.categoryId,
    this.clearCategory = false,
    this.description,
    this.clearDescription = false,
    this.merchant,
    this.clearMerchant = false,
    this.occurredAt,
  });

  final String? amount;
  final String? type;
  final String? categoryId;
  final bool clearCategory;
  final String? description;
  final bool clearDescription;
  final String? merchant;
  final bool clearMerchant;
  final String? occurredAt;

  JsonMap toJson() => <String, dynamic>{
    if (amount != null) 'amount': amount,
    if (type != null) 'type': type,
    if (clearCategory) 'category_id': null,
    if (categoryId != null) 'category_id': categoryId,
    if (clearDescription) 'description': null,
    if (description != null) 'description': description,
    if (clearMerchant) 'merchant': null,
    if (merchant != null) 'merchant': merchant,
    if (occurredAt != null) 'occurred_at': occurredAt,
  };
}

class ReceiptItem {
  const ReceiptItem({required this.name, this.quantity, this.amount});

  factory ReceiptItem.fromJson(JsonMap json) => ReceiptItem(
    name: readString(json, 'name'),
    quantity: readDecimalOrNull(json, 'quantity'),
    amount: readDecimalOrNull(json, 'amount'),
  );

  final String name;
  final String? quantity;
  final String? amount;
}

/// Parsed receipt returned by `POST /api/receipts/upload`. Nothing is saved until
/// the user confirms it through the normal transaction create call.
class ReceiptCandidate {
  const ReceiptCandidate({
    required this.amount,
    required this.occurredAt,
    required this.description,
    required this.receiptImageUrl,
    required this.items,
    required this.confidence,
    this.merchant,
    this.categoryId,
    this.categoryName,
    this.rawOcrData = const <String, dynamic>{},
  });

  factory ReceiptCandidate.fromJson(JsonMap json) => ReceiptCandidate(
    merchant: readStringOrNull(json, 'merchant'),
    amount: readDecimal(json, 'amount'),
    occurredAt: readString(json, 'occurred_at'),
    categoryId: readStringOrNull(json, 'category_id'),
    categoryName: readStringOrNull(json, 'category_name'),
    description: readString(json, 'description'),
    receiptImageUrl: readString(json, 'receipt_image_url'),
    rawOcrData: readJsonMap(json, 'raw_ocr_data'),
    items: readJsonList(json, 'items').map(ReceiptItem.fromJson).toList(growable: false),
    confidence: readDecimal(json, 'confidence', '0'),
  );

  final String amount;
  final String occurredAt;
  final String description;
  final String receiptImageUrl;
  final List<ReceiptItem> items;
  final String confidence;
  final String? merchant;
  final String? categoryId;
  final String? categoryName;
  final JsonMap rawOcrData;
}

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

  factory Subscription.fromJson(JsonMap json) => Subscription(
    id: readString(json, 'id'),
    userId: readString(json, 'user_id'),
    name: readString(json, 'name'),
    merchant: readStringOrNull(json, 'merchant'),
    amount: readDecimal(json, 'amount'),
    type: readString(json, 'type', 'expense'),
    billingCycle: readString(json, 'billing_cycle', 'monthly'),
    recurrenceInterval: readInt(json, 'recurrence_interval', 1),
    recurrenceUnit: readString(json, 'recurrence_unit', 'month'),
    recurrenceLabel: readString(json, 'recurrence_label'),
    nextBillingDate: readStringOrNull(json, 'next_billing_date'),
    categoryId: readStringOrNull(json, 'category_id'),
    isActive: readBool(json, 'is_active', true),
    detectedFromTransactions: readBool(json, 'detected_from_transactions'),
    usageScore: readDecimalOrNull(json, 'usage_score'),
    monthlyEquivalent: readDecimal(json, 'monthly_equivalent'),
  );

  final String id;
  final String userId;
  final String name;
  final String? merchant;
  final String amount;

  /// `income` or `expense`.
  final String type;

  /// `weekly`, `monthly`, `yearly` or `custom`.
  final String billingCycle;
  final int recurrenceInterval;

  /// `day`, `week`, `month` or `year`.
  final String recurrenceUnit;
  final String recurrenceLabel;

  /// `yyyy-MM-dd`.
  final String? nextBillingDate;
  final String? categoryId;
  final bool isActive;
  final bool detectedFromTransactions;
  final String? usageScore;
  final String monthlyEquivalent;

  bool get isIncome => type == 'income';
}

/// Body of `POST /api/subscriptions`.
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
  final String? merchant;
  final String amount;
  final String type;
  final String billingCycle;
  final int? recurrenceInterval;
  final String? recurrenceUnit;

  /// `yyyy-MM-dd`.
  final String? nextBillingDate;
  final String? categoryId;
  final bool isActive;

  JsonMap toJson() => <String, dynamic>{
    'name': name,
    'merchant': merchant,
    'amount': amount,
    'type': type,
    'billing_cycle': billingCycle,
    'recurrence_interval': recurrenceInterval,
    'recurrence_unit': recurrenceUnit,
    'next_billing_date': nextBillingDate,
    'category_id': categoryId,
    'is_active': isActive,
  };
}

/// Body of `PATCH /api/subscriptions/{id}`. Only non-null fields are sent.
class SubscriptionUpdateInput {
  const SubscriptionUpdateInput({
    this.name,
    this.merchant,
    this.amount,
    this.type,
    this.billingCycle,
    this.recurrenceInterval,
    this.recurrenceUnit,
    this.nextBillingDate,
    this.categoryId,
    this.isActive,
    this.clearMerchant = false,
    this.clearNextBillingDate = false,
    this.clearCategory = false,
  });

  final String? name;
  final String? merchant;
  final String? amount;
  final String? type;
  final String? billingCycle;
  final int? recurrenceInterval;
  final String? recurrenceUnit;
  final String? nextBillingDate;
  final String? categoryId;
  final bool? isActive;

  /// Explicit clears: a null is sent so the server drops the stored value.
  final bool clearMerchant;
  final bool clearNextBillingDate;
  final bool clearCategory;

  JsonMap toJson() => <String, dynamic>{
    if (name != null) 'name': name,
    if (clearMerchant) 'merchant': null,
    if (merchant != null) 'merchant': merchant,
    if (amount != null) 'amount': amount,
    if (type != null) 'type': type,
    if (billingCycle != null) 'billing_cycle': billingCycle,
    if (recurrenceInterval != null) 'recurrence_interval': recurrenceInterval,
    if (recurrenceUnit != null) 'recurrence_unit': recurrenceUnit,
    if (clearNextBillingDate) 'next_billing_date': null,
    if (nextBillingDate != null) 'next_billing_date': nextBillingDate,
    if (clearCategory) 'category_id': null,
    if (categoryId != null) 'category_id': categoryId,
    if (isActive != null) 'is_active': isActive,
  };
}

class SavingGoal {
  const SavingGoal({
    required this.id,
    required this.userId,
    required this.goalType,
    required this.categoryName,
    required this.title,
    required this.baseline,
    required this.targetSpendingAmount,
    required this.targetSavingAmount,
    required this.currentAmount,
    required this.startDate,
    required this.endDate,
    required this.status,
    required this.createdBy,
    this.categoryId,
    this.targetAmount,
    this.monthlyContribution,
    this.strategy,
  });

  factory SavingGoal.fromJson(JsonMap json) => SavingGoal(
    id: readString(json, 'id'),
    userId: readString(json, 'user_id'),
    goalType: readString(json, 'goal_type', 'expense_reduction'),
    categoryId: readStringOrNull(json, 'category_id'),
    categoryName: readString(json, 'category_name'),
    title: readString(json, 'title'),
    baseline: readDecimal(json, 'baseline_amount'),
    targetSpendingAmount: readDecimal(json, 'target_spending_amount'),
    targetSavingAmount: readDecimal(json, 'target_saving_amount'),
    targetAmount: readDecimalOrNull(json, 'target_amount'),
    currentAmount: readDecimal(json, 'current_amount'),
    monthlyContribution: readDecimalOrNull(json, 'monthly_contribution'),
    startDate: readString(json, 'start_date'),
    endDate: readString(json, 'end_date'),
    status: readString(json, 'status', 'active'),
    createdBy: readString(json, 'created_by', 'manual'),
    strategy: readJsonMapOrNull(json, 'strategy'),
  );

  final String id;
  final String userId;

  /// `expense_reduction` (tasarruf) or `accumulation` (birikim).
  final String goalType;
  final String? categoryId;
  final String categoryName;
  final String title;
  final String baseline;
  final String targetSpendingAmount;
  final String targetSavingAmount;

  /// Accumulation goals only.
  final String? targetAmount;
  final String currentAmount;
  final String? monthlyContribution;

  /// `yyyy-MM-dd` or an ISO datetime string.
  final String startDate;
  final String endDate;

  /// `active`, `completed` or `paused`.
  final String status;
  final String createdBy;
  final JsonMap? strategy;

  bool get isAccumulation => goalType == 'accumulation';
  bool get isExpenseReduction => goalType == 'expense_reduction';
}

class SavingGoalProgress {
  const SavingGoalProgress({
    required this.goal,
    required this.actualSpending,
    required this.savedAmount,
    required this.remainingLimit,
    required this.remainingAmount,
    required this.progressPercent,
    required this.expectedSpendingToDate,
    required this.statusLabel,
    required this.tactics,
  });

  factory SavingGoalProgress.fromJson(JsonMap json) => SavingGoalProgress(
    goal: SavingGoal.fromJson(readJsonMap(json, 'goal')),
    actualSpending: readDecimal(json, 'actual_spending'),
    savedAmount: readDecimal(json, 'saved_amount'),
    remainingLimit: readDecimal(json, 'remaining_limit'),
    remainingAmount: readDecimal(json, 'remaining_amount'),
    progressPercent: readDecimal(json, 'progress_percent'),
    expectedSpendingToDate: readDecimal(json, 'expected_spending_to_date'),
    statusLabel: readString(json, 'status_label', 'on_track'),
    tactics: readStringList(json, 'tactics'),
  );

  final SavingGoal goal;
  final String actualSpending;
  final String savedAmount;
  final String remainingLimit;
  final String remainingAmount;
  final String progressPercent;
  final String expectedSpendingToDate;

  /// `on_track`, `at_risk`, `over_limit` or `completed`.
  final String statusLabel;
  final List<String> tactics;
}
