import 'dart:convert';

String _str(Map<String, dynamic> j, String k, [String fallback = '']) {
  final v = j[k];
  if (v == null) return fallback;
  return v.toString();
}

String? _strOrNull(Map<String, dynamic> j, String k) {
  final v = j[k];
  if (v == null) return null;
  return v.toString();
}

int _int(Map<String, dynamic> j, String k, [int fallback = 0]) {
  final v = j[k];
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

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
  final String role;
  final String? parentId;
  final String? familyId;
  final String? birthDate;
  final int? age;
  final String? ageStatus;
  final String financeLevel;
  final bool isDemo;

  bool get isKid => ageStatus == 'minor';
  bool get isParent => role == 'parent';
  bool get isChild => role == 'child';
  bool get isIndividual => role == 'individual';

  factory AuthUser.fromJson(Map<String, dynamic> j) => AuthUser(
        id: _str(j, 'id'),
        email: _str(j, 'email'),
        name: _str(j, 'name'),
        role: _str(j, 'role'),
        parentId: _strOrNull(j, 'parent_id'),
        familyId: _strOrNull(j, 'family_id'),
        birthDate: _strOrNull(j, 'birth_date'),
        age: j['age'] == null ? null : _int(j, 'age'),
        ageStatus: _strOrNull(j, 'age_status'),
        financeLevel: _str(j, 'finance_level', 'beginner'),
        isDemo: j['is_demo'] == true,
      );
}

class TokenResponse {
  const TokenResponse({required this.accessToken, required this.user});
  final String accessToken;
  final AuthUser user;
  factory TokenResponse.fromJson(Map<String, dynamic> j) => TokenResponse(
        accessToken: _str(j, 'access_token'),
        user: AuthUser.fromJson((j['user'] as Map).cast<String, dynamic>()),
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
  bool get isKid => ageStatus == 'minor';
  factory DemoAccount.fromJson(Map<String, dynamic> j) => DemoAccount(
        email: _str(j, 'email'),
        password: _str(j, 'password'),
        name: _str(j, 'name'),
        role: _str(j, 'role'),
        age: j['age'] == null ? null : _int(j, 'age'),
        ageStatus: _strOrNull(j, 'age_status'),
        financeLevel: _str(j, 'finance_level'),
        familyLabel: _strOrNull(j, 'family_label'),
        tagline: _str(j, 'tagline'),
      );
}

class Category {
  const Category({required this.id, required this.name, this.icon, this.parentId, this.budgetMonthly, this.userId});
  final String id;
  final String name;
  final String? icon;
  final String? parentId;
  final String? budgetMonthly;
  final String? userId;
  factory Category.fromJson(Map<String, dynamic> j) => Category(
        id: _str(j, 'id'),
        name: _str(j, 'name'),
        icon: _strOrNull(j, 'icon'),
        parentId: _strOrNull(j, 'parent_id'),
        budgetMonthly: _strOrNull(j, 'budget_monthly'),
        userId: _strOrNull(j, 'user_id'),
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
  final String type;
  final String? categoryId;
  final String? subscriptionId;
  final String? description;
  final String? merchant;
  final String occurredAt;
  final String source;
  final String? receiptImageUrl;
  factory Transaction.fromJson(Map<String, dynamic> j) => Transaction(
        id: _str(j, 'id'),
        userId: _str(j, 'user_id'),
        amount: _str(j, 'amount'),
        type: _str(j, 'type'),
        categoryId: _strOrNull(j, 'category_id'),
        subscriptionId: _strOrNull(j, 'subscription_id'),
        description: _strOrNull(j, 'description'),
        merchant: _strOrNull(j, 'merchant'),
        occurredAt: _str(j, 'occurred_at'),
        source: _str(j, 'source', 'manual'),
        receiptImageUrl: _strOrNull(j, 'receipt_image_url'),
      );
}

class CategoryTotal {
  const CategoryTotal({this.categoryId, required this.categoryName, required this.amount, required this.percentage});
  final String? categoryId;
  final String categoryName;
  final String amount;
  final String percentage;
  factory CategoryTotal.fromJson(Map<String, dynamic> j) => CategoryTotal(
        categoryId: _strOrNull(j, 'category_id'),
        categoryName: _str(j, 'category_name'),
        amount: _str(j, 'amount'),
        percentage: _str(j, 'percentage'),
      );
}

class Envelope {
  const Envelope({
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
  final String status;
  final bool isSavingsGoal;
  final bool isCustom;
  factory Envelope.fromJson(Map<String, dynamic> j) => Envelope(
        slug: _str(j, 'slug'),
        label: _str(j, 'label'),
        categoryName: _str(j, 'category_name'),
        budget: _str(j, 'budget'),
        spent: _str(j, 'spent'),
        remaining: _str(j, 'remaining'),
        daysLeftInMonth: _int(j, 'days_left_in_month'),
        safeDailyAmount: _str(j, 'safe_daily_amount'),
        usedPercent: _strOrNull(j, 'used_percent'),
        status: _str(j, 'status'),
        isSavingsGoal: j['is_savings_goal'] == true,
        isCustom: j['is_custom'] == true,
      );
}

class TransactionSummary {
  const TransactionSummary({
    required this.income,
    required this.expense,
    required this.balance,
    required this.categoryTotals,
    required this.envelopes,
    this.riskyCategoryName,
    this.remainingBudget = '',
  });
  final String income;
  final String expense;
  final String balance;
  final List<CategoryTotal> categoryTotals;
  final List<Envelope> envelopes;
  final String? riskyCategoryName;
  final String remainingBudget;
  factory TransactionSummary.fromJson(Map<String, dynamic> j) {
    final totals = ((j['category_totals'] as List?) ?? []).map((e) => CategoryTotal.fromJson((e as Map).cast<String, dynamic>())).toList();
    final envs = ((j['envelopes'] as List?) ?? []).map((e) => Envelope.fromJson((e as Map).cast<String, dynamic>())).toList();
    String? risky;
    final rc = j['risky_category'];
    if (rc is Map) risky = _strOrNull(rc.cast<String, dynamic>(), 'category_name');
    return TransactionSummary(
      income: _str(j, 'income'),
      expense: _str(j, 'expense'),
      balance: _str(j, 'balance'),
      categoryTotals: totals,
      envelopes: envs,
      riskyCategoryName: risky,
      remainingBudget: _str(j, 'remaining_budget'),
    );
  }
}

class Subscription {
  const Subscription({
    required this.id,
    required this.name,
    this.merchant,
    required this.amount,
    required this.type,
    required this.billingCycle,
    required this.isActive,
    required this.monthlyEquivalent,
    this.recurrenceLabel = '',
    this.nextBillingDate,
    this.usageScore,
  });
  final String id;
  final String name;
  final String? merchant;
  final String amount;
  final String type;
  final String billingCycle;
  final bool isActive;
  final String monthlyEquivalent;
  final String recurrenceLabel;
  final String? nextBillingDate;
  final String? usageScore;
  factory Subscription.fromJson(Map<String, dynamic> j) => Subscription(
        id: _str(j, 'id'),
        name: _str(j, 'name'),
        merchant: _strOrNull(j, 'merchant'),
        amount: _str(j, 'amount'),
        type: _str(j, 'type', 'expense'),
        billingCycle: _str(j, 'billing_cycle'),
        isActive: j['is_active'] != false,
        monthlyEquivalent: _str(j, 'monthly_equivalent'),
        recurrenceLabel: _str(j, 'recurrence_label'),
        nextBillingDate: _strOrNull(j, 'next_billing_date'),
        usageScore: _strOrNull(j, 'usage_score'),
      );
}

class ReceiptCandidate {
  const ReceiptCandidate({
    required this.merchant,
    required this.amount,
    required this.occurredAt,
    required this.description,
    required this.receiptImageUrl,
    required this.rawOcrData,
  });
  final String? merchant;
  final String amount;
  final String occurredAt;
  final String description;
  final String receiptImageUrl;
  final Map<String, dynamic> rawOcrData;
  factory ReceiptCandidate.fromJson(Map<String, dynamic> j) => ReceiptCandidate(
        merchant: _strOrNull(j, 'merchant'),
        amount: _str(j, 'amount'),
        occurredAt: _str(j, 'occurred_at'),
        description: _str(j, 'description'),
        receiptImageUrl: _str(j, 'receipt_image_url'),
        rawOcrData: ((j['raw_ocr_data'] as Map?) ?? {}).cast<String, dynamic>(),
      );
}

class SavingGoal {
  const SavingGoal({
    required this.id,
    required this.goalType,
    required this.title,
    required this.targetAmount,
    required this.currentAmount,
    required this.status,
    this.categoryName = '',
  });
  final String id;
  final String goalType;
  final String title;
  final String targetAmount;
  final String currentAmount;
  final String status;
  final String categoryName;
  factory SavingGoal.fromJson(Map<String, dynamic> j) => SavingGoal(
        id: _str(j, 'id'),
        goalType: _str(j, 'goal_type'),
        title: _str(j, 'title'),
        targetAmount: _str(j, 'target_amount').isNotEmpty ? _str(j, 'target_amount') : _str(j, 'target_saving_amount'),
        currentAmount: _str(j, 'current_amount'),
        status: _str(j, 'status'),
        categoryName: _str(j, 'category_name'),
      );
}

class GoalProgress {
  const GoalProgress({required this.progressPercent, required this.tactics, required this.statusLabel});
  final String progressPercent;
  final List<String> tactics;
  final String statusLabel;
  factory GoalProgress.fromJson(Map<String, dynamic> j) => GoalProgress(
        progressPercent: _str(j, 'progress_percent'),
        tactics: ((j['tactics'] as List?) ?? []).map((e) => e.toString()).toList(),
        statusLabel: _str(j, 'status_label'),
      );
}

class ProactiveInsight {
  const ProactiveInsight({
    required this.id,
    required this.insightType,
    required this.title,
    required this.content,
    required this.severity,
    this.actionLabel,
    required this.isDismissed,
  });
  final String id;
  final String insightType;
  final String title;
  final String content;
  final String severity;
  final String? actionLabel;
  final bool isDismissed;
  factory ProactiveInsight.fromJson(Map<String, dynamic> j) => ProactiveInsight(
        id: _str(j, 'id'),
        insightType: _str(j, 'insight_type'),
        title: _str(j, 'title'),
        content: _str(j, 'content'),
        severity: _str(j, 'severity', 'info'),
        actionLabel: _strOrNull(j, 'action_label'),
        isDismissed: j['is_dismissed'] == true,
      );
}

class FamilyMember {
  const FamilyMember({required this.id, required this.name, required this.role, this.age, this.ageStatus});
  final String id;
  final String name;
  final String role;
  final int? age;
  final String? ageStatus;
  factory FamilyMember.fromJson(Map<String, dynamic> j) => FamilyMember(
        id: _str(j, 'id'),
        name: _str(j, 'name'),
        role: _str(j, 'role'),
        age: j['age'] == null ? null : _int(j, 'age'),
        ageStatus: _strOrNull(j, 'age_status'),
      );
}

class FamilyOverviewMember {
  const FamilyOverviewMember({
    required this.name,
    required this.role,
    required this.income,
    required this.expense,
    required this.balance,
  });
  final String name;
  final String role;
  final String income;
  final String expense;
  final String balance;
  factory FamilyOverviewMember.fromJson(Map<String, dynamic> j) => FamilyOverviewMember(
        name: _str(j, 'name'),
        role: _str(j, 'role'),
        income: _str(j, 'income'),
        expense: _str(j, 'expense'),
        balance: _str(j, 'balance'),
      );
}

class ConversationItem {
  const ConversationItem({required this.id, this.preview, required this.messageCount});
  final String id;
  final String? preview;
  final int messageCount;
  factory ConversationItem.fromJson(Map<String, dynamic> j) => ConversationItem(
        id: _str(j, 'id'),
        preview: _strOrNull(j, 'preview'),
        messageCount: _int(j, 'message_count'),
      );
}

class ChatHistoryMessage {
  const ChatHistoryMessage({required this.role, required this.content, this.toolName, this.attachments = const []});
  final String role;
  final String content;
  final String? toolName;
  final List<ChatAttachment> attachments;
  factory ChatHistoryMessage.fromJson(Map<String, dynamic> j) {
    final atts = ((j['attachments'] as List?) ?? []).map((e) => ChatAttachment.fromJson((e as Map).cast<String, dynamic>())).toList();
    return ChatHistoryMessage(role: _str(j, 'role'), content: _str(j, 'content'), toolName: _strOrNull(j, 'tool_name'), attachments: atts);
  }
}

class ChatAttachment {
  const ChatAttachment({required this.type, this.imageUrl, this.altText, this.downloadUrl, this.filename});
  final String type;
  final String? imageUrl;
  final String? altText;
  final String? downloadUrl;
  final String? filename;
  factory ChatAttachment.fromJson(Map<String, dynamic> j) => ChatAttachment(
        type: _str(j, 'type'),
        imageUrl: _strOrNull(j, 'image_url'),
        altText: _strOrNull(j, 'alt_text'),
        downloadUrl: _strOrNull(j, 'download_url'),
        filename: _strOrNull(j, 'filename'),
      );
}

class MemoryEntry {
  const MemoryEntry({required this.key, required this.value, required this.updatedAt});
  final String key;
  final String value;
  final String updatedAt;
  factory MemoryEntry.fromJson(Map<String, dynamic> j) {
    final v = j['value'];
    final s = v is String ? v : jsonEncode(v);
    return MemoryEntry(key: _str(j, 'key'), value: s, updatedAt: _str(j, 'updated_at'));
  }
}

class ChartPoint {
  const ChartPoint({required this.label, required this.value, required this.valueFormatted});
  final String label;
  final double value;
  final String valueFormatted;
  factory ChartPoint.fromJson(Map<String, dynamic> j) {
    final raw = j['value'];
    final v = raw is num ? raw.toDouble() : double.tryParse(raw?.toString() ?? '') ?? 0;
    return ChartPoint(label: _str(j, 'label'), value: v, valueFormatted: _str(j, 'value_formatted'));
  }
}

class ChartSpec {
  const ChartSpec({required this.type, required this.title, required this.data});
  final String type;
  final String title;
  final List<ChartPoint> data;
  factory ChartSpec.fromJson(Map<String, dynamic> j) => ChartSpec(
        type: _str(j, 'type'),
        title: _str(j, 'title'),
        data: ((j['data'] as List?) ?? []).map((e) => ChartPoint.fromJson((e as Map).cast<String, dynamic>())).toList(),
      );
}
