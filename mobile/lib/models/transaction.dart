import 'json.dart';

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

  final String id;
  final String userId;
  final String amount;
  final String type;
  final String occurredAt;
  final String source;
  final String? categoryId;
  final String? subscriptionId;
  final String? description;
  final String? merchant;
  final String? receiptImageUrl;

  bool get isIncome => type == 'income';
  bool get isExpense => type == 'expense';
  bool get isReceipt => source == 'receipt_ocr';
  bool get isRecurring => source == 'recurring';

  String get displayMerchant => (merchant == null || merchant!.trim().isEmpty)
      ? 'İsimsiz işlem'
      : merchant!;

  String get sourceLabel {
    switch (source) {
      case 'receipt_ocr':
        return 'Fiş';
      case 'recurring':
        return 'Tekrarlayan';
      default:
        return 'Manuel';
    }
  }

  factory Transaction.fromJson(Map<String, dynamic> json) => Transaction(
    id: asString(json['id']),
    userId: asString(json['user_id']),
    amount: asString(json['amount'], fallback: '0'),
    type: asString(json['type'], fallback: 'expense'),
    occurredAt: asString(json['occurred_at']),
    source: asString(json['source'], fallback: 'manual'),
    categoryId: asStringOrNull(json['category_id']),
    subscriptionId: asStringOrNull(json['subscription_id']),
    description: asStringOrNull(json['description']),
    merchant: asStringOrNull(json['merchant']),
    receiptImageUrl: asStringOrNull(json['receipt_image_url']),
  );
}

class CategoryTotal {
  const CategoryTotal({
    required this.categoryName,
    required this.amount,
    required this.percentage,
    this.categoryId,
  });

  final String? categoryId;
  final String categoryName;
  final String amount;
  final String percentage;

  factory CategoryTotal.fromJson(Map<String, dynamic> json) => CategoryTotal(
    categoryId: asStringOrNull(json['category_id']),
    categoryName: asString(json['category_name'], fallback: 'Diğer'),
    amount: asString(json['amount'], fallback: '0'),
    percentage: asString(json['percentage'], fallback: '0'),
  );
}

class RiskyCategory {
  const RiskyCategory({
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

  factory RiskyCategory.fromJson(Map<String, dynamic> json) => RiskyCategory(
    slug: asString(json['slug']),
    label: asString(json['label']),
    categoryName: asString(json['category_name']),
    budget: asString(json['budget'], fallback: '0'),
    spent: asString(json['spent'], fallback: '0'),
    remaining: asString(json['remaining'], fallback: '0'),
    usedPercent: asString(json['used_percent'], fallback: '0'),
  );
}

class BudgetEnvelope {
  const BudgetEnvelope({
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
  final String status; // safe | watch | over
  final bool isSavingsGoal;
  final bool isCustom;
  final String? usedPercent;

  bool get isOver => status == 'over';
  bool get isWatch => status == 'watch';
  bool get isSafe => status == 'safe';

  double get progress {
    final budgetValue = double.tryParse(budget) ?? 0;
    if (budgetValue <= 0) return 0;
    return ((double.tryParse(spent) ?? 0) / budgetValue).clamp(0, 1.5);
  }

  factory BudgetEnvelope.fromJson(Map<String, dynamic> json) => BudgetEnvelope(
    slug: asString(json['slug']),
    label: asString(json['label']),
    categoryName: asString(json['category_name']),
    budget: asString(json['budget'], fallback: '0'),
    spent: asString(json['spent'], fallback: '0'),
    remaining: asString(json['remaining'], fallback: '0'),
    daysLeftInMonth: asInt(json['days_left_in_month']),
    safeDailyAmount: asString(json['safe_daily_amount'], fallback: '0'),
    status: asString(json['status'], fallback: 'safe'),
    isSavingsGoal: asBool(json['is_savings_goal']),
    isCustom: asBool(json['is_custom']),
    usedPercent: asStringOrNull(json['used_percent']),
  );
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
  final List<CategoryTotal> categoryTotals;
  final String budgetedMonth;
  final String spentMonth;
  final String remainingBudget;
  final RiskyCategory? riskyCategory;
  final List<BudgetEnvelope> envelopes;

  List<BudgetEnvelope> get activeEnvelopes =>
      envelopes.where((e) => (double.tryParse(e.budget) ?? 0) > 0).toList();

  factory TransactionSummary.fromJson(Map<String, dynamic> json) =>
      TransactionSummary(
        periodStart: asString(json['period_start']),
        periodEnd: asString(json['period_end']),
        income: asString(json['income'], fallback: '0'),
        expense: asString(json['expense'], fallback: '0'),
        balance: asString(json['balance'], fallback: '0'),
        previousIncome: asString(json['previous_income'], fallback: '0'),
        previousExpense: asString(json['previous_expense'], fallback: '0'),
        incomeChangePercent: asStringOrNull(json['income_change_percent']),
        expenseChangePercent: asStringOrNull(json['expense_change_percent']),
        categoryTotals: asMapList(json['category_totals'])
            .map(CategoryTotal.fromJson)
            .toList(growable: false),
        budgetedMonth: asString(json['budgeted_month'], fallback: '0'),
        spentMonth: asString(json['spent_month'], fallback: '0'),
        remainingBudget: asString(json['remaining_budget'], fallback: '0'),
        riskyCategory: json['risky_category'] == null
            ? null
            : RiskyCategory.fromJson(asMap(json['risky_category'])),
        envelopes: asMapList(json['envelopes'])
            .map(BudgetEnvelope.fromJson)
            .toList(growable: false),
      );
}

class ReceiptItem {
  const ReceiptItem({required this.name, this.quantity, this.amount});

  final String name;
  final String? quantity;
  final String? amount;

  factory ReceiptItem.fromJson(Map<String, dynamic> json) => ReceiptItem(
    name: asString(json['name']),
    quantity: asStringOrNull(json['quantity']),
    amount: asStringOrNull(json['amount']),
  );
}

class ReceiptCandidate {
  const ReceiptCandidate({
    required this.amount,
    required this.occurredAt,
    required this.description,
    required this.receiptImageUrl,
    required this.rawOcrData,
    required this.items,
    required this.confidence,
    this.merchant,
    this.categoryId,
    this.categoryName,
  });

  final String amount;
  final String occurredAt;
  final String description;
  final String receiptImageUrl;
  final Map<String, dynamic> rawOcrData;
  final List<ReceiptItem> items;
  final String confidence;
  final String? merchant;
  final String? categoryId;
  final String? categoryName;

  factory ReceiptCandidate.fromJson(Map<String, dynamic> json) =>
      ReceiptCandidate(
        amount: asString(json['amount'], fallback: '0'),
        occurredAt: asString(json['occurred_at']),
        description: asString(json['description']),
        receiptImageUrl: asString(json['receipt_image_url']),
        rawOcrData: asMap(json['raw_ocr_data']),
        items: asMapList(json['items'])
            .map(ReceiptItem.fromJson)
            .toList(growable: false),
        confidence: asString(json['confidence']),
        merchant: asStringOrNull(json['merchant']),
        categoryId: asStringOrNull(json['category_id']),
        categoryName: asStringOrNull(json['category_name']),
      );
}

class TransactionCreateInput {
  const TransactionCreateInput({
    required this.amount,
    required this.type,
    required this.occurredAt,
    this.categoryId,
    this.description,
    this.merchant,
    this.source,
    this.receiptImageUrl,
    this.rawOcrData,
  });

  final String amount;
  final String type;
  final String occurredAt;
  final String? categoryId;
  final String? description;
  final String? merchant;
  final String? source;
  final String? receiptImageUrl;
  final Map<String, dynamic>? rawOcrData;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'amount': amount,
    'type': type,
    'occurred_at': occurredAt,
    if (categoryId != null) 'category_id': categoryId,
    if (description != null && description!.isNotEmpty)
      'description': description,
    if (merchant != null && merchant!.isNotEmpty) 'merchant': merchant,
    if (source != null) 'source': source,
    if (receiptImageUrl != null) 'receipt_image_url': receiptImageUrl,
    if (rawOcrData != null) 'raw_ocr_data': rawOcrData,
  };
}

class TransactionUpdateInput {
  const TransactionUpdateInput({
    this.amount,
    this.type,
    this.categoryId,
    this.description,
    this.merchant,
    this.occurredAt,
  });

  final String? amount;
  final String? type;
  final String? categoryId;
  final String? description;
  final String? merchant;
  final String? occurredAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'amount': ?amount,
    'type': ?type,
    // Explicit null clears the field on PATCH; omitting it would keep the
    // old category/note (web sends explicit nulls too).
    'category_id': categoryId,
    'description': description,
    'merchant': ?merchant,
    'occurred_at': ?occurredAt,
  };
}
