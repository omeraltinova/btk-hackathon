// API data models. Mirrors `frontend/lib/types.ts` one-to-one.
//
// Money arrives as decimal strings / JSON numbers; keep them as [String]
// (never parse to double) and format with `core/formatters.dart`.

// --- Auth -----------------------------------------------------------------

class AuthUser {
  AuthUser({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    required this.parentId,
    required this.familyId,
    required this.birthDate,
    required this.age,
    required this.ageStatus,
    required this.financeLevel,
    required this.isDemo,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
        id: json['id'] as String,
        email: json['email'] as String,
        name: json['name'] as String,
        role: json['role'] as String,
        parentId: json['parent_id'] as String?,
        familyId: json['family_id'] as String?,
        birthDate: json['birth_date'] as String?,
        age: (json['age'] as num?)?.toInt(),
        ageStatus: json['age_status'] as String?,
        financeLevel: json['finance_level'] as String,
        isDemo: json['is_demo'] as bool? ?? false,
      );

  final String id;
  final String email;
  final String name;
  final String role; // parent | child | individual
  final String? parentId;
  final String? familyId;
  final String? birthDate;
  final int? age;
  final String? ageStatus; // minor | adult
  final String financeLevel;
  final bool isDemo;

  bool get isKid => ageStatus == 'minor';
  bool get isParent => role == 'parent';
  bool get isIndividual => role == 'individual';
}

class TokenResponse {
  TokenResponse({
    required this.accessToken,
    required this.expiresInDays,
    required this.user,
  });

  factory TokenResponse.fromJson(Map<String, dynamic> json) => TokenResponse(
        accessToken: json['access_token'] as String,
        expiresInDays: (json['expires_in_days'] as num).toInt(),
        user: AuthUser.fromJson(json['user'] as Map<String, dynamic>),
      );

  final String accessToken;
  final int expiresInDays;
  final AuthUser user;
}

class DemoAccount {
  DemoAccount({
    required this.email,
    required this.password,
    required this.name,
    required this.role,
    required this.tagline,
    required this.familyLabel,
  });

  factory DemoAccount.fromJson(Map<String, dynamic> json) => DemoAccount(
        email: json['email'] as String,
        password: json['password'] as String,
        name: json['name'] as String,
        role: json['role'] as String,
        tagline: json['tagline'] as String? ?? '',
        familyLabel: json['family_label'] as String?,
      );

  final String email;
  final String password;
  final String name;
  final String role;
  final String tagline;
  final String? familyLabel;
}

// --- Categories -----------------------------------------------------------

class Category {
  Category({
    required this.id,
    required this.userId,
    required this.name,
    required this.icon,
    required this.parentId,
    required this.budgetMonthly,
  });

  factory Category.fromJson(Map<String, dynamic> json) => Category(
        id: json['id'] as String,
        userId: json['user_id'] as String?,
        name: json['name'] as String,
        icon: json['icon'] as String?,
        parentId: json['parent_id'] as String?,
        budgetMonthly: _money(json['budget_monthly']),
      );

  final String id;
  final String? userId;
  final String name;
  final String? icon;
  final String? parentId;
  final String? budgetMonthly;
}

// --- Transactions ---------------------------------------------------------

class Transaction {
  Transaction({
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

  factory Transaction.fromJson(Map<String, dynamic> json) => Transaction(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        amount: _money(json['amount']) ?? '0',
        type: json['type'] as String,
        categoryId: json['category_id'] as String?,
        subscriptionId: json['subscription_id'] as String?,
        description: json['description'] as String?,
        merchant: json['merchant'] as String?,
        occurredAt: json['occurred_at'] as String,
        source: json['source'] as String,
        receiptImageUrl: json['receipt_image_url'] as String?,
      );

  final String id;
  final String userId;
  final String amount;
  final String type; // income | expense
  final String? categoryId;
  final String? subscriptionId;
  final String? description;
  final String? merchant;
  final String occurredAt;
  final String source;
  final String? receiptImageUrl;
}

class CategoryTotal {
  CategoryTotal({
    required this.categoryId,
    required this.categoryName,
    required this.amount,
    required this.percentage,
  });

  factory CategoryTotal.fromJson(Map<String, dynamic> json) => CategoryTotal(
        categoryId: json['category_id'] as String?,
        categoryName: json['category_name'] as String,
        amount: _money(json['amount']) ?? '0',
        percentage: _money(json['percentage']) ?? '0',
      );

  final String? categoryId;
  final String categoryName;
  final String amount;
  final String percentage;
}

class BudgetEnvelope {
  BudgetEnvelope({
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

  factory BudgetEnvelope.fromJson(Map<String, dynamic> json) => BudgetEnvelope(
        slug: json['slug'] as String,
        label: json['label'] as String,
        categoryName: json['category_name'] as String,
        budget: _money(json['budget']) ?? '0',
        spent: _money(json['spent']) ?? '0',
        remaining: _money(json['remaining']) ?? '0',
        daysLeftInMonth: (json['days_left_in_month'] as num?)?.toInt() ?? 0,
        safeDailyAmount: _money(json['safe_daily_amount']) ?? '0',
        usedPercent: _money(json['used_percent']),
        status: json['status'] as String,
        isSavingsGoal: json['is_savings_goal'] as bool? ?? false,
        isCustom: json['is_custom'] as bool? ?? false,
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
  final String status; // safe | watch | over
  final bool isSavingsGoal;
  final bool isCustom;
}

class TransactionSummary {
  TransactionSummary({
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
    required this.envelopes,
  });

  factory TransactionSummary.fromJson(Map<String, dynamic> json) =>
      TransactionSummary(
        periodStart: json['period_start'] as String,
        periodEnd: json['period_end'] as String,
        income: _money(json['income']) ?? '0',
        expense: _money(json['expense']) ?? '0',
        balance: _money(json['balance']) ?? '0',
        previousIncome: _money(json['previous_income']) ?? '0',
        previousExpense: _money(json['previous_expense']) ?? '0',
        incomeChangePercent: _money(json['income_change_percent']),
        expenseChangePercent: _money(json['expense_change_percent']),
        categoryTotals: ((json['category_totals'] as List?) ?? [])
            .map((e) => CategoryTotal.fromJson(e as Map<String, dynamic>))
            .toList(),
        budgetedMonth: _money(json['budgeted_month']) ?? '0',
        spentMonth: _money(json['spent_month']) ?? '0',
        remainingBudget: _money(json['remaining_budget']) ?? '0',
        envelopes: ((json['envelopes'] as List?) ?? [])
            .map((e) => BudgetEnvelope.fromJson(e as Map<String, dynamic>))
            .toList(),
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
  final List<CategoryTotal> categoryTotals;
  final String budgetedMonth;
  final String spentMonth;
  final String remainingBudget;
  final List<BudgetEnvelope> envelopes;
}

// --- Receipts -------------------------------------------------------------

class ReceiptItem {
  ReceiptItem({required this.name, required this.quantity, required this.amount});

  factory ReceiptItem.fromJson(Map<String, dynamic> json) => ReceiptItem(
        name: json['name'] as String,
        quantity: _money(json['quantity']),
        amount: _money(json['amount']),
      );

  final String name;
  final String? quantity;
  final String? amount;
}

class ReceiptCandidate {
  ReceiptCandidate({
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

  factory ReceiptCandidate.fromJson(Map<String, dynamic> json) =>
      ReceiptCandidate(
        merchant: json['merchant'] as String?,
        amount: _money(json['amount']) ?? '0',
        occurredAt: json['occurred_at'] as String,
        categoryId: json['category_id'] as String?,
        categoryName: json['category_name'] as String?,
        description: json['description'] as String? ?? '',
        receiptImageUrl: json['receipt_image_url'] as String,
        rawOcrData:
            (json['raw_ocr_data'] as Map?)?.cast<String, dynamic>() ?? {},
        items: ((json['items'] as List?) ?? [])
            .map((e) => ReceiptItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        confidence: _money(json['confidence']) ?? '0',
      );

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
}

// --- Saving goals ---------------------------------------------------------

class SavingGoal {
  SavingGoal({
    required this.id,
    required this.userId,
    required this.goalType,
    required this.categoryId,
    required this.categoryName,
    required this.title,
    required this.baselineAmount,
    required this.targetSpendingAmount,
    required this.targetSavingAmount,
    required this.targetAmount,
    required this.currentAmount,
    required this.monthlyContribution,
    required this.startDate,
    required this.endDate,
    required this.status,
    required this.strategy,
    required this.createdBy,
  });

  factory SavingGoal.fromJson(Map<String, dynamic> json) => SavingGoal(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        goalType: json['goal_type'] as String,
        categoryId: json['category_id'] as String?,
        categoryName: json['category_name'] as String,
        title: json['title'] as String,
        baselineAmount: _money(json['baseline_amount']) ?? '0',
        targetSpendingAmount: _money(json['target_spending_amount']) ?? '0',
        targetSavingAmount: _money(json['target_saving_amount']) ?? '0',
        targetAmount: _money(json['target_amount']),
        currentAmount: _money(json['current_amount']) ?? '0',
        monthlyContribution: _money(json['monthly_contribution']),
        startDate: json['start_date'] as String,
        endDate: json['end_date'] as String,
        status: json['status'] as String,
        strategy: (json['strategy'] as Map?)?.cast<String, dynamic>(),
        createdBy: json['created_by'] as String,
      );

  final String id;
  final String userId;
  final String goalType;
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
  final String status;
  final Map<String, dynamic>? strategy;
  final String createdBy;
}

class SavingGoalProgress {
  SavingGoalProgress({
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
        actualSpending: _money(json['actual_spending']) ?? '0',
        savedAmount: _money(json['saved_amount']) ?? '0',
        remainingLimit: _money(json['remaining_limit']) ?? '0',
        remainingAmount: _money(json['remaining_amount']) ?? '0',
        progressPercent: _money(json['progress_percent']) ?? '0',
        expectedSpendingToDate:
            _money(json['expected_spending_to_date']) ?? '0',
        statusLabel: json['status_label'] as String,
        tactics:
            ((json['tactics'] as List?) ?? []).map((e) => '$e').toList(),
      );

  final SavingGoal goal;
  final String actualSpending;
  final String savedAmount;
  final String remainingLimit;
  final String remainingAmount;
  final String progressPercent;
  final String expectedSpendingToDate;
  final String statusLabel;
  final List<String> tactics;
}

// --- Subscriptions --------------------------------------------------------

class Subscription {
  Subscription({
    required this.id,
    required this.userId,
    required this.name,
    required this.merchant,
    required this.amount,
    required this.type,
    required this.billingCycle,
    required this.recurrenceInterval,
    required this.recurrenceUnit,
    required this.recurrenceLabel,
    required this.nextBillingDate,
    required this.categoryId,
    required this.isActive,
    required this.detectedFromTransactions,
    required this.usageScore,
    required this.monthlyEquivalent,
  });

  factory Subscription.fromJson(Map<String, dynamic> json) => Subscription(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        name: json['name'] as String,
        merchant: json['merchant'] as String?,
        amount: _money(json['amount']) ?? '0',
        type: json['type'] as String,
        billingCycle: json['billing_cycle'] as String,
        recurrenceInterval:
            (json['recurrence_interval'] as num?)?.toInt() ?? 1,
        recurrenceUnit: json['recurrence_unit'] as String,
        recurrenceLabel: json['recurrence_label'] as String? ?? '',
        nextBillingDate: json['next_billing_date'] as String?,
        categoryId: json['category_id'] as String?,
        isActive: json['is_active'] as bool? ?? true,
        detectedFromTransactions:
            json['detected_from_transactions'] as bool? ?? false,
        usageScore: _money(json['usage_score']),
        monthlyEquivalent: _money(json['monthly_equivalent']) ?? '0',
      );

  final String id;
  final String userId;
  final String name;
  final String? merchant;
  final String amount;
  final String type;
  final String billingCycle;
  final int recurrenceInterval;
  final String recurrenceUnit;
  final String recurrenceLabel;
  final String? nextBillingDate;
  final String? categoryId;
  final bool isActive;
  final bool detectedFromTransactions;
  final String? usageScore;
  final String monthlyEquivalent;
}

// --- Chat -----------------------------------------------------------------

class ChatChartPoint {
  ChatChartPoint({
    required this.label,
    required this.value,
    required this.valueFormatted,
    required this.series,
  });

  factory ChatChartPoint.fromJson(Map<String, dynamic> json) => ChatChartPoint(
        label: json['label'] as String,
        value: (json['value'] as num?)?.toDouble() ?? 0,
        valueFormatted: json['value_formatted'] as String? ?? '',
        series: json['series'] as String?,
      );

  final String label;
  final double value;
  final String valueFormatted;
  final String? series;
}

class ChatChartSpec {
  ChatChartSpec({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.data,
    required this.valueLabel,
    required this.currency,
  });

  factory ChatChartSpec.fromJson(Map<String, dynamic> json) => ChatChartSpec(
        type: json['type'] as String,
        title: json['title'] as String,
        subtitle: json['subtitle'] as String?,
        data: ((json['data'] as List?) ?? [])
            .map((e) => ChatChartPoint.fromJson(e as Map<String, dynamic>))
            .toList(),
        valueLabel: json['value_label'] as String?,
        currency: json['currency'] as String?,
      );

  final String type; // bar | pie | monthly
  final String title;
  final String? subtitle;
  final List<ChatChartPoint> data;
  final String? valueLabel;
  final String? currency;
}

/// One SSE event from POST /api/chat/stream.
class ChatStreamEvent {
  ChatStreamEvent({
    required this.type,
    required this.conversationId,
    required this.raw,
  });

  factory ChatStreamEvent.fromJson(Map<String, dynamic> json) =>
      ChatStreamEvent(
        type: json['type'] as String,
        conversationId: json['conversation_id'] as String,
        raw: json,
      );

  final String type;
  final String conversationId;
  final Map<String, dynamic> raw;

  String get content => raw['content'] as String? ?? '';
  String get toolName => raw['tool_name'] as String? ?? '';
  Map<String, dynamic> get input =>
      (raw['input'] as Map?)?.cast<String, dynamic>() ?? {};
  Map<String, dynamic> get result =>
      (raw['result'] as Map?)?.cast<String, dynamic>() ?? {};
  String get approvalId => raw['approval_id'] as String? ?? '';
  String get actionLabel => raw['action_label'] as String? ?? '';
  String get summary => raw['summary'] as String? ?? '';
  List<String> get details =>
      ((raw['details'] as List?) ?? []).map((e) => '$e').toList();
  String get imageUrl => raw['image_url'] as String? ?? '';
  String get altText => raw['alt_text'] as String? ?? '';
}

class ConversationListItem {
  ConversationListItem({
    required this.id,
    required this.startedAt,
    required this.lastMessageAt,
    required this.messageCount,
    required this.preview,
  });

  factory ConversationListItem.fromJson(Map<String, dynamic> json) =>
      ConversationListItem(
        id: json['id'] as String,
        startedAt: json['started_at'] as String,
        lastMessageAt: json['last_message_at'] as String?,
        messageCount: (json['message_count'] as num?)?.toInt() ?? 0,
        preview: json['preview'] as String?,
      );

  final String id;
  final String startedAt;
  final String? lastMessageAt;
  final int messageCount;
  final String? preview;
}

class ConversationAttachment {
  ConversationAttachment({
    required this.type,
    required this.chart,
    required this.imageUrl,
    required this.altText,
    required this.reportId,
    required this.downloadUrl,
    required this.filename,
    required this.title,
    required this.format,
  });

  factory ConversationAttachment.fromJson(Map<String, dynamic> json) =>
      ConversationAttachment(
        type: json['type'] as String,
        chart: (json['chart'] as Map?)?.cast<String, dynamic>(),
        imageUrl: json['image_url'] as String?,
        altText: json['alt_text'] as String?,
        reportId: json['report_id'] as String?,
        downloadUrl: json['download_url'] as String?,
        filename: json['filename'] as String?,
        title: json['title'] as String?,
        format: json['format'] as String?,
      );

  final String type; // chart | image | report
  final Map<String, dynamic>? chart;
  final String? imageUrl;
  final String? altText;
  final String? reportId;
  final String? downloadUrl;
  final String? filename;
  final String? title;
  final String? format;
}

class ConversationMessage {
  ConversationMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.toolName,
    required this.createdAt,
    required this.attachments,
  });

  factory ConversationMessage.fromJson(Map<String, dynamic> json) =>
      ConversationMessage(
        id: json['id'] as String,
        role: json['role'] as String,
        content: json['content'] as String? ?? '',
        toolName: json['tool_name'] as String?,
        createdAt: json['created_at'] as String,
        attachments: ((json['attachments'] as List?) ?? [])
            .map((e) => ConversationAttachment.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  final String id;
  final String role;
  final String content;
  final String? toolName;
  final String createdAt;
  final List<ConversationAttachment> attachments;
}

// --- Family ---------------------------------------------------------------

class FamilyMember extends AuthUser {
  FamilyMember({
    required super.id,
    required super.email,
    required super.name,
    required super.role,
    required super.parentId,
    required super.familyId,
    required super.birthDate,
    required super.age,
    required super.ageStatus,
    required super.financeLevel,
    required super.isDemo,
    required this.createdAt,
    required this.updatedAt,
  });

  factory FamilyMember.fromJson(Map<String, dynamic> json) {
    final base = AuthUser.fromJson(json);
    return FamilyMember(
      id: base.id,
      email: base.email,
      name: base.name,
      role: base.role,
      parentId: base.parentId,
      familyId: base.familyId,
      birthDate: base.birthDate,
      age: base.age,
      ageStatus: base.ageStatus,
      financeLevel: base.financeLevel,
      isDemo: base.isDemo,
      createdAt: json['created_at'] as String? ?? '',
      updatedAt: json['updated_at'] as String? ?? '',
    );
  }

  final String createdAt;
  final String updatedAt;
}

class FamilyMemberFinance {
  FamilyMemberFinance({
    required this.userId,
    required this.name,
    required this.role,
    required this.income,
    required this.expense,
    required this.balance,
    required this.expenseSharePercent,
    required this.recurringMonthly,
    required this.recurringCount,
    required this.transactionCount,
    required this.receiptTransactionCount,
    required this.latestTransactionAt,
    required this.latestTransactionMerchant,
    required this.latestTransactionAmount,
    required this.latestTransactionType,
    required this.categoryBreakdown,
  });

  factory FamilyMemberFinance.fromJson(Map<String, dynamic> json) =>
      FamilyMemberFinance(
        userId: json['user_id'] as String,
        name: json['name'] as String,
        role: json['role'] as String,
        income: _money(json['income']) ?? '0',
        expense: _money(json['expense']) ?? '0',
        balance: _money(json['balance']) ?? '0',
        expenseSharePercent: _money(json['expense_share_percent']) ?? '0',
        recurringMonthly: _money(json['recurring_monthly']) ?? '0',
        recurringCount: (json['recurring_count'] as num?)?.toInt() ?? 0,
        transactionCount: (json['transaction_count'] as num?)?.toInt() ?? 0,
        receiptTransactionCount:
            (json['receipt_transaction_count'] as num?)?.toInt() ?? 0,
        latestTransactionAt: json['latest_transaction_at'] as String?,
        latestTransactionMerchant:
            json['latest_transaction_merchant'] as String?,
        latestTransactionAmount: _money(json['latest_transaction_amount']),
        latestTransactionType: json['latest_transaction_type'] as String?,
        categoryBreakdown: ((json['category_breakdown'] as List?) ?? [])
            .map((e) => CategoryTotal.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  final String userId;
  final String name;
  final String role;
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
  final List<CategoryTotal> categoryBreakdown;
}

class FamilyOverview {
  FamilyOverview({
    required this.periodStart,
    required this.periodEnd,
    required this.totalIncome,
    required this.totalExpense,
    required this.totalBalance,
    required this.totalRecurringMonthly,
    required this.members,
  });

  factory FamilyOverview.fromJson(Map<String, dynamic> json) => FamilyOverview(
        periodStart: json['period_start'] as String? ?? '',
        periodEnd: json['period_end'] as String? ?? '',
        totalIncome: _money(json['total_income']) ?? '0',
        totalExpense: _money(json['total_expense']) ?? '0',
        totalBalance: _money(json['total_balance']) ?? '0',
        totalRecurringMonthly: _money(json['total_recurring_monthly']) ?? '0',
        members: ((json['members'] as List?) ?? [])
            .map((e) => FamilyMemberFinance.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  final String periodStart;
  final String periodEnd;
  final String totalIncome;
  final String totalExpense;
  final String totalBalance;
  final String totalRecurringMonthly;
  final List<FamilyMemberFinance> members;
}

// --- Insights -------------------------------------------------------------

class ProactiveInsight {
  ProactiveInsight({
    required this.id,
    required this.userId,
    required this.insightType,
    required this.title,
    required this.content,
    required this.severity,
    required this.actionLabel,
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
        content: json['content'] as String? ?? '',
        severity: json['severity'] as String,
        actionLabel: json['action_label'] as String?,
        isDismissed: json['is_dismissed'] as bool? ?? false,
        createdAt: json['created_at'] as String,
        updatedAt: json['updated_at'] as String,
      );

  final String id;
  final String userId;
  final String insightType;
  final String title;
  final String content;
  final String severity;
  final String? actionLabel;
  final bool isDismissed;
  final String createdAt;
  final String updatedAt;
}

// --- Memory ---------------------------------------------------------------

class MemoryEntry {
  MemoryEntry({
    required this.key,
    required this.value,
    required this.createdAt,
    required this.updatedAt,
  });

  factory MemoryEntry.fromJson(Map<String, dynamic> json) => MemoryEntry(
        key: json['key'] as String,
        value: (json['value'] as Map?)?.cast<String, dynamic>() ?? {},
        createdAt: json['created_at'] as String,
        updatedAt: json['updated_at'] as String,
      );

  final String key;
  final Map<String, dynamic> value;
  final String createdAt;
  final String updatedAt;
}

// --- Voice ----------------------------------------------------------------

class VoiceSession {
  VoiceSession({
    required this.provider,
    required this.mode,
    required this.model,
    required this.voiceName,
    required this.ephemeralToken,
    required this.expiresAt,
  });

  factory VoiceSession.fromJson(Map<String, dynamic> json) => VoiceSession(
        provider: json['provider'] as String,
        mode: json['mode'] as String,
        model: json['model'] as String?,
        voiceName: json['voice_name'] as String?,
        ephemeralToken: json['ephemeral_token'] as String?,
        expiresAt: json['expires_at'] as String?,
      );

  final String provider;
  final String mode;
  final String? model;
  final String? voiceName;
  final String? ephemeralToken;
  final String? expiresAt;
}

/// Money arrives as JSON number or decimal string; normalize to String.
String? _money(dynamic value) {
  if (value == null) return null;
  if (value is String) return value;
  if (value is num) return value.toString();
  return '$value';
}
