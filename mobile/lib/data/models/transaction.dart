/// Transaction, category, receipt and summary models.
library;

class Category {
  const Category({
    required this.id,
    required this.userId,
    required this.name,
    required this.icon,
    required this.parentId,
    required this.budgetMonthly,
  });

  final String id;
  final String? userId;
  final String name;
  final String? icon;
  final String? parentId;
  final String? budgetMonthly;

  factory Category.fromJson(Map<String, dynamic> json) => Category(
        id: json['id'] as String,
        userId: json['user_id'] as String?,
        name: json['name'] as String,
        icon: json['icon'] as String?,
        parentId: json['parent_id'] as String?,
        budgetMonthly: json['budget_monthly'] as String?,
      );
}

enum TransactionType { income, expense }

TransactionType transactionTypeFrom(String value) =>
    value == 'income' ? TransactionType.income : TransactionType.expense;

enum TransactionSource { manual, receiptOcr, recurring }

TransactionSource transactionSourceFrom(String value) => switch (value) {
      'receipt_ocr' => TransactionSource.receiptOcr,
      'recurring' => TransactionSource.recurring,
      _ => TransactionSource.manual,
    };

extension TransactionSourceLabel on TransactionSource {
  String get label => switch (this) {
        TransactionSource.manual => 'Manuel',
        TransactionSource.receiptOcr => 'Fiş taraması',
        TransactionSource.recurring => 'Tekrarlayan',
      };
}

class Transaction {
  const Transaction({
    required this.id,
    required this.userId,
    required this.amount,
    required this.type,
    required this.categoryId,
    required this.subscriptionId,
    required this.description,
    required this.merchant,
    required this.occurredAt,
    required this.source,
    required this.receiptImageUrl,
  });

  final String id;
  final String userId;
  final String amount;
  final TransactionType type;
  final String? categoryId;
  final String? subscriptionId;
  final String? description;
  final String? merchant;
  final DateTime occurredAt;
  final TransactionSource source;
  final String? receiptImageUrl;

  factory Transaction.fromJson(Map<String, dynamic> json) => Transaction(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        amount: json['amount'] as String,
        type: transactionTypeFrom(json['type'] as String),
        categoryId: json['category_id'] as String?,
        subscriptionId: json['subscription_id'] as String?,
        description: json['description'] as String?,
        merchant: json['merchant'] as String?,
        occurredAt: DateTime.parse(json['occurred_at'] as String),
        source: transactionSourceFrom(json['source'] as String? ?? 'manual'),
        receiptImageUrl: json['receipt_image_url'] as String?,
      );

  /// Signed kurus value (+income, -expense).
  int get signedKurus =>
      TrFormatX.transactionAmountToKurus(amount, type.name);
}

/// Small helper to avoid importing format layer into models.
class TrFormatX {
  const TrFormatX._();

  static int transactionAmountToKurus(String amount, String type) {
    final int value = _amountToKurus(amount);
    return type == 'income' ? value : -value;
  }

  static int _amountToKurus(String amount) {
    final String trimmed = amount.trim();
    final int sign = trimmed.startsWith('-') ? -1 : 1;
    final String normalized = trimmed.replaceFirst('-', '').replaceAll(',', '.');
    final List<String> parts = normalized.split('.');
    int lira;
    String fraction;
    if (parts.length > 2) {
      lira = int.tryParse(parts.sublist(0, parts.length - 1).join()) ?? 0;
      fraction = parts.last;
    } else if (parts.length == 2) {
      lira = int.tryParse(parts[0]) ?? 0;
      fraction = parts[1];
    } else {
      lira = int.tryParse(parts[0]) ?? 0;
      fraction = '';
    }
    final int kurus = int.tryParse(fraction.padRight(2, '0').substring(0, 2)) ?? 0;
    return sign * (lira * 100 + kurus);
  }
}

class TransactionCreateInput {
  const TransactionCreateInput({
    required this.amount,
    required this.type,
    this.categoryId,
    this.description,
    this.merchant,
    required this.occurredAt,
    this.source = 'manual',
    this.receiptImageUrl,
    this.rawOcrData,
  });

  final String amount; // backend decimal string "1250.50"
  final TransactionType type;
  final String? categoryId;
  final String? description;
  final String? merchant;
  final String occurredAt; // ISO 8601
  final String source;
  final String? receiptImageUrl;
  final Map<String, dynamic>? rawOcrData;

  Map<String, dynamic> toJson() => {
        'amount': amount,
        'type': type.name,
        'category_id': categoryId,
        'description': description,
        'merchant': merchant,
        'occurred_at': occurredAt,
        'source': source,
        'receipt_image_url': receiptImageUrl,
        'raw_ocr_data': rawOcrData,
      }..removeWhere((_, v) => v == null);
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
  final TransactionType? type;
  final String? categoryId;
  final String? description;
  final String? merchant;
  final String? occurredAt;

  Map<String, dynamic> toJson() => {
        'amount': amount,
        'type': type?.name,
        'category_id': categoryId,
        'description': description,
        'merchant': merchant,
        'occurred_at': occurredAt,
      }..removeWhere((_, v) => v == null);
}

// ---- Receipts ----

class ReceiptItem {
  const ReceiptItem({required this.name, required this.quantity, required this.amount});

  final String name;
  final String? quantity;
  final String? amount;

  factory ReceiptItem.fromJson(Map<String, dynamic> json) => ReceiptItem(
        name: json['name'] as String,
        quantity: json['quantity'] as String?,
        amount: json['amount'] as String?,
      );
}

class ReceiptCandidate {
  const ReceiptCandidate({
    required this.merchant,
    required this.amount,
    required this.occurredAt,
    required this.categoryId,
    required this.categoryName,
    required this.description,
    required this.receiptImageUrl,
    required this.rawOcrData,
    required this.items,
    required this.confidence,
  });

  final String? merchant;
  final String amount;
  final String occurredAt;
  final String? categoryId;
  final String? categoryName;
  final String description;
  final String receiptImageUrl;
  final Map<String, dynamic> rawOcrData;
  final List<ReceiptItem> items;
  final String confidence;

  factory ReceiptCandidate.fromJson(Map<String, dynamic> json) => ReceiptCandidate(
        merchant: json['merchant'] as String?,
        amount: json['amount'] as String,
        occurredAt: json['occurred_at'] as String,
        categoryId: json['category_id'] as String?,
        categoryName: json['category_name'] as String?,
        description: (json['description'] as String?) ?? '',
        receiptImageUrl: json['receipt_image_url'] as String,
        rawOcrData: (json['raw_ocr_data'] as Map<String, dynamic>?) ?? const {},
        items: ((json['items'] as List<dynamic>?) ?? const [])
            .map((e) => ReceiptItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        confidence: (json['confidence'] as String?) ?? '',
      );
}

// ---- Summary ----

class TransactionCategoryTotal {
  const TransactionCategoryTotal({
    required this.categoryId,
    required this.categoryName,
    required this.amount,
    required this.percentage,
  });

  final String? categoryId;
  final String categoryName;
  final String amount;
  final String percentage;

  factory TransactionCategoryTotal.fromJson(Map<String, dynamic> json) =>
      TransactionCategoryTotal(
        categoryId: json['category_id'] as String?,
        categoryName: json['category_name'] as String,
        amount: json['amount'] as String,
        percentage: json['percentage'] as String,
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
    required this.usedPercent,
    required this.status,
    required this.isSavingsGoal,
    required this.isCustom,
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
  final String status; // safe | watch | over
  final bool isSavingsGoal;
  final bool isCustom;

  factory BudgetEnvelope.fromJson(Map<String, dynamic> json) => BudgetEnvelope(
        slug: json['slug'] as String,
        label: json['label'] as String,
        categoryName: json['category_name'] as String,
        budget: json['budget'] as String,
        spent: json['spent'] as String,
        remaining: json['remaining'] as String,
        daysLeftInMonth: (json['days_left_in_month'] as num?)?.toInt() ?? 0,
        safeDailyAmount: json['safe_daily_amount'] as String? ?? '0',
        usedPercent: json['used_percent'] as String?,
        status: json['status'] as String? ?? 'safe',
        isSavingsGoal: (json['is_savings_goal'] as bool?) ?? false,
        isCustom: (json['is_custom'] as bool?) ?? false,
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
    required this.incomeChangePercent,
    required this.expenseChangePercent,
    required this.categoryTotals,
    required this.budgetedMonth,
    required this.spentMonth,
    required this.remainingBudget,
    required this.riskyCategory,
    required this.envelopes,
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
  final TransactionCategoryTotal? riskyCategory;
  final List<BudgetEnvelope> envelopes;

  factory TransactionSummary.fromJson(Map<String, dynamic> json) => TransactionSummary(
        periodStart: json['period_start'] as String,
        periodEnd: json['period_end'] as String,
        income: json['income'] as String,
        expense: json['expense'] as String,
        balance: json['balance'] as String,
        previousIncome: json['previous_income'] as String,
        previousExpense: json['previous_expense'] as String,
        incomeChangePercent: json['income_change_percent'] as String?,
        expenseChangePercent: json['expense_change_percent'] as String?,
        categoryTotals: ((json['category_totals'] as List<dynamic>?) ?? const [])
            .map((e) => TransactionCategoryTotal.fromJson(e as Map<String, dynamic>))
            .toList(),
        budgetedMonth: json['budgeted_month'] as String? ?? '0',
        spentMonth: json['spent_month'] as String? ?? '0',
        remainingBudget: json['remaining_budget'] as String? ?? '0',
        riskyCategory: json['risky_category'] == null
            ? null
            : TransactionCategoryTotal.fromJson(json['risky_category'] as Map<String, dynamic>),
        envelopes: ((json['envelopes'] as List<dynamic>?) ?? const [])
            .map((e) => BudgetEnvelope.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
