/// API models — a Dart port of `frontend/lib/types.ts`.
library;
///
/// Money stays a decimal string end-to-end (İK-2). Nullable fields mirror the
/// backend contract; unknown JSON shapes degrade to safe defaults rather than
/// throwing, so a backend drift never hard-crashes a screen.

Map<String, dynamic> _map(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

List<Map<String, dynamic>> _mapList(dynamic value) =>
    value is List ? value.map(_map).toList() : const [];

String? _strOrNull(dynamic value) => value is String ? value : null;

double? _doubleOrNull(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse('$value');

// ---------------------------------------------------------------------------
// Auth
// ---------------------------------------------------------------------------

class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    this.parentId,
    this.familyId,
    this.birthDate,
    this.age,
    this.ageStatus,
    required this.financeLevel,
    required this.isDemo,
  });

  final String id;
  final String email;
  final String name;
  final String role; // parent | child | individual
  final String? parentId;
  final String? familyId;
  final String? birthDate;
  final int? age;
  final String? ageStatus; // minor | adult
  final String financeLevel; // beginner | intermediate | advanced | child
  final bool isDemo;

  bool get isMinor => ageStatus == 'minor';
  bool get isParent => role == 'parent';

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
        id: json['id'] as String? ?? '',
        email: json['email'] as String? ?? '',
        name: json['name'] as String? ?? '',
        role: json['role'] as String? ?? 'individual',
        parentId: _strOrNull(json['parent_id']),
        familyId: _strOrNull(json['family_id']),
        birthDate: _strOrNull(json['birth_date']),
        age: json['age'] is num ? (json['age'] as num).toInt() : null,
        ageStatus: _strOrNull(json['age_status']),
        financeLevel: json['finance_level'] as String? ?? 'beginner',
        isDemo: json['is_demo'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'name': name,
        'role': role,
        'parent_id': parentId,
        'family_id': familyId,
        'birth_date': birthDate,
        'age': age,
        'age_status': ageStatus,
        'finance_level': financeLevel,
        'is_demo': isDemo,
      };
}

class TokenResponse {
  const TokenResponse({required this.accessToken, required this.user});

  final String accessToken;
  final AuthUser user;

  factory TokenResponse.fromJson(Map<String, dynamic> json) => TokenResponse(
        accessToken: json['access_token'] as String? ?? '',
        user: AuthUser.fromJson(_map(json['user'])),
      );
}

class DemoAccount {
  const DemoAccount({
    required this.email,
    required this.password,
    required this.name,
    required this.role,
    this.age,
    this.ageStatus,
    required this.financeLevel,
    this.familyLabel,
    required this.tagline,
  });

  final String email;
  final String password;
  final String name;
  final String role;
  final int? age;
  final String? ageStatus;
  final String financeLevel;
  final String? familyLabel;
  final String tagline;

  factory DemoAccount.fromJson(Map<String, dynamic> json) => DemoAccount(
        email: json['email'] as String? ?? '',
        password: json['password'] as String? ?? '',
        name: json['name'] as String? ?? '',
        role: json['role'] as String? ?? 'individual',
        age: json['age'] is num ? (json['age'] as num).toInt() : null,
        ageStatus: _strOrNull(json['age_status']),
        financeLevel: json['finance_level'] as String? ?? 'beginner',
        familyLabel: _strOrNull(json['family_label']),
        tagline: json['tagline'] as String? ?? '',
      );
}

// ---------------------------------------------------------------------------
// Categories & transactions
// ---------------------------------------------------------------------------

class Category {
  const Category({
    required this.id,
    this.userId,
    required this.name,
    this.icon,
    this.parentId,
    this.budgetMonthly,
  });

  final String id;
  final String? userId; // null → system default
  final String name;
  final String? icon;
  final String? parentId;
  final String? budgetMonthly;

  bool get isSystemDefault => userId == null;
  bool get isEnvelopeManaged => budgetMonthly != null;

  factory Category.fromJson(Map<String, dynamic> json) => Category(
        id: json['id'] as String? ?? '',
        userId: _strOrNull(json['user_id']),
        name: json['name'] as String? ?? '',
        icon: _strOrNull(json['icon']),
        parentId: _strOrNull(json['parent_id']),
        budgetMonthly: _strOrNull(json['budget_monthly']),
      );
}

class Transaction {
  const Transaction({
    required this.id,
    required this.userId,
    required this.amount,
    required this.type,
    this.categoryId,
    this.subscriptionId,
    this.description,
    this.merchant,
    required this.occurredAt,
    required this.source,
    this.receiptImageUrl,
  });

  final String id;
  final String userId;
  final String amount;
  final String type; // income | expense
  final String? categoryId;
  final String? subscriptionId;
  final String? description;
  final String? merchant;
  final String occurredAt;
  final String source; // manual | receipt_ocr | recurring
  final String? receiptImageUrl;

  bool get isExpense => type == 'expense';
  String get displayLabel =>
      (merchant != null && merchant!.isNotEmpty)
          ? merchant!
          : (description != null && description!.isNotEmpty)
              ? description!
              : 'İsimsiz işlem';

  factory Transaction.fromJson(Map<String, dynamic> json) => Transaction(
        id: json['id'] as String? ?? '',
        userId: json['user_id'] as String? ?? '',
        amount: json['amount'] as String? ?? '0',
        type: json['type'] as String? ?? 'expense',
        categoryId: _strOrNull(json['category_id']),
        subscriptionId: _strOrNull(json['subscription_id']),
        description: _strOrNull(json['description']),
        merchant: _strOrNull(json['merchant']),
        occurredAt: json['occurred_at'] as String? ?? '',
        source: json['source'] as String? ?? 'manual',
        receiptImageUrl: _strOrNull(json['receipt_image_url']),
      );
}

class ReceiptItem {
  const ReceiptItem({required this.name, this.quantity, this.amount});

  final String name;
  final String? quantity;
  final String? amount;

  factory ReceiptItem.fromJson(Map<String, dynamic> json) => ReceiptItem(
        name: json['name'] as String? ?? '',
        quantity: _strOrNull(json['quantity']),
        amount: _strOrNull(json['amount']),
      );
}

class ReceiptCandidate {
  const ReceiptCandidate({
    this.merchant,
    required this.amount,
    required this.occurredAt,
    this.categoryId,
    this.categoryName,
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

  factory ReceiptCandidate.fromJson(Map<String, dynamic> json) =>
      ReceiptCandidate(
        merchant: _strOrNull(json['merchant']),
        amount: json['amount'] as String? ?? '0',
        occurredAt: json['occurred_at'] as String? ?? '',
        categoryId: _strOrNull(json['category_id']),
        categoryName: _strOrNull(json['category_name']),
        description: json['description'] as String? ?? '',
        receiptImageUrl: json['receipt_image_url'] as String? ?? '',
        rawOcrData: _map(json['raw_ocr_data']),
        items: _mapList(json['items']).map(ReceiptItem.fromJson).toList(),
        confidence: json['confidence'] as String? ?? '0',
      );
}

class CategoryTotal {
  const CategoryTotal({
    this.categoryId,
    required this.categoryName,
    required this.amount,
    required this.percentage,
  });

  final String? categoryId;
  final String categoryName;
  final String amount;
  final String percentage;

  factory CategoryTotal.fromJson(Map<String, dynamic> json) => CategoryTotal(
        categoryId: _strOrNull(json['category_id']),
        categoryName: json['category_name'] as String? ?? 'Diğer',
        amount: json['amount'] as String? ?? '0',
        percentage: json['percentage'] as String? ?? '0',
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
        slug: json['slug'] as String? ?? '',
        label: json['label'] as String? ?? '',
        categoryName: json['category_name'] as String? ?? '',
        budget: json['budget'] as String? ?? '0',
        spent: json['spent'] as String? ?? '0',
        remaining: json['remaining'] as String? ?? '0',
        usedPercent: json['used_percent'] as String? ?? '0',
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
    this.usedPercent,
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

  double get usedFraction {
    final budget = _doubleOrNull(this.budget) ?? 0;
    if (budget <= 0) return 0;
    final spent = _doubleOrNull(this.spent) ?? 0;
    return (spent / budget).clamp(0.0, 1.5);
  }

  factory BudgetEnvelope.fromJson(Map<String, dynamic> json) => BudgetEnvelope(
        slug: json['slug'] as String? ?? '',
        label: json['label'] as String? ?? '',
        categoryName: json['category_name'] as String? ?? '',
        budget: json['budget'] as String? ?? '0',
        spent: json['spent'] as String? ?? '0',
        remaining: json['remaining'] as String? ?? '0',
        daysLeftInMonth:
            json['days_left_in_month'] is num ? (json['days_left_in_month'] as num).toInt() : 0,
        safeDailyAmount: json['safe_daily_amount'] as String? ?? '0',
        usedPercent: _strOrNull(json['used_percent']),
        status: json['status'] as String? ?? 'safe',
        isSavingsGoal: json['is_savings_goal'] as bool? ?? false,
        isCustom: json['is_custom'] as bool? ?? false,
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
    this.incomeChangePercent,
    this.expenseChangePercent,
    required this.categoryTotals,
    required this.budgetedMonth,
    required this.spentMonth,
    required this.remainingBudget,
    this.riskyCategory,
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
  final List<CategoryTotal> categoryTotals;
  final String budgetedMonth;
  final String spentMonth;
  final String remainingBudget;
  final RiskyCategory? riskyCategory;
  final List<BudgetEnvelope> envelopes;

  factory TransactionSummary.fromJson(Map<String, dynamic> json) =>
      TransactionSummary(
        periodStart: json['period_start'] as String? ?? '',
        periodEnd: json['period_end'] as String? ?? '',
        income: json['income'] as String? ?? '0',
        expense: json['expense'] as String? ?? '0',
        balance: json['balance'] as String? ?? '0',
        previousIncome: json['previous_income'] as String? ?? '0',
        previousExpense: json['previous_expense'] as String? ?? '0',
        incomeChangePercent: _strOrNull(json['income_change_percent']),
        expenseChangePercent: _strOrNull(json['expense_change_percent']),
        categoryTotals:
            _mapList(json['category_totals']).map(CategoryTotal.fromJson).toList(),
        budgetedMonth: json['budgeted_month'] as String? ?? '0',
        spentMonth: json['spent_month'] as String? ?? '0',
        remainingBudget: json['remaining_budget'] as String? ?? '0',
        riskyCategory: json['risky_category'] != null
            ? RiskyCategory.fromJson(_map(json['risky_category']))
            : null,
        envelopes:
            _mapList(json['envelopes']).map(BudgetEnvelope.fromJson).toList(),
      );
}

// ---------------------------------------------------------------------------
// Saving goals
// ---------------------------------------------------------------------------

class SavingGoal {
  const SavingGoal({
    required this.id,
    required this.userId,
    required this.goalType,
    this.categoryId,
    required this.categoryName,
    required this.title,
    required this.baselineAmount,
    required this.targetSpendingAmount,
    required this.targetSavingAmount,
    this.targetAmount,
    required this.currentAmount,
    this.monthlyContribution,
    required this.startDate,
    required this.endDate,
    required this.status,
    this.strategy,
    required this.createdBy,
  });

  final String id;
  final String userId;
  final String goalType; // expense_reduction | accumulation
  final String? categoryId;
  final String categoryName;
  final String title;
  final String baselineAmount;
  final String targetSpendingAmount;
  final String targetSavingAmount;
  final String? targetAmount;
  final String currentAmount;
  final String? monthlyContribution;
  final String startDate;
  final String endDate;
  final String status; // active | completed | paused
  final Map<String, dynamic>? strategy;
  final String createdBy; // manual | agent

  bool get isAccumulation => goalType == 'accumulation';
  bool get isActive => status == 'active';
  bool get isPaused => status == 'paused';
  bool get isCompleted => status == 'completed';

  double get accumulationFraction {
    if (!isAccumulation) return 0;
    final target = _doubleOrNull(targetAmount) ?? 0;
    if (target <= 0) return 0;
    final start = _doubleOrNull(strategy?['starting_amount']) ?? 0;
    final current = _doubleOrNull(currentAmount) ?? 0;
    final span = target - start;
    if (span <= 0) return current >= target ? 1 : 0;
    return ((current - start) / span).clamp(0.0, 1.0);
  }

  factory SavingGoal.fromJson(Map<String, dynamic> json) => SavingGoal(
        id: json['id'] as String? ?? '',
        userId: json['user_id'] as String? ?? '',
        goalType: json['goal_type'] as String? ?? 'expense_reduction',
        categoryId: _strOrNull(json['category_id']),
        categoryName: json['category_name'] as String? ?? '',
        title: json['title'] as String? ?? '',
        baselineAmount: json['baseline_amount'] as String? ?? '0',
        targetSpendingAmount: json['target_spending_amount'] as String? ?? '0',
        targetSavingAmount: json['target_saving_amount'] as String? ?? '0',
        targetAmount: _strOrNull(json['target_amount']),
        currentAmount: json['current_amount'] as String? ?? '0',
        monthlyContribution: _strOrNull(json['monthly_contribution']),
        startDate: json['start_date'] as String? ?? '',
        endDate: json['end_date'] as String? ?? '',
        status: json['status'] as String? ?? 'active',
        strategy: json['strategy'] is Map ? _map(json['strategy']) : null,
        createdBy: json['created_by'] as String? ?? 'manual',
      );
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

  final SavingGoal goal;
  final String actualSpending;
  final String savedAmount;
  final String remainingLimit;
  final String remainingAmount;
  final String progressPercent;
  final String expectedSpendingToDate;
  final String statusLabel; // on_track | at_risk | over_limit | completed
  final List<String> tactics;

  factory SavingGoalProgress.fromJson(Map<String, dynamic> json) =>
      SavingGoalProgress(
        goal: SavingGoal.fromJson(_map(json['goal'])),
        actualSpending: json['actual_spending'] as String? ?? '0',
        savedAmount: json['saved_amount'] as String? ?? '0',
        remainingLimit: json['remaining_limit'] as String? ?? '0',
        remainingAmount: json['remaining_amount'] as String? ?? '0',
        progressPercent: json['progress_percent'] as String? ?? '0',
        expectedSpendingToDate: json['expected_spending_to_date'] as String? ?? '0',
        statusLabel: json['status_label'] as String? ?? 'on_track',
        tactics: json['tactics'] is List
            ? (json['tactics'] as List).map((e) => '$e').toList()
            : const [],
      );
}

// ---------------------------------------------------------------------------
// Subscriptions (recurring records)
// ---------------------------------------------------------------------------

class Subscription {
  const Subscription({
    required this.id,
    required this.userId,
    required this.name,
    this.merchant,
    required this.amount,
    required this.type,
    required this.billingCycle,
    required this.recurrenceInterval,
    required this.recurrenceUnit,
    required this.recurrenceLabel,
    this.nextBillingDate,
    this.categoryId,
    required this.isActive,
    required this.detectedFromTransactions,
    this.usageScore,
    required this.monthlyEquivalent,
  });

  final String id;
  final String userId;
  final String name;
  final String? merchant;
  final String amount;
  final String type; // income | expense
  final String billingCycle; // weekly | monthly | yearly | custom
  final int recurrenceInterval;
  final String recurrenceUnit; // day | week | month | year
  final String recurrenceLabel;
  final String? nextBillingDate;
  final String? categoryId;
  final bool isActive;
  final bool detectedFromTransactions;
  final String? usageScore;
  final String monthlyEquivalent;

  bool get isExpense => type == 'expense';

  factory Subscription.fromJson(Map<String, dynamic> json) => Subscription(
        id: json['id'] as String? ?? '',
        userId: json['user_id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        merchant: _strOrNull(json['merchant']),
        amount: json['amount'] as String? ?? '0',
        type: json['type'] as String? ?? 'expense',
        billingCycle: json['billing_cycle'] as String? ?? 'monthly',
        recurrenceInterval: json['recurrence_interval'] is num
            ? (json['recurrence_interval'] as num).toInt()
            : 1,
        recurrenceUnit: json['recurrence_unit'] as String? ?? 'month',
        recurrenceLabel: json['recurrence_label'] as String? ?? '',
        nextBillingDate: _strOrNull(json['next_billing_date']),
        categoryId: _strOrNull(json['category_id']),
        isActive: json['is_active'] as bool? ?? true,
        detectedFromTransactions:
            json['detected_from_transactions'] as bool? ?? false,
        usageScore: _strOrNull(json['usage_score']),
        monthlyEquivalent: json['monthly_equivalent'] as String? ?? '0',
      );
}

// ---------------------------------------------------------------------------
// Insights
// ---------------------------------------------------------------------------

class ProactiveInsight {
  const ProactiveInsight({
    required this.id,
    required this.userId,
    required this.insightType,
    required this.title,
    required this.content,
    required this.severity,
    this.actionLabel,
    required this.isDismissed,
    this.createdAt,
  });

  final String id;
  final String userId;
  final String insightType;
  final String title;
  final String content;
  final String severity; // info | warning | critical
  final String? actionLabel;
  final bool isDismissed;
  final String? createdAt;

  factory ProactiveInsight.fromJson(Map<String, dynamic> json) =>
      ProactiveInsight(
        id: json['id'] as String? ?? '',
        userId: json['user_id'] as String? ?? '',
        insightType: json['insight_type'] as String? ?? '',
        title: json['title'] as String? ?? '',
        content: json['content'] as String? ?? '',
        severity: json['severity'] as String? ?? 'info',
        actionLabel: _strOrNull(json['action_label']),
        isDismissed: json['is_dismissed'] as bool? ?? false,
        createdAt: _strOrNull(json['created_at']),
      );
}

// ---------------------------------------------------------------------------
// Family
// ---------------------------------------------------------------------------

class FamilyMember extends AuthUser {
  const FamilyMember({
    required super.id,
    required super.email,
    required super.name,
    required super.role,
    super.parentId,
    super.familyId,
    super.birthDate,
    super.age,
    super.ageStatus,
    required super.financeLevel,
    required super.isDemo,
    this.createdAt,
  });

  final String? createdAt;

  factory FamilyMember.fromJson(Map<String, dynamic> json) => FamilyMember(
        id: json['id'] as String? ?? '',
        email: json['email'] as String? ?? '',
        name: json['name'] as String? ?? '',
        role: json['role'] as String? ?? 'child',
        parentId: _strOrNull(json['parent_id']),
        familyId: _strOrNull(json['family_id']),
        birthDate: _strOrNull(json['birth_date']),
        age: json['age'] is num ? (json['age'] as num).toInt() : null,
        ageStatus: _strOrNull(json['age_status']),
        financeLevel: json['finance_level'] as String? ?? 'beginner',
        isDemo: json['is_demo'] as bool? ?? false,
        createdAt: _strOrNull(json['created_at']),
      );
}

class MemberCategoryBreakdown {
  const MemberCategoryBreakdown({
    this.categoryId,
    required this.categoryName,
    required this.amount,
    required this.sharePercent,
  });

  final String? categoryId;
  final String categoryName;
  final String amount;
  final String sharePercent;

  factory MemberCategoryBreakdown.fromJson(Map<String, dynamic> json) =>
      MemberCategoryBreakdown(
        categoryId: _strOrNull(json['category_id']),
        categoryName: json['category_name'] as String? ?? 'Diğer',
        amount: json['amount'] as String? ?? '0',
        sharePercent: json['share_percent'] as String? ?? '0',
      );
}

class FamilyMemberFinance {
  const FamilyMemberFinance({
    required this.userId,
    required this.name,
    required this.role,
    this.birthDate,
    this.age,
    this.ageStatus,
    required this.income,
    required this.expense,
    required this.balance,
    required this.expenseSharePercent,
    required this.recurringMonthly,
    required this.recurringCount,
    required this.transactionCount,
    required this.receiptTransactionCount,
    this.latestTransactionAt,
    this.latestTransactionMerchant,
    this.latestTransactionAmount,
    this.latestTransactionType,
    required this.categoryBreakdown,
  });

  final String userId;
  final String name;
  final String role;
  final String? birthDate;
  final int? age;
  final String? ageStatus;
  final String income;
  final String expense;
  final String balance;
  final String expenseSharePercent;
  final String recurringMonthly;
  final int recurringCount;
  final int transactionCount;
  final int receiptTransactionCount;
  final String? latestTransactionAt;
  final String? latestTransactionMerchant;
  final String? latestTransactionAmount;
  final String? latestTransactionType;
  final List<MemberCategoryBreakdown> categoryBreakdown;

  factory FamilyMemberFinance.fromJson(Map<String, dynamic> json) =>
      FamilyMemberFinance(
        userId: json['user_id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        role: json['role'] as String? ?? 'child',
        birthDate: _strOrNull(json['birth_date']),
        age: json['age'] is num ? (json['age'] as num).toInt() : null,
        ageStatus: _strOrNull(json['age_status']),
        income: json['income'] as String? ?? '0',
        expense: json['expense'] as String? ?? '0',
        balance: json['balance'] as String? ?? '0',
        expenseSharePercent: json['expense_share_percent'] as String? ?? '0',
        recurringMonthly: json['recurring_monthly'] as String? ?? '0',
        recurringCount: json['recurring_count'] is num
            ? (json['recurring_count'] as num).toInt()
            : 0,
        transactionCount: json['transaction_count'] is num
            ? (json['transaction_count'] as num).toInt()
            : 0,
        receiptTransactionCount: json['receipt_transaction_count'] is num
            ? (json['receipt_transaction_count'] as num).toInt()
            : 0,
        latestTransactionAt: _strOrNull(json['latest_transaction_at']),
        latestTransactionMerchant:
            _strOrNull(json['latest_transaction_merchant']),
        latestTransactionAmount: _strOrNull(json['latest_transaction_amount']),
        latestTransactionType: _strOrNull(json['latest_transaction_type']),
        categoryBreakdown: _mapList(json['category_breakdown'])
            .map(MemberCategoryBreakdown.fromJson)
            .toList(),
      );
}

class FamilyOverview {
  const FamilyOverview({
    required this.periodStart,
    required this.periodEnd,
    required this.totalIncome,
    required this.totalExpense,
    required this.totalBalance,
    required this.totalRecurringMonthly,
    required this.members,
  });

  final String periodStart;
  final String periodEnd;
  final String totalIncome;
  final String totalExpense;
  final String totalBalance;
  final String totalRecurringMonthly;
  final List<FamilyMemberFinance> members;

  factory FamilyOverview.fromJson(Map<String, dynamic> json) => FamilyOverview(
        periodStart: json['period_start'] as String? ?? '',
        periodEnd: json['period_end'] as String? ?? '',
        totalIncome: json['total_income'] as String? ?? '0',
        totalExpense: json['total_expense'] as String? ?? '0',
        totalBalance: json['total_balance'] as String? ?? '0',
        totalRecurringMonthly:
            json['total_recurring_monthly'] as String? ?? '0',
        members: _mapList(json['members'])
            .map(FamilyMemberFinance.fromJson)
            .toList(),
      );
}

// ---------------------------------------------------------------------------
// Conversations & chat
// ---------------------------------------------------------------------------

class ConversationListItem {
  const ConversationListItem({
    required this.id,
    this.startedAt,
    this.lastMessageAt,
    required this.messageCount,
    this.preview,
  });

  final String id;
  final String? startedAt;
  final String? lastMessageAt;
  final int messageCount;
  final String? preview;

  factory ConversationListItem.fromJson(Map<String, dynamic> json) =>
      ConversationListItem(
        id: json['id'] as String? ?? '',
        startedAt: _strOrNull(json['started_at']),
        lastMessageAt: _strOrNull(json['last_message_at']),
        messageCount: json['message_count'] is num
            ? (json['message_count'] as num).toInt()
            : 0,
        preview: _strOrNull(json['preview']),
      );
}

class ConversationAttachment {
  const ConversationAttachment._({
    required this.type,
    this.chart,
    this.imageUrl,
    this.altText,
    this.reportId,
    this.downloadUrl,
    this.filename,
    this.title,
    this.format,
  });

  final String type; // chart | image | report
  final Map<String, dynamic>? chart;
  final String? imageUrl;
  final String? altText;
  final String? reportId;
  final String? downloadUrl;
  final String? filename;
  final String? title;
  final String? format;

  factory ConversationAttachment.fromJson(Map<String, dynamic> json) =>
      ConversationAttachment._(
        type: json['type'] as String? ?? 'image',
        chart: json['chart'] is Map ? _map(json['chart']) : null,
        imageUrl: _strOrNull(json['image_url']),
        altText: _strOrNull(json['alt_text']),
        reportId: _strOrNull(json['report_id']),
        downloadUrl: _strOrNull(json['download_url']),
        filename: _strOrNull(json['filename']),
        title: _strOrNull(json['title']),
        format: _strOrNull(json['format']),
      );
}

class ConversationMessage {
  const ConversationMessage({
    required this.id,
    required this.role,
    required this.content,
    this.toolName,
    this.createdAt,
    required this.attachments,
  });

  final String id;
  final String role; // user | assistant | tool
  final String content;
  final String? toolName;
  final String? createdAt;
  final List<ConversationAttachment> attachments;

  factory ConversationMessage.fromJson(Map<String, dynamic> json) =>
      ConversationMessage(
        id: json['id'] as String? ?? '',
        role: json['role'] as String? ?? 'user',
        content: json['content'] as String? ?? '',
        toolName: _strOrNull(json['tool_name']),
        createdAt: _strOrNull(json['created_at']),
        attachments: _mapList(json['attachments'])
            .map(ConversationAttachment.fromJson)
            .toList(),
      );
}

class ConversationMessages {
  const ConversationMessages({
    required this.conversationId,
    this.startedAt,
    required this.messageCount,
    required this.messages,
  });

  final String conversationId;
  final String? startedAt;
  final int messageCount;
  final List<ConversationMessage> messages;

  factory ConversationMessages.fromJson(Map<String, dynamic> json) =>
      ConversationMessages(
        conversationId: json['conversation_id'] as String? ?? '',
        startedAt: _strOrNull(json['started_at']),
        messageCount: json['message_count'] is num
            ? (json['message_count'] as num).toInt()
            : 0,
        messages: _mapList(json['messages'])
            .map(ConversationMessage.fromJson)
            .toList(),
      );
}

// ---------------------------------------------------------------------------
// Memory & misc
// ---------------------------------------------------------------------------

class MemoryEntry {
  const MemoryEntry({
    required this.key,
    required this.value,
    this.createdAt,
    this.updatedAt,
  });

  final String key;
  final Map<String, dynamic> value;
  final String? createdAt;
  final String? updatedAt;

  String get displayValue {
    final raw = value['value'] ?? value['text'] ?? value['note'];
    if (raw != null) return '$raw';
    return value.entries.map((e) => '${e.key}: ${e.value}').join(', ');
  }

  factory MemoryEntry.fromJson(Map<String, dynamic> json) => MemoryEntry(
        key: json['key'] as String? ?? '',
        value: _map(json['value']),
        createdAt: _strOrNull(json['created_at']),
        updatedAt: _strOrNull(json['updated_at']),
      );
}

class VoiceSessionResponse {
  const VoiceSessionResponse({
    required this.provider,
    required this.mode,
    this.model,
    this.voiceName,
    this.ephemeralToken,
    this.expiresAt,
  });

  final String provider; // gemini | openrouter
  final String mode; // realtime | cascade
  final String? model;
  final String? voiceName;
  final String? ephemeralToken;
  final String? expiresAt;

  factory VoiceSessionResponse.fromJson(Map<String, dynamic> json) =>
      VoiceSessionResponse(
        provider: json['provider'] as String? ?? 'openrouter',
        mode: json['mode'] as String? ?? 'cascade',
        model: _strOrNull(json['model']),
        voiceName: _strOrNull(json['voice_name']),
        ephemeralToken: _strOrNull(json['ephemeral_token']),
        expiresAt: _strOrNull(json['expires_at']),
      );
}
