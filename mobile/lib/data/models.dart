/// Data models mirroring `frontend/lib/types.ts` one-to-one.
///
/// All money fields stay as strings from the backend (NUMERIC(12,2));
/// UI converts via `core/format.dart` into integer kuruş when computing.
library;

class AuthUser {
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

  bool get isMinor => ageStatus == 'minor';

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
        id: json['id'] as String,
        email: json['email'] as String,
        name: json['name'] as String,
        role: json['role'] as String,
        parentId: json['parent_id'] as String?,
        familyId: json['family_id'] as String?,
        birthDate: json['birth_date'] as String?,
        age: json['age'] as int?,
        ageStatus: json['age_status'] as String?,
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
  final String accessToken;
  final String tokenType;
  final int expiresInDays;
  final AuthUser user;

  const TokenResponse({
    required this.accessToken,
    required this.tokenType,
    required this.expiresInDays,
    required this.user,
  });

  factory TokenResponse.fromJson(Map<String, dynamic> json) => TokenResponse(
        accessToken: json['access_token'] as String,
        tokenType: json['token_type'] as String? ?? 'bearer',
        expiresInDays: json['expires_in_days'] as int? ?? 7,
        user: AuthUser.fromJson(json['user'] as Map<String, dynamic>),
      );
}

class DemoAccount {
  final String email;
  final String password;
  final String name;
  final String role;
  final int? age;
  final String? ageStatus;
  final String financeLevel;
  final String? familyLabel;
  final String tagline;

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

  factory DemoAccount.fromJson(Map<String, dynamic> json) => DemoAccount(
        email: json['email'] as String,
        password: json['password'] as String,
        name: json['name'] as String,
        role: json['role'] as String,
        age: json['age'] as int?,
        ageStatus: json['age_status'] as String?,
        financeLevel: json['finance_level'] as String? ?? 'beginner',
        familyLabel: json['family_label'] as String?,
        tagline: json['tagline'] as String,
      );
}

class Category {
  final String id;
  final String? userId;
  final String name;
  final String? icon;
  final String? parentId;
  final String? budgetMonthly;

  const Category({
    required this.id,
    this.userId,
    required this.name,
    this.icon,
    this.parentId,
    this.budgetMonthly,
  });

  factory Category.fromJson(Map<String, dynamic> json) => Category(
        id: json['id'] as String,
        userId: json['user_id'] as String?,
        name: json['name'] as String,
        icon: json['icon'] as String?,
        parentId: json['parent_id'] as String?,
        budgetMonthly: json['budget_monthly'] as String?,
      );
}

class Transaction {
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

  factory Transaction.fromJson(Map<String, dynamic> json) => Transaction(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        amount: json['amount'] as String,
        type: json['type'] as String,
        categoryId: json['category_id'] as String?,
        subscriptionId: json['subscription_id'] as String?,
        description: json['description'] as String?,
        merchant: json['merchant'] as String?,
        occurredAt: json['occurred_at'] as String,
        source: json['source'] as String? ?? 'manual',
        receiptImageUrl: json['receipt_image_url'] as String?,
      );
}

class ReceiptItem {
  final String name;
  final String? quantity;
  final String? amount;

  const ReceiptItem({required this.name, this.quantity, this.amount});

  factory ReceiptItem.fromJson(Map<String, dynamic> json) => ReceiptItem(
        name: json['name'] as String? ?? '',
        quantity: json['quantity'] as String?,
        amount: json['amount'] as String?,
      );
}

class ReceiptCandidate {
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

  factory ReceiptCandidate.fromJson(Map<String, dynamic> json) =>
      ReceiptCandidate(
        merchant: json['merchant'] as String?,
        amount: json['amount'] as String,
        occurredAt: json['occurred_at'] as String,
        categoryId: json['category_id'] as String?,
        categoryName: json['category_name'] as String?,
        description: json['description'] as String? ?? '',
        receiptImageUrl: json['receipt_image_url'] as String? ?? '',
        rawOcrData:
            (json['raw_ocr_data'] as Map<String, dynamic>?) ?? const {},
        items: ((json['items'] as List<dynamic>?) ?? const [])
            .map((e) => ReceiptItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        confidence: json['confidence'] as String? ?? '',
      );
}

class TransactionCategoryTotal {
  final String? categoryId;
  final String categoryName;
  final String amount;
  final String percentage;

  const TransactionCategoryTotal({
    this.categoryId,
    required this.categoryName,
    required this.amount,
    required this.percentage,
  });

  factory TransactionCategoryTotal.fromJson(Map<String, dynamic> json) =>
      TransactionCategoryTotal(
        categoryId: json['category_id'] as String?,
        categoryName: json['category_name'] as String,
        amount: json['amount'] as String,
        percentage: json['percentage'] as String,
      );
}

class TransactionRiskyCategory {
  final String slug;
  final String label;
  final String categoryName;
  final String budget;
  final String spent;
  final String remaining;
  final String usedPercent;

  const TransactionRiskyCategory({
    required this.slug,
    required this.label,
    required this.categoryName,
    required this.budget,
    required this.spent,
    required this.remaining,
    required this.usedPercent,
  });

  factory TransactionRiskyCategory.fromJson(Map<String, dynamic> json) =>
      TransactionRiskyCategory(
        slug: json['slug'] as String,
        label: json['label'] as String,
        categoryName: json['category_name'] as String,
        budget: json['budget'] as String,
        spent: json['spent'] as String,
        remaining: json['remaining'] as String,
        usedPercent: json['used_percent'] as String,
      );
}

class TransactionBudgetEnvelope {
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

  const TransactionBudgetEnvelope({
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

  factory TransactionBudgetEnvelope.fromJson(Map<String, dynamic> json) =>
      TransactionBudgetEnvelope(
        slug: json['slug'] as String,
        label: json['label'] as String,
        categoryName: json['category_name'] as String,
        budget: json['budget'] as String,
        spent: json['spent'] as String,
        remaining: json['remaining'] as String,
        daysLeftInMonth: json['days_left_in_month'] as int? ?? 0,
        safeDailyAmount: json['safe_daily_amount'] as String,
        usedPercent: json['used_percent'] as String?,
        status: json['status'] as String? ?? 'safe',
        isSavingsGoal: json['is_savings_goal'] as bool? ?? false,
        isCustom: json['is_custom'] as bool? ?? false,
      );
}

class TransactionSummary {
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

  factory TransactionSummary.fromJson(Map<String, dynamic> json) =>
      TransactionSummary(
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
            .map((e) =>
                TransactionCategoryTotal.fromJson(e as Map<String, dynamic>))
            .toList(),
        budgetedMonth: json['budgeted_month'] as String,
        spentMonth: json['spent_month'] as String,
        remainingBudget: json['remaining_budget'] as String,
        riskyCategory: json['risky_category'] == null
            ? null
            : TransactionRiskyCategory.fromJson(
                json['risky_category'] as Map<String, dynamic>),
        envelopes: ((json['envelopes'] as List<dynamic>?) ?? const [])
            .map((e) => TransactionBudgetEnvelope.fromJson(
                e as Map<String, dynamic>))
            .toList(),
      );
}

class SavingGoal {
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

  factory SavingGoal.fromJson(Map<String, dynamic> json) => SavingGoal(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        goalType: json['goal_type'] as String? ?? 'expense_reduction',
        categoryId: json['category_id'] as String?,
        categoryName: json['category_name'] as String? ?? '',
        title: json['title'] as String,
        baselineAmount: json['baseline_amount'] as String,
        targetSpendingAmount: json['target_spending_amount'] as String,
        targetSavingAmount: json['target_saving_amount'] as String,
        targetAmount: json['target_amount'] as String?,
        currentAmount: json['current_amount'] as String,
        monthlyContribution: json['monthly_contribution'] as String?,
        startDate: json['start_date'] as String,
        endDate: json['end_date'] as String,
        status: json['status'] as String? ?? 'active',
        strategy: json['strategy'] as Map<String, dynamic>?,
        createdBy: json['created_by'] as String? ?? 'manual',
      );
}

class SavingGoalProgress {
  final SavingGoal goal;
  final String actualSpending;
  final String savedAmount;
  final String remainingLimit;
  final String remainingAmount;
  final String progressPercent;
  final String expectedSpendingToDate;
  final String statusLabel; // on_track | at_risk | over_limit | completed
  final List<String> tactics;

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

  factory SavingGoalProgress.fromJson(Map<String, dynamic> json) =>
      SavingGoalProgress(
        goal: SavingGoal.fromJson(json['goal'] as Map<String, dynamic>),
        actualSpending: json['actual_spending'] as String,
        savedAmount: json['saved_amount'] as String,
        remainingLimit: json['remaining_limit'] as String,
        remainingAmount: json['remaining_amount'] as String,
        progressPercent: json['progress_percent'] as String,
        expectedSpendingToDate: json['expected_spending_to_date'] as String,
        statusLabel: json['status_label'] as String? ?? 'on_track',
        tactics: ((json['tactics'] as List<dynamic>?) ?? const [])
            .map((e) => e as String)
            .toList(),
      );
}

class Subscription {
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

  factory Subscription.fromJson(Map<String, dynamic> json) => Subscription(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        name: json['name'] as String,
        merchant: json['merchant'] as String?,
        amount: json['amount'] as String,
        type: json['type'] as String? ?? 'expense',
        billingCycle: json['billing_cycle'] as String,
        recurrenceInterval: json['recurrence_interval'] as int? ?? 1,
        recurrenceUnit: json['recurrence_unit'] as String? ?? 'month',
        recurrenceLabel: json['recurrence_label'] as String? ?? '',
        nextBillingDate: json['next_billing_date'] as String?,
        categoryId: json['category_id'] as String?,
        isActive: json['is_active'] as bool? ?? true,
        detectedFromTransactions:
            json['detected_from_transactions'] as bool? ?? false,
        usageScore: json['usage_score'] as String?,
        monthlyEquivalent: json['monthly_equivalent'] as String? ?? '0',
      );
}

class ChatChartPoint {
  final String label;
  final double value;
  final String valueFormatted;
  final String? series;

  const ChatChartPoint({
    required this.label,
    required this.value,
    required this.valueFormatted,
    this.series,
  });

  factory ChatChartPoint.fromJson(Map<String, dynamic> json) =>
      ChatChartPoint(
        label: json['label'] as String? ?? '',
        value: (json['value'] as num?)?.toDouble() ?? 0,
        valueFormatted: json['value_formatted'] as String? ?? '',
        series: json['series'] as String?,
      );
}

class ChatChartSpec {
  final String type; // bar | pie | monthly
  final String title;
  final String? subtitle;
  final List<ChatChartPoint> data;
  final String? valueLabel;
  final String? currency;

  const ChatChartSpec({
    required this.type,
    required this.title,
    this.subtitle,
    required this.data,
    this.valueLabel,
    this.currency,
  });

  factory ChatChartSpec.fromJson(Map<String, dynamic> json) => ChatChartSpec(
        type: json['type'] as String? ?? 'bar',
        title: json['title'] as String? ?? '',
        subtitle: json['subtitle'] as String?,
        data: ((json['data'] as List<dynamic>?) ?? const [])
            .map((e) => ChatChartPoint.fromJson(e as Map<String, dynamic>))
            .toList(),
        valueLabel: json['value_label'] as String?,
        currency: json['currency'] as String?,
      );
}

class FamilyMemberCategoryBreakdown {
  final String? categoryId;
  final String categoryName;
  final String amount;
  final String sharePercent;

  const FamilyMemberCategoryBreakdown({
    this.categoryId,
    required this.categoryName,
    required this.amount,
    required this.sharePercent,
  });

  factory FamilyMemberCategoryBreakdown.fromJson(Map<String, dynamic> json) =>
      FamilyMemberCategoryBreakdown(
        categoryId: json['category_id'] as String?,
        categoryName: json['category_name'] as String,
        amount: json['amount'] as String,
        sharePercent: json['share_percent'] as String,
      );
}

class FamilyMemberFinance {
  final String userId;
  final String name;
  final String role; // parent | child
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
  final List<FamilyMemberCategoryBreakdown> categoryBreakdown;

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

  factory FamilyMemberFinance.fromJson(Map<String, dynamic> json) =>
      FamilyMemberFinance(
        userId: json['user_id'] as String,
        name: json['name'] as String,
        role: json['role'] as String,
        birthDate: json['birth_date'] as String?,
        age: json['age'] as int?,
        ageStatus: json['age_status'] as String?,
        income: json['income'] as String,
        expense: json['expense'] as String,
        balance: json['balance'] as String,
        expenseSharePercent: json['expense_share_percent'] as String,
        recurringMonthly: json['recurring_monthly'] as String,
        recurringCount: json['recurring_count'] as int? ?? 0,
        transactionCount: json['transaction_count'] as int? ?? 0,
        receiptTransactionCount: json['receipt_transaction_count'] as int? ?? 0,
        latestTransactionAt: json['latest_transaction_at'] as String?,
        latestTransactionMerchant:
            json['latest_transaction_merchant'] as String?,
        latestTransactionAmount: json['latest_transaction_amount'] as String?,
        latestTransactionType: json['latest_transaction_type'] as String?,
        categoryBreakdown:
            ((json['category_breakdown'] as List<dynamic>?) ?? const [])
                .map((e) => FamilyMemberCategoryBreakdown.fromJson(
                    e as Map<String, dynamic>))
                .toList(),
      );
}

class FamilyOverview {
  final String periodStart;
  final String periodEnd;
  final String totalIncome;
  final String totalExpense;
  final String totalBalance;
  final String totalRecurringMonthly;
  final List<FamilyMemberFinance> members;

  const FamilyOverview({
    required this.periodStart,
    required this.periodEnd,
    required this.totalIncome,
    required this.totalExpense,
    required this.totalBalance,
    required this.totalRecurringMonthly,
    required this.members,
  });

  factory FamilyOverview.fromJson(Map<String, dynamic> json) =>
      FamilyOverview(
        periodStart: json['period_start'] as String,
        periodEnd: json['period_end'] as String,
        totalIncome: json['total_income'] as String,
        totalExpense: json['total_expense'] as String,
        totalBalance: json['total_balance'] as String,
        totalRecurringMonthly: json['total_recurring_monthly'] as String,
        members: ((json['members'] as List<dynamic>?) ?? const [])
            .map((e) => FamilyMemberFinance.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class FamilyMember {
  final AuthUser user;
  final String createdAt;
  final String updatedAt;

  const FamilyMember({required this.user, required this.createdAt, required this.updatedAt});

  factory FamilyMember.fromJson(Map<String, dynamic> json) => FamilyMember(
        user: AuthUser.fromJson(json),
        createdAt: json['created_at'] as String? ?? '',
        updatedAt: json['updated_at'] as String? ?? '',
      );
}

class ProactiveInsight {
  final String id;
  final String userId;
  final String insightType;
  final String title;
  final String content;
  final String severity; // info | warning | critical
  final String? actionLabel;
  final bool isDismissed;
  final String createdAt;
  final String updatedAt;

  const ProactiveInsight({
    required this.id,
    required this.userId,
    required this.insightType,
    required this.title,
    required this.content,
    required this.severity,
    this.actionLabel,
    required this.isDismissed,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ProactiveInsight.fromJson(Map<String, dynamic> json) =>
      ProactiveInsight(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        insightType: json['insight_type'] as String,
        title: json['title'] as String,
        content: json['content'] as String,
        severity: json['severity'] as String? ?? 'info',
        actionLabel: json['action_label'] as String?,
        isDismissed: json['is_dismissed'] as bool? ?? false,
        createdAt: json['created_at'] as String? ?? '',
        updatedAt: json['updated_at'] as String? ?? '',
      );
}

class ConversationListItem {
  final String id;
  final String startedAt;
  final String? lastMessageAt;
  final int messageCount;
  final String? preview;

  const ConversationListItem({
    required this.id,
    required this.startedAt,
    this.lastMessageAt,
    required this.messageCount,
    this.preview,
  });

  factory ConversationListItem.fromJson(Map<String, dynamic> json) =>
      ConversationListItem(
        id: json['id'] as String,
        startedAt: json['started_at'] as String,
        lastMessageAt: json['last_message_at'] as String?,
        messageCount: json['message_count'] as int? ?? 0,
        preview: json['preview'] as String?,
      );
}

class ConversationAttachment {
  final String type; // chart | image | report
  final ChatChartSpec? chart;
  final String? imageUrl;
  final String? altText;
  final String? reportId;
  final String? downloadUrl;
  final String? filename;
  final String? title;
  final String? format;

  const ConversationAttachment({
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

  factory ConversationAttachment.fromJson(Map<String, dynamic> json) {
    final type = json['type'] as String? ?? 'chart';
    return ConversationAttachment(
      type: type,
      chart: json['chart'] == null
          ? null
          : ChatChartSpec.fromJson(json['chart'] as Map<String, dynamic>),
      imageUrl: json['image_url'] as String?,
      altText: json['alt_text'] as String?,
      reportId: json['report_id'] as String?,
      downloadUrl: json['download_url'] as String?,
      filename: json['filename'] as String?,
      title: json['title'] as String?,
      format: json['format'] as String?,
    );
  }
}

class ConversationMessage {
  final String id;
  final String role; // user | assistant | tool
  final String content;
  final String? toolName;
  final String createdAt;
  final List<ConversationAttachment> attachments;

  const ConversationMessage({
    required this.id,
    required this.role,
    required this.content,
    this.toolName,
    required this.createdAt,
    required this.attachments,
  });

  factory ConversationMessage.fromJson(Map<String, dynamic> json) =>
      ConversationMessage(
        id: json['id'] as String,
        role: json['role'] as String,
        content: json['content'] as String? ?? '',
        toolName: json['tool_name'] as String?,
        createdAt: json['created_at'] as String? ?? '',
        attachments:
            ((json['attachments'] as List<dynamic>?) ?? const [])
                .map((e) => ConversationAttachment.fromJson(
                    e as Map<String, dynamic>))
                .toList(),
      );
}

class ConversationMessages {
  final String conversationId;
  final String startedAt;
  final int messageCount;
  final List<ConversationMessage> messages;

  const ConversationMessages({
    required this.conversationId,
    required this.startedAt,
    required this.messageCount,
    required this.messages,
  });

  factory ConversationMessages.fromJson(Map<String, dynamic> json) =>
      ConversationMessages(
        conversationId: json['conversation_id'] as String,
        startedAt: json['started_at'] as String,
        messageCount: json['message_count'] as int? ?? 0,
        messages: ((json['messages'] as List<dynamic>?) ?? const [])
            .map((e) => ConversationMessage.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class MemoryEntry {
  final String key;
  final Map<String, dynamic> value;
  final String createdAt;
  final String updatedAt;

  const MemoryEntry({
    required this.key,
    required this.value,
    required this.createdAt,
    required this.updatedAt,
  });

  factory MemoryEntry.fromJson(Map<String, dynamic> json) => MemoryEntry(
        key: json['key'] as String,
        value: (json['value'] as Map<String, dynamic>?) ?? const {},
        createdAt: json['created_at'] as String? ?? '',
        updatedAt: json['updated_at'] as String? ?? '',
      );
}

class VoiceSessionResponse {
  final String provider; // gemini | openrouter
  final String mode; // realtime | cascade
  final String? model;
  final String? voiceName;
  final String? ephemeralToken;
  final String? expiresAt;

  const VoiceSessionResponse({
    required this.provider,
    required this.mode,
    this.model,
    this.voiceName,
    this.ephemeralToken,
    this.expiresAt,
  });

  factory VoiceSessionResponse.fromJson(Map<String, dynamic> json) =>
      VoiceSessionResponse(
        provider: json['provider'] as String? ?? 'gemini',
        mode: json['mode'] as String? ?? 'cascade',
        model: json['model'] as String?,
        voiceName: json['voice_name'] as String?,
        ephemeralToken: json['ephemeral_token'] as String?,
        expiresAt: json['expires_at'] as String?,
      );
}

class SttResponse {
  final String text;

  const SttResponse({required this.text});

  factory SttResponse.fromJson(Map<String, dynamic> json) =>
      SttResponse(text: json['text'] as String? ?? '');
}
