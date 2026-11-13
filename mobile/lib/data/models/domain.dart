/// Saving goals, subscriptions, insights, family, memory and conversation models.
library;

// ---- Saving goals ----

class SavingGoal {
  const SavingGoal({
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
  final DateTime startDate;
  final DateTime endDate;
  final String status; // active | completed | paused
  final Map<String, dynamic>? strategy;
  final String createdBy; // manual | agent

  bool get isAccumulation => goalType == 'accumulation';

  factory SavingGoal.fromJson(Map<String, dynamic> json) => SavingGoal(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        goalType: json['goal_type'] as String? ?? 'expense_reduction',
        categoryId: json['category_id'] as String?,
        categoryName: (json['category_name'] as String?) ?? '',
        title: json['title'] as String,
        baselineAmount: json['baseline_amount'] as String? ?? '0',
        targetSpendingAmount: json['target_spending_amount'] as String? ?? '0',
        targetSavingAmount: json['target_saving_amount'] as String? ?? '0',
        targetAmount: json['target_amount'] as String?,
        currentAmount: json['current_amount'] as String? ?? '0',
        monthlyContribution: json['monthly_contribution'] as String?,
        startDate: DateTime.parse(json['start_date'] as String),
        endDate: DateTime.parse(json['end_date'] as String),
        status: json['status'] as String? ?? 'active',
        strategy: json['strategy'] as Map<String, dynamic>?,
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

  factory SavingGoalProgress.fromJson(Map<String, dynamic> json) => SavingGoalProgress(
        goal: SavingGoal.fromJson(json['goal'] as Map<String, dynamic>),
        actualSpending: json['actual_spending'] as String? ?? '0',
        savedAmount: json['saved_amount'] as String? ?? '0',
        remainingLimit: json['remaining_limit'] as String? ?? '0',
        remainingAmount: json['remaining_amount'] as String? ?? '0',
        progressPercent: json['progress_percent'] as String? ?? '0',
        expectedSpendingToDate: json['expected_spending_to_date'] as String? ?? '0',
        statusLabel: json['status_label'] as String? ?? 'on_track',
        tactics: ((json['tactics'] as List<dynamic>?) ?? const [])
            .map((e) => e as String)
            .toList(),
      );
}

// ---- Subscriptions (recurring) ----

class Subscription {
  const Subscription({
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

  bool get isIncome => type == 'income';

  factory Subscription.fromJson(Map<String, dynamic> json) => Subscription(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        name: json['name'] as String,
        merchant: json['merchant'] as String?,
        amount: json['amount'] as String,
        type: json['type'] as String? ?? 'expense',
        billingCycle: json['billing_cycle'] as String,
        recurrenceInterval: (json['recurrence_interval'] as num?)?.toInt() ?? 1,
        recurrenceUnit: json['recurrence_unit'] as String? ?? 'month',
        recurrenceLabel: json['recurrence_label'] as String? ?? '',
        nextBillingDate: json['next_billing_date'] as String?,
        categoryId: json['category_id'] as String?,
        isActive: (json['is_active'] as bool?) ?? true,
        detectedFromTransactions: (json['detected_from_transactions'] as bool?) ?? false,
        usageScore: json['usage_score'] as String?,
        monthlyEquivalent: json['monthly_equivalent'] as String? ?? '0',
      );
}

class SubscriptionInput {
  const SubscriptionInput({
    required this.name,
    this.merchant,
    required this.amount,
    this.type = 'expense',
    required this.billingCycle,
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
  final String? nextBillingDate;
  final String? categoryId;
  final bool isActive;

  Map<String, dynamic> toJson() => {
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
      }..removeWhere((_, v) => v == null);
}

// ---- Insights ----

class ProactiveInsight {
  const ProactiveInsight({
    required this.id,
    required this.userId,
    required this.insightType,
    required this.title,
    required this.content,
    required this.severity,
    required this.actionLabel,
    required this.isDismissed,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String insightType;
  final String title;
  final String content;
  final String severity; // info | warning | critical
  final String? actionLabel;
  final bool isDismissed;
  final DateTime createdAt;

  factory ProactiveInsight.fromJson(Map<String, dynamic> json) => ProactiveInsight(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        insightType: json['insight_type'] as String,
        title: json['title'] as String,
        content: json['content'] as String,
        severity: json['severity'] as String? ?? 'info',
        actionLabel: json['action_label'] as String?,
        isDismissed: (json['is_dismissed'] as bool?) ?? false,
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

// ---- Family ----

class FamilyMemberCategoryBreakdown {
  const FamilyMemberCategoryBreakdown({
    required this.categoryId,
    required this.categoryName,
    required this.amount,
    required this.sharePercent,
  });

  final String? categoryId;
  final String categoryName;
  final String amount;
  final String sharePercent;

  factory FamilyMemberCategoryBreakdown.fromJson(Map<String, dynamic> json) =>
      FamilyMemberCategoryBreakdown(
        categoryId: json['category_id'] as String?,
        categoryName: json['category_name'] as String,
        amount: json['amount'] as String,
        sharePercent: json['share_percent'] as String,
      );
}

class FamilyMemberFinance {
  const FamilyMemberFinance({
    required this.userId,
    required this.name,
    required this.role,
    required this.birthDate,
    required this.age,
    required this.ageStatus,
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
  final DateTime? latestTransactionAt;
  final String? latestTransactionMerchant;
  final String? latestTransactionAmount;
  final String? latestTransactionType;
  final List<FamilyMemberCategoryBreakdown> categoryBreakdown;

  factory FamilyMemberFinance.fromJson(Map<String, dynamic> json) => FamilyMemberFinance(
        userId: json['user_id'] as String,
        name: json['name'] as String,
        role: json['role'] as String,
        birthDate: json['birth_date'] as String?,
        age: json['age'] == null ? null : (json['age'] as num).toInt(),
        ageStatus: json['age_status'] as String?,
        income: json['income'] as String? ?? '0',
        expense: json['expense'] as String? ?? '0',
        balance: json['balance'] as String? ?? '0',
        expenseSharePercent: json['expense_share_percent'] as String? ?? '0',
        recurringMonthly: json['recurring_monthly'] as String? ?? '0',
        recurringCount: (json['recurring_count'] as num?)?.toInt() ?? 0,
        transactionCount: (json['transaction_count'] as num?)?.toInt() ?? 0,
        receiptTransactionCount: (json['receipt_transaction_count'] as num?)?.toInt() ?? 0,
        latestTransactionAt: json['latest_transaction_at'] == null
            ? null
            : DateTime.parse(json['latest_transaction_at'] as String),
        latestTransactionMerchant: json['latest_transaction_merchant'] as String?,
        latestTransactionAmount: json['latest_transaction_amount'] as String?,
        latestTransactionType: json['latest_transaction_type'] as String?,
        categoryBreakdown: ((json['category_breakdown'] as List<dynamic>?) ?? const [])
            .map((e) => FamilyMemberCategoryBreakdown.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  bool get isMinor => ageStatus == 'minor';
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
        periodStart: json['period_start'] as String,
        periodEnd: json['period_end'] as String,
        totalIncome: json['total_income'] as String,
        totalExpense: json['total_expense'] as String,
        totalBalance: json['total_balance'] as String,
        totalRecurringMonthly: json['total_recurring_monthly'] as String? ?? '0',
        members: ((json['members'] as List<dynamic>?) ?? const [])
            .map((e) => FamilyMemberFinance.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

// ---- Memory ----

class MemoryEntry {
  const MemoryEntry({
    required this.key,
    required this.value,
    required this.createdAt,
    required this.updatedAt,
  });

  final String key;
  final Map<String, dynamic> value;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory MemoryEntry.fromJson(Map<String, dynamic> json) => MemoryEntry(
        key: json['key'] as String,
        value: (json['value'] as Map<String, dynamic>?) ?? const {},
        createdAt: DateTime.parse(json['created_at'] as String),
        updatedAt: DateTime.parse(json['updated_at'] as String),
      );

  /// Human-readable value rendering for the memory viewer.
  String get displayValue {
    final String? text = value['text'] ?? value['value'] ?? value['note'];
    if (text is String && text.isNotEmpty) return text;
    return value.toString();
  }
}

// ---- Conversations ----

class ConversationListItem {
  const ConversationListItem({
    required this.id,
    required this.startedAt,
    required this.lastMessageAt,
    required this.messageCount,
    required this.preview,
  });

  final String id;
  final DateTime startedAt;
  final DateTime? lastMessageAt;
  final int messageCount;
  final String? preview;

  factory ConversationListItem.fromJson(Map<String, dynamic> json) =>
      ConversationListItem(
        id: json['id'] as String,
        startedAt: DateTime.parse(json['started_at'] as String),
        lastMessageAt: json['last_message_at'] == null
            ? null
            : DateTime.parse(json['last_message_at'] as String),
        messageCount: (json['message_count'] as num?)?.toInt() ?? 0,
        preview: json['preview'] as String?,
      );
}

class ConversationMessage {
  const ConversationMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.toolName,
    required this.createdAt,
    required this.attachments,
  });

  final String id;
  final String role; // user | assistant | tool
  final String content;
  final String? toolName;
  final DateTime createdAt;
  final List<ConversationAttachment> attachments;

  factory ConversationMessage.fromJson(Map<String, dynamic> json) => ConversationMessage(
        id: json['id'] as String,
        role: json['role'] as String,
        content: json['content'] as String,
        toolName: json['tool_name'] as String?,
        createdAt: DateTime.parse(json['created_at'] as String),
        attachments: ((json['attachments'] as List<dynamic>?) ?? const [])
            .map((e) => ConversationAttachment.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class ConversationAttachment {
  const ConversationAttachment({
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
      ConversationAttachment(
        type: json['type'] as String,
        chart: json['chart'] as Map<String, dynamic>?,
        imageUrl: json['image_url'] as String?,
        altText: json['alt_text'] as String?,
        reportId: json['report_id'] as String?,
        downloadUrl: json['download_url'] as String?,
        filename: json['filename'] as String?,
        title: json['title'] as String?,
        format: json['format'] as String?,
      );
}

class ConversationMessages {
  const ConversationMessages({
    required this.conversationId,
    required this.startedAt,
    required this.messageCount,
    required this.messages,
  });

  final String conversationId;
  final DateTime startedAt;
  final int messageCount;
  final List<ConversationMessage> messages;

  factory ConversationMessages.fromJson(Map<String, dynamic> json) => ConversationMessages(
        conversationId: json['conversation_id'] as String,
        startedAt: DateTime.parse(json['started_at'] as String),
        messageCount: (json['message_count'] as num?)?.toInt() ?? 0,
        messages: ((json['messages'] as List<dynamic>?) ?? const [])
            .map((e) => ConversationMessage.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
