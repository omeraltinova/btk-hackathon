import 'package:flutter/foundation.dart';

String _str(Object? v, [String fallback = '']) => v == null ? fallback : v.toString();

String? _optStr(Object? v) {
  if (v == null) return null;
  final s = v.toString();
  return s.isEmpty ? null : s;
}

int _int(Object? v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}

int? _optInt(Object? v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v);
  return null;
}

double _double(Object? v, [double fallback = 0.0]) {
  if (v is double) return v;
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.replaceAll(',', '.')) ?? fallback;
  return fallback;
}

bool _bool(Object? v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v is String) return v.toLowerCase() == 'true';
  return fallback;
}

Map<String, dynamic> _map(Object? v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) return Map<String, dynamic>.from(v);
  return <String, dynamic>{};
}

List<dynamic> _list(Object? v) => v is List ? v : const [];

@immutable
class AuthUser {
  const AuthUser({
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

  final String id;
  final String email;
  final String name;
  final String role; // parent | child | individual
  final String? parentId;
  final String? familyId;
  final String? birthDate;
  final int? age;
  final String? ageStatus; // minor | adult | null
  final String financeLevel; // beginner | intermediate | advanced | child
  final bool isDemo;

  bool get isKid => ageStatus == 'minor';
  bool get isParent => role == 'parent';

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: _str(json['id']),
      email: _str(json['email']),
      name: _str(json['name']),
      role: _str(json['role'], 'individual'),
      parentId: _optStr(json['parent_id']),
      familyId: _optStr(json['family_id']),
      birthDate: _optStr(json['birth_date']),
      age: _optInt(json['age']),
      ageStatus: _optStr(json['age_status']),
      financeLevel: _str(json['finance_level'], 'beginner'),
      isDemo: _bool(json['is_demo']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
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

@immutable
class TokenResponse {
  const TokenResponse({
    required this.accessToken,
    required this.tokenType,
    required this.expiresIn,
    required this.user,
  });

  final String accessToken;
  final String tokenType;
  final int expiresIn;
  final AuthUser user;

  factory TokenResponse.fromJson(Map<String, dynamic> json) {
    return TokenResponse(
      accessToken: _str(json['access_token']),
      tokenType: _str(json['token_type'], 'bearer'),
      expiresIn: _int(json['expires_in_days'] ?? json['expires_in']),
      user: AuthUser.fromJson(_map(json['user'])),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'access_token': accessToken,
    'token_type': tokenType,
    'expires_in_days': expiresIn,
    'expires_in': expiresIn,
    'user': user.toJson(),
  };
}

@immutable
class DemoAccount {
  const DemoAccount({
    required this.name,
    required this.email,
    required this.password,
    required this.role,
    required this.age,
    required this.ageStatus,
    required this.financeLevel,
    required this.familyLabel,
    required this.tagline,
  });

  final String name;
  final String email;
  final String password;
  final String role;
  final int? age;
  final String? ageStatus;
  final String financeLevel;
  final String? familyLabel;
  final String tagline;

  String get bucket {
    if (role == 'parent') return 'parent';
    if (role == 'child') {
      return ageStatus == 'minor' ? 'minor_child' : 'adult_child';
    }
    return 'individual';
  }

  String get note => tagline;

  factory DemoAccount.fromJson(Map<String, dynamic> json) {
    return DemoAccount(
      name: _str(json['name']),
      email: _str(json['email']),
      password: _str(json['password']),
      role: _str(json['role'], 'individual'),
      age: _optInt(json['age']),
      ageStatus: _optStr(json['age_status']),
      financeLevel: _str(json['finance_level'], 'beginner'),
      familyLabel: _optStr(json['family_label']),
      tagline: _str(json['tagline'] ?? json['note']),
    );
  }
}

@immutable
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

  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      id: _str(json['id']),
      userId: _optStr(json['user_id']),
      name: _str(json['name']),
      icon: _optStr(json['icon']),
      parentId: _optStr(json['parent_id']),
      budgetMonthly: _optStr(json['budget_monthly']),
    );
  }
}

@immutable
class AppTransaction {
  const AppTransaction({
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
  final String type; // income | expense
  final String? categoryId;
  final String? subscriptionId;
  final String? description;
  final String? merchant;
  final String occurredAt;
  final String source; // manual | receipt_ocr | recurring
  final String? receiptImageUrl;

  factory AppTransaction.fromJson(Map<String, dynamic> json) {
    return AppTransaction(
      id: _str(json['id']),
      userId: _str(json['user_id']),
      amount: _str(json['amount'], '0'),
      type: _str(json['type'], 'expense'),
      categoryId: _optStr(json['category_id']),
      subscriptionId: _optStr(json['subscription_id']),
      description: _optStr(json['description']),
      merchant: _optStr(json['merchant']),
      occurredAt: _str(json['occurred_at']),
      source: _str(json['source'], 'manual'),
      receiptImageUrl: _optStr(json['receipt_image_url']),
    );
  }
}

@immutable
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

  factory TransactionCategoryTotal.fromJson(Map<String, dynamic> json) {
    return TransactionCategoryTotal(
      categoryId: _optStr(json['category_id']),
      categoryName: _str(json['category_name'], 'Diğer'),
      amount: _str(json['amount'], '0'),
      percentage: _str(json['percentage'], '0'),
    );
  }
}

@immutable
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
      slug: _str(json['slug']),
      label: _str(json['label']),
      categoryName: _str(json['category_name']),
      budget: _str(json['budget'], '0'),
      spent: _str(json['spent'], '0'),
      remaining: _str(json['remaining'], '0'),
      usedPercent: _str(json['used_percent'], '0'),
    );
  }
}

@immutable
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

  factory BudgetEnvelope.fromJson(Map<String, dynamic> json) {
    return BudgetEnvelope(
      slug: _str(json['slug']),
      label: _str(json['label']),
      categoryName: _str(json['category_name']),
      budget: _str(json['budget'], '0'),
      spent: _str(json['spent'], '0'),
      remaining: _str(json['remaining'], '0'),
      daysLeftInMonth: _int(json['days_left_in_month']),
      safeDailyAmount: _str(json['safe_daily_amount'], '0'),
      usedPercent: _optStr(json['used_percent']),
      status: _str(json['status'], 'safe'),
      isSavingsGoal: _bool(json['is_savings_goal']),
      isCustom: _bool(json['is_custom']),
    );
  }
}

@immutable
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
  final TransactionRiskyCategory? riskyCategory;
  final List<BudgetEnvelope> envelopes;

  factory TransactionSummary.fromJson(Map<String, dynamic> json) {
    return TransactionSummary(
      periodStart: _str(json['period_start']),
      periodEnd: _str(json['period_end']),
      income: _str(json['income'], '0'),
      expense: _str(json['expense'], '0'),
      balance: _str(json['balance'], '0'),
      previousIncome: _str(json['previous_income'], '0'),
      previousExpense: _str(json['previous_expense'], '0'),
      incomeChangePercent: _optStr(json['income_change_percent']),
      expenseChangePercent: _optStr(json['expense_change_percent']),
      categoryTotals: _list(json['category_totals'])
          .map((e) => TransactionCategoryTotal.fromJson(_map(e)))
          .toList(),
      budgetedMonth: _str(json['budgeted_month'], '0'),
      spentMonth: _str(json['spent_month'], '0'),
      remainingBudget: _str(json['remaining_budget'], '0'),
      riskyCategory: json['risky_category'] != null
          ? TransactionRiskyCategory.fromJson(_map(json['risky_category']))
          : null,
      envelopes: _list(json['envelopes'])
          .map((e) => BudgetEnvelope.fromJson(_map(e)))
          .toList(),
    );
  }
}

@immutable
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

  factory Subscription.fromJson(Map<String, dynamic> json) {
    return Subscription(
      id: _str(json['id']),
      userId: _str(json['user_id']),
      name: _str(json['name']),
      merchant: _optStr(json['merchant']),
      amount: _str(json['amount'], '0'),
      type: _str(json['type'], 'expense'),
      billingCycle: _str(json['billing_cycle'], 'monthly'),
      recurrenceInterval: _int(json['recurrence_interval'], 1),
      recurrenceUnit: _str(json['recurrence_unit'], 'month'),
      recurrenceLabel: _str(json['recurrence_label'], 'Aylık'),
      nextBillingDate: _optStr(json['next_billing_date']),
      categoryId: _optStr(json['category_id']),
      isActive: _bool(json['is_active'], true),
      detectedFromTransactions: _bool(json['detected_from_transactions']),
      usageScore: _optStr(json['usage_score']),
    );
  }
}

@immutable
class ReceiptItem {
  const ReceiptItem({
    required this.name,
    this.quantity,
    this.amount,
  });

  final String name;
  final String? quantity;
  final String? amount;

  factory ReceiptItem.fromJson(Map<String, dynamic> json) {
    return ReceiptItem(
      name: _str(json['name']),
      quantity: _optStr(json['quantity']),
      amount: _optStr(json['amount']),
    );
  }
}

@immutable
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

  factory ReceiptCandidate.fromJson(Map<String, dynamic> json) {
    return ReceiptCandidate(
      merchant: _optStr(json['merchant']),
      amount: _str(json['amount'], '0'),
      occurredAt: _str(json['occurred_at']),
      categoryId: _optStr(json['category_id']),
      categoryName: _optStr(json['category_name']),
      description: _str(json['description']),
      receiptImageUrl: _str(json['receipt_image_url']),
      rawOcrData: _map(json['raw_ocr_data']),
      items: _list(json['items']).map((e) => ReceiptItem.fromJson(_map(e))).toList(),
      confidence: _str(json['confidence'], '0'),
    );
  }
}

@immutable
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
  final String startDate;
  final String endDate;
  final String status; // active | completed | paused
  final Map<String, dynamic>? strategy;
  final String createdBy; // manual | agent

  factory SavingGoal.fromJson(Map<String, dynamic> json) {
    return SavingGoal(
      id: _str(json['id']),
      userId: _str(json['user_id']),
      goalType: _str(json['goal_type'], 'expense_reduction'),
      categoryId: _optStr(json['category_id']),
      categoryName: _str(json['category_name']),
      title: _str(json['title']),
      baselineAmount: _str(json['baseline_amount'], '0'),
      targetSpendingAmount: _str(json['target_spending_amount'], '0'),
      targetSavingAmount: _str(json['target_saving_amount'], '0'),
      targetAmount: _optStr(json['target_amount']),
      currentAmount: _str(json['current_amount'], '0'),
      monthlyContribution: _optStr(json['monthly_contribution']),
      startDate: _str(json['start_date']),
      endDate: _str(json['end_date']),
      status: _str(json['status'], 'active'),
      strategy: json['strategy'] != null ? _map(json['strategy']) : null,
      createdBy: _str(json['created_by'], 'manual'),
    );
  }
}

@immutable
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

  factory SavingGoalProgress.fromJson(Map<String, dynamic> json) {
    return SavingGoalProgress(
      goal: SavingGoal.fromJson(_map(json['goal'])),
      actualSpending: _str(json['actual_spending'], '0'),
      savedAmount: _str(json['saved_amount'], '0'),
      remainingLimit: _str(json['remaining_limit'], '0'),
      remainingAmount: _str(json['remaining_amount'], '0'),
      progressPercent: _str(json['progress_percent'], '0'),
      expectedSpendingToDate: _str(json['expected_spending_to_date'], '0'),
      statusLabel: _str(json['status_label'], 'on_track'),
      tactics: _list(json['tactics']).map((e) => _str(e)).where((s) => s.isNotEmpty).toList(),
    );
  }
}

@immutable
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
  final String createdAt;

  factory ProactiveInsight.fromJson(Map<String, dynamic> json) {
    return ProactiveInsight(
      id: _str(json['id']),
      userId: _str(json['user_id']),
      insightType: _str(json['insight_type']),
      title: _str(json['title']),
      content: _str(json['content']),
      severity: _str(json['severity'], 'info'),
      actionLabel: _optStr(json['action_label']),
      isDismissed: _bool(json['is_dismissed']),
      createdAt: _str(json['created_at']),
    );
  }
}

@immutable
class ChatChartPoint {
  const ChatChartPoint({
    required this.label,
    required this.value,
    required this.valueFormatted,
    this.series,
  });

  final String label;
  final double value;
  final String valueFormatted;
  final String? series;

  factory ChatChartPoint.fromJson(Map<String, dynamic> json) {
    return ChatChartPoint(
      label: _str(json['label']),
      value: _double(json['value']),
      valueFormatted: _str(json['value_formatted'], '0,00 ₺'),
      series: _optStr(json['series']),
    );
  }
}

@immutable
class ChatChartSpec {
  const ChatChartSpec({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.unit,
    required this.data,
  });

  final String type; // bar | pie | monthly
  final String title;
  final String subtitle;
  final String unit;
  final List<ChatChartPoint> data;

  factory ChatChartSpec.fromJson(Map<String, dynamic> json) {
    return ChatChartSpec(
      type: _str(json['type'], 'bar'),
      title: _str(json['title']),
      subtitle: _str(json['subtitle']),
      unit: _str(json['unit'], 'TRY'),
      data: _list(json['data']).map((e) => ChatChartPoint.fromJson(_map(e))).toList(),
    );
  }
}

ChatChartSpec? extractChartFromPayload(Map<String, dynamic> result) {
  final raw = result['chart'];
  if (raw == null || raw is! Map) return null;
  final spec = ChatChartSpec.fromJson(_map(raw));
  if (spec.data.isEmpty) return null;
  return spec;
}

@immutable
sealed class ChatAttachmentItem {
  const ChatAttachmentItem({required this.id});
  final String id;
}

class ChatImageAttachment extends ChatAttachmentItem {
  const ChatImageAttachment({
    required super.id,
    required this.imageUrl,
    required this.altText,
  });

  final String imageUrl;
  final String altText;
}

class ChatChartAttachment extends ChatAttachmentItem {
  const ChatChartAttachment({required super.id, required this.spec});
  final ChatChartSpec spec;
}

class ChatReportAttachment extends ChatAttachmentItem {
  const ChatReportAttachment({
    required super.id,
    required this.reportId,
    required this.downloadUrl,
    required this.filename,
    required this.title,
    required this.format,
  });

  final String reportId;
  final String downloadUrl;
  final String filename;
  final String title;
  final String format;
}

List<ChatAttachmentItem> chatAttachmentsFromHistory(
  List<dynamic>? rawAttachments, {
  String idPrefix = '',
}) {
  if (rawAttachments == null) return const [];
  final items = <ChatAttachmentItem>[];
  for (var i = 0; i < rawAttachments.length; i++) {
    final map = _map(rawAttachments[i]);
    final type = _str(map['type']);
    final id = '$idPrefix$type-$i';
    if (type == 'image') {
      final url = _str(map['image_url']);
      if (url.isNotEmpty) {
        items.add(
          ChatImageAttachment(
            id: id,
            imageUrl: url,
            altText: _str(map['alt_text'], 'Koç görseli'),
          ),
        );
      }
    } else if (type == 'chart') {
      final specMap = _map(map['spec']);
      final spec = ChatChartSpec.fromJson(specMap);
      if (spec.data.isNotEmpty) {
        items.add(ChatChartAttachment(id: id, spec: spec));
      }
    } else if (type == 'report') {
      final downloadUrl = _str(map['download_url']);
      if (downloadUrl.isNotEmpty) {
        items.add(
          ChatReportAttachment(
            id: id,
            reportId: _str(map['report_id']),
            downloadUrl: downloadUrl,
            filename: _str(map['filename'], 'cuzdan-kocu-raporu.docx'),
            title: _str(map['title'], 'Aylık Koç Raporu'),
            format: _str(map['format'], 'docx'),
          ),
        );
      }
    }
  }
  return items;
}

@immutable
class ConversationListItem {
  const ConversationListItem({
    required this.id,
    required this.startedAt,
    required this.lastMessageAt,
    required this.messageCount,
    required this.preview,
  });

  final String id;
  final String startedAt;
  final String? lastMessageAt;
  final int messageCount;
  final String? preview;

  factory ConversationListItem.fromJson(Map<String, dynamic> json) {
    return ConversationListItem(
      id: _str(json['id']),
      startedAt: _str(json['started_at']),
      lastMessageAt: _optStr(json['last_message_at']),
      messageCount: _int(json['message_count']),
      preview: _optStr(json['preview']),
    );
  }
}

@immutable
class ConversationMessageDto {
  const ConversationMessageDto({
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
  final String createdAt;
  final List<dynamic> attachments;

  factory ConversationMessageDto.fromJson(Map<String, dynamic> json) {
    return ConversationMessageDto(
      id: _str(json['id']),
      role: _str(json['role'], 'assistant'),
      content: _str(json['content']),
      toolName: _optStr(json['tool_name']),
      createdAt: _str(json['created_at']),
      attachments: _list(json['attachments']),
    );
  }
}

@immutable
class ConversationMessages {
  const ConversationMessages({
    required this.conversationId,
    required this.startedAt,
    required this.messageCount,
    required this.messages,
  });

  final String conversationId;
  final String startedAt;
  final int messageCount;
  final List<ConversationMessageDto> messages;

  factory ConversationMessages.fromJson(Map<String, dynamic> json) {
    return ConversationMessages(
      conversationId: _str(json['conversation_id']),
      startedAt: _str(json['started_at']),
      messageCount: _int(json['message_count']),
      messages: _list(json['messages'])
          .map((e) => ConversationMessageDto.fromJson(_map(e)))
          .toList(),
    );
  }
}

@immutable
class MemoryEntry {
  const MemoryEntry({
    required this.key,
    required this.value,
    required this.updatedAt,
  });

  final String key;
  final Map<String, dynamic> value;
  final String updatedAt;

  factory MemoryEntry.fromJson(Map<String, dynamic> json) {
    return MemoryEntry(
      key: _str(json['key']),
      value: _map(json['value']),
      updatedAt: _str(json['updated_at']),
    );
  }
}

@immutable
class FamilyMember {
  const FamilyMember({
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
    required this.createdAt,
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
  final String createdAt;

  factory FamilyMember.fromJson(Map<String, dynamic> json) {
    return FamilyMember(
      id: _str(json['id']),
      email: _str(json['email']),
      name: _str(json['name']),
      role: _str(json['role'], 'child'),
      parentId: _optStr(json['parent_id']),
      familyId: _optStr(json['family_id']),
      birthDate: _optStr(json['birth_date']),
      age: _optInt(json['age']),
      ageStatus: _optStr(json['age_status']),
      financeLevel: _str(json['finance_level'], 'child'),
      isDemo: _bool(json['is_demo']),
      createdAt: _str(json['created_at']),
    );
  }
}

@immutable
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

  factory FamilyMemberCategoryBreakdown.fromJson(Map<String, dynamic> json) {
    return FamilyMemberCategoryBreakdown(
      categoryId: _optStr(json['category_id']),
      categoryName: _str(json['category_name']),
      amount: _str(json['amount'], '0'),
      sharePercent: _str(json['share_percent'], '0'),
    );
  }
}

@immutable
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

  factory FamilyMemberFinance.fromJson(Map<String, dynamic> json) {
    return FamilyMemberFinance(
      userId: _str(json['user_id']),
      name: _str(json['name']),
      role: _str(json['role'], 'child'),
      birthDate: _optStr(json['birth_date']),
      age: _optInt(json['age']),
      ageStatus: _optStr(json['age_status']),
      income: _str(json['income'], '0'),
      expense: _str(json['expense'], '0'),
      balance: _str(json['balance'], '0'),
      expenseSharePercent: _str(json['expense_share_percent'], '0'),
      recurringMonthly: _str(json['recurring_monthly'], '0'),
      recurringCount: _int(json['recurring_count']),
      transactionCount: _int(json['transaction_count']),
      receiptTransactionCount: _int(json['receipt_transaction_count']),
      latestTransactionAt: _optStr(json['latest_transaction_at']),
      latestTransactionMerchant: _optStr(json['latest_transaction_merchant']),
      latestTransactionAmount: _optStr(json['latest_transaction_amount']),
      latestTransactionType: _optStr(json['latest_transaction_type']),
      categoryBreakdown: _list(json['category_breakdown'])
          .map((e) => FamilyMemberCategoryBreakdown.fromJson(_map(e)))
          .toList(),
    );
  }
}

@immutable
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

  factory FamilyOverview.fromJson(Map<String, dynamic> json) {
    return FamilyOverview(
      periodStart: _str(json['period_start']),
      periodEnd: _str(json['period_end']),
      totalIncome: _str(json['total_income'], '0'),
      totalExpense: _str(json['total_expense'], '0'),
      totalBalance: _str(json['total_balance'], '0'),
      totalRecurringMonthly: _str(json['total_recurring_monthly'], '0'),
      members: _list(json['members'])
          .map((e) => FamilyMemberFinance.fromJson(_map(e)))
          .toList(),
    );
  }
}

@immutable
class VoiceSessionResponse {
  const VoiceSessionResponse({
    required this.provider,
    required this.mode,
    required this.model,
    required this.voiceName,
    required this.ephemeralToken,
    required this.expiresAt,
  });

  final String provider; // gemini | openrouter
  final String mode; // realtime | cascade
  final String? model;
  final String? voiceName;
  final String? ephemeralToken;
  final String? expiresAt;

  factory VoiceSessionResponse.fromJson(Map<String, dynamic> json) {
    return VoiceSessionResponse(
      provider: _str(json['provider'], 'openrouter'),
      mode: _str(json['mode'], 'cascade'),
      model: _optStr(json['model']),
      voiceName: _optStr(json['voice_name']),
      ephemeralToken: _optStr(json['ephemeral_token']),
      expiresAt: _optStr(json['expires_at']),
    );
  }
}

/// Typed SSE stream events matching `frontend/lib/types.ts` (`ChatStreamEvent`).
sealed class ChatStreamEvent {
  const ChatStreamEvent();

  static ChatStreamEvent? fromJson(Map<String, dynamic> json) {
    final type = _str(json['type']);
    switch (type) {
      case 'message_start':
        return ChatMessageStartEvent(_str(json['conversation_id']));
      case 'tool_call':
        return ChatToolCallEvent(_str(json['tool_name']), _map(json['input']));
      case 'tool_result':
        return ChatToolResultEvent(_str(json['tool_name']), _map(json['result']));
      case 'image':
        return ChatImageEvent(
          _str(json['image_url']),
          _str(json['alt_text'], 'Koç görseli'),
        );
      case 'approval_required':
        return ChatApprovalRequiredEvent(
          approvalId: _str(json['approval_id']),
          toolName: _str(json['tool_name']),
          actionLabel: _str(json['action_label']),
          summary: _str(json['summary']),
          details: _list(json['details']).map((e) => _str(e)).toList(),
          input: _map(json['input']),
        );
      case 'delta':
        return ChatDeltaEvent(_str(json['content']));
      case 'done':
        return ChatDoneEvent(_str(json['conversation_id']));
      default:
        return null;
    }
  }
}

class ChatMessageStartEvent extends ChatStreamEvent {
  const ChatMessageStartEvent(this.conversationId);
  final String conversationId;
}

class ChatToolCallEvent extends ChatStreamEvent {
  const ChatToolCallEvent(this.toolName, this.input);
  final String toolName;
  final Map<String, dynamic> input;
}

class ChatToolResultEvent extends ChatStreamEvent {
  const ChatToolResultEvent(this.toolName, this.result);
  final String toolName;
  final Map<String, dynamic> result;
}

class ChatImageEvent extends ChatStreamEvent {
  const ChatImageEvent(this.imageUrl, this.altText);
  final String imageUrl;
  final String altText;
}

class ChatApprovalRequiredEvent extends ChatStreamEvent {
  const ChatApprovalRequiredEvent({
    required this.approvalId,
    required this.toolName,
    required this.actionLabel,
    required this.summary,
    required this.details,
    required this.input,
  });

  final String approvalId;
  final String toolName;
  final String actionLabel;
  final String summary;
  final List<String> details;
  final Map<String, dynamic> input;
}

class ChatDeltaEvent extends ChatStreamEvent {
  const ChatDeltaEvent(this.content);
  final String content;
}

class ChatDoneEvent extends ChatStreamEvent {
  const ChatDoneEvent(this.conversationId);
  final String conversationId;
}

@immutable
class ApprovalRequestItem {
  const ApprovalRequestItem({
    required this.approvalId,
    required this.toolName,
    required this.actionLabel,
    required this.summary,
    required this.details,
    required this.input,
    this.status = 'pending',
  });

  final String approvalId;
  final String toolName;
  final String actionLabel;
  final String summary;
  final List<String> details;
  final Map<String, dynamic> input;
  final String status; // pending | approved | rejected

  ApprovalRequestItem copyWith({String? status}) => ApprovalRequestItem(
    approvalId: approvalId,
    toolName: toolName,
    actionLabel: actionLabel,
    summary: summary,
    details: details,
    input: input,
    status: status ?? this.status,
  );
}
