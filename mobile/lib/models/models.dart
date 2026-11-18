// Typed data models mirroring FastAPI schemas and `frontend/lib/types.ts`.
// Money fields stay exact decimal strings (never binary float arithmetic);
// kuruş integer helpers in `core/formatters.dart` perform exact arithmetic.

enum UserRole {
  parent('parent', 'Ebeveyn'),
  child('child', 'Çocuk'),
  individual('individual', 'Bireysel');

  const UserRole(this.apiValue, this.labelTr);
  final String apiValue;
  final String labelTr;

  static UserRole fromJson(Object? raw) {
    return switch (raw) {
      'parent' => UserRole.parent,
      'child' => UserRole.child,
      _ => UserRole.individual,
    };
  }
}

enum FinanceLevel {
  beginner('beginner', 'Başlangıç'),
  intermediate('intermediate', 'Orta'),
  advanced('advanced', 'İleri'),
  child('child', 'Çocuk koç dili');

  const FinanceLevel(this.apiValue, this.labelTr);
  final String apiValue;
  final String labelTr;

  static FinanceLevel fromJson(Object? raw) {
    return switch (raw) {
      'intermediate' => FinanceLevel.intermediate,
      'advanced' => FinanceLevel.advanced,
      'child' => FinanceLevel.child,
      _ => FinanceLevel.beginner,
    };
  }
}

enum AgeStatus {
  minor('minor', '18 yaş altı'),
  adult('adult', 'Yetişkin');

  const AgeStatus(this.apiValue, this.labelTr);
  final String apiValue;
  final String labelTr;

  static AgeStatus? fromJson(Object? raw) {
    return switch (raw) {
      'minor' => AgeStatus.minor,
      'adult' => AgeStatus.adult,
      _ => null,
    };
  }
}

enum TransactionType {
  income('income', 'Gelir'),
  expense('expense', 'Gider');

  const TransactionType(this.apiValue, this.labelTr);
  final String apiValue;
  final String labelTr;

  static TransactionType fromJson(Object? raw) {
    return raw == 'income' ? TransactionType.income : TransactionType.expense;
  }
}

enum TransactionSource {
  manual('manual', 'Manuel'),
  receiptOcr('receipt_ocr', 'Fiş OCR'),
  recurring('recurring', 'Tekrarlayan');

  const TransactionSource(this.apiValue, this.labelTr);
  final String apiValue;
  final String labelTr;

  static TransactionSource fromJson(Object? raw) {
    return switch (raw) {
      'receipt_ocr' => TransactionSource.receiptOcr,
      'recurring' => TransactionSource.recurring,
      _ => TransactionSource.manual,
    };
  }
}

enum BillingCycle {
  weekly('weekly', 'Haftalık'),
  monthly('monthly', 'Aylık'),
  yearly('yearly', 'Yıllık'),
  custom('custom', 'Özel');

  const BillingCycle(this.apiValue, this.labelTr);
  final String apiValue;
  final String labelTr;

  static BillingCycle fromJson(Object? raw) {
    return switch (raw) {
      'weekly' => BillingCycle.weekly,
      'yearly' => BillingCycle.yearly,
      'custom' => BillingCycle.custom,
      _ => BillingCycle.monthly,
    };
  }
}

enum RecurrenceUnit {
  day('day', 'Gün'),
  week('week', 'Hafta'),
  month('month', 'Ay'),
  year('year', 'Yıl');

  const RecurrenceUnit(this.apiValue, this.labelTr);
  final String apiValue;
  final String labelTr;

  static RecurrenceUnit fromJson(Object? raw) {
    return switch (raw) {
      'day' => RecurrenceUnit.day,
      'week' => RecurrenceUnit.week,
      'year' => RecurrenceUnit.year,
      _ => RecurrenceUnit.month,
    };
  }
}

enum InsightSeverity {
  info('info', 'Bilgi', 'Proaktif koç'),
  warning('warning', 'Dikkat', 'Dikkat'),
  critical('critical', 'Öncelikli', 'Öncelikli uyarı');

  const InsightSeverity(this.apiValue, this.bellLabel, this.bannerLabel);
  final String apiValue;
  final String bellLabel;
  final String bannerLabel;

  static InsightSeverity fromJson(Object? raw) {
    return switch (raw) {
      'warning' => InsightSeverity.warning,
      'critical' => InsightSeverity.critical,
      _ => InsightSeverity.info,
    };
  }
}

String _asString(Object? value, [String fallback = '']) {
  if (value is String) return value;
  if (value is num || value is bool) return value.toString();
  return fallback;
}

String? _asNullableString(Object? value) {
  if (value == null) return null;
  if (value is String) return value;
  if (value is num || value is bool) return value.toString();
  return null;
}

int? _asNullableInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

Map<String, Object?> _asMap(Object? value) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return value.map((Object? k, Object? v) => MapEntry(k.toString(), v));
  }
  return const <String, Object?>{};
}

List<Object?> _asList(Object? value) {
  if (value is List<Object?>) return value;
  if (value is List) return List<Object?>.from(value);
  return const <Object?>[];
}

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

  factory AuthUser.fromJson(Map<String, Object?> json) {
    return AuthUser(
      id: _asString(json['id']),
      email: _asString(json['email']),
      name: _asString(json['name']),
      role: UserRole.fromJson(json['role']),
      parentId: _asNullableString(json['parent_id']),
      familyId: _asNullableString(json['family_id']),
      birthDate: _asNullableString(json['birth_date']),
      age: _asNullableInt(json['age']),
      ageStatus: AgeStatus.fromJson(json['age_status']),
      financeLevel: FinanceLevel.fromJson(json['finance_level']),
      isDemo: json['is_demo'] == true,
    );
  }

  final String id;
  final String email;
  final String name;
  final UserRole role;
  final String? parentId;
  final String? familyId;
  final String? birthDate;
  final int? age;
  final AgeStatus? ageStatus;
  final FinanceLevel financeLevel;
  final bool isDemo;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'email': email,
    'name': name,
    'role': role.apiValue,
    'parent_id': parentId,
    'family_id': familyId,
    'birth_date': birthDate,
    'age': age,
    'age_status': ageStatus?.apiValue,
    'finance_level': financeLevel.apiValue,
    'is_demo': isDemo,
  };
}

class TokenResponse {
  const TokenResponse({
    required this.accessToken,
    required this.tokenType,
    required this.expiresInDays,
    required this.user,
  });

  factory TokenResponse.fromJson(Map<String, Object?> json) {
    return TokenResponse(
      accessToken: _asString(json['access_token']),
      tokenType: _asString(json['token_type'], 'bearer'),
      expiresInDays: _asNullableInt(json['expires_in_days']) ?? 7,
      user: AuthUser.fromJson(_asMap(json['user'])),
    );
  }

  final String accessToken;
  final String tokenType;
  final int expiresInDays;
  final AuthUser user;
}

class DemoAccount {
  const DemoAccount({
    required this.email,
    required this.password,
    required this.name,
    required this.role,
    required this.age,
    required this.ageStatus,
    required this.financeLevel,
    required this.familyLabel,
    required this.tagline,
  });

  factory DemoAccount.fromJson(Map<String, Object?> json) {
    return DemoAccount(
      email: _asString(json['email']),
      password: _asString(json['password']),
      name: _asString(json['name']),
      role: UserRole.fromJson(json['role']),
      age: _asNullableInt(json['age']),
      ageStatus: AgeStatus.fromJson(json['age_status']),
      financeLevel: FinanceLevel.fromJson(json['finance_level']),
      familyLabel: _asNullableString(json['family_label']),
      tagline: _asString(json['tagline']),
    );
  }

  final String email;
  final String password;
  final String name;
  final UserRole role;
  final int? age;
  final AgeStatus? ageStatus;
  final FinanceLevel financeLevel;
  final String? familyLabel;
  final String tagline;
}

class Category {
  const Category({
    required this.id,
    required this.userId,
    required this.name,
    required this.icon,
    required this.parentId,
    required this.budgetMonthly,
  });

  factory Category.fromJson(Map<String, Object?> json) {
    return Category(
      id: _asString(json['id']),
      userId: _asNullableString(json['user_id']),
      name: _asString(json['name']),
      icon: _asNullableString(json['icon']),
      parentId: _asNullableString(json['parent_id']),
      budgetMonthly: _asNullableString(json['budget_monthly']),
    );
  }

  final String id;
  final String? userId;
  final String name;
  final String? icon;
  final String? parentId;
  final String? budgetMonthly;
}

class TransactionItem {
  const TransactionItem({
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

  factory TransactionItem.fromJson(Map<String, Object?> json) {
    return TransactionItem(
      id: _asString(json['id']),
      userId: _asString(json['user_id']),
      amount: _asString(json['amount'], '0.00'),
      type: TransactionType.fromJson(json['type']),
      categoryId: _asNullableString(json['category_id']),
      subscriptionId: _asNullableString(json['subscription_id']),
      description: _asNullableString(json['description']),
      merchant: _asNullableString(json['merchant']),
      occurredAt: _asString(json['occurred_at']),
      source: TransactionSource.fromJson(json['source']),
      receiptImageUrl: _asNullableString(json['receipt_image_url']),
    );
  }

  final String id;
  final String userId;
  final String amount;
  final TransactionType type;
  final String? categoryId;
  final String? subscriptionId;
  final String? description;
  final String? merchant;
  final String occurredAt;
  final TransactionSource source;
  final String? receiptImageUrl;
}

class ReceiptLineItem {
  const ReceiptLineItem({
    required this.name,
    required this.quantity,
    required this.amount,
  });

  factory ReceiptLineItem.fromJson(Map<String, Object?> json) {
    return ReceiptLineItem(
      name: _asString(json['name']),
      quantity: _asNullableString(json['quantity']),
      amount: _asNullableString(json['amount']),
    );
  }

  final String name;
  final String? quantity;
  final String? amount;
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

  factory ReceiptCandidate.fromJson(Map<String, Object?> json) {
    return ReceiptCandidate(
      merchant: _asNullableString(json['merchant']),
      amount: _asString(json['amount'], '0.00'),
      occurredAt: _asString(json['occurred_at']),
      categoryId: _asNullableString(json['category_id']),
      categoryName: _asNullableString(json['category_name']),
      description: _asString(json['description']),
      receiptImageUrl: _asString(json['receipt_image_url']),
      rawOcrData: _asMap(json['raw_ocr_data']),
      items: _asList(json['items'])
          .map((Object? e) => ReceiptLineItem.fromJson(_asMap(e)))
          .toList(),
      confidence: _asString(json['confidence'], '0'),
    );
  }

  final String? merchant;
  final String amount;
  final String occurredAt;
  final String? categoryId;
  final String? categoryName;
  final String description;
  final String receiptImageUrl;
  final Map<String, Object?> rawOcrData;
  final List<ReceiptLineItem> items;
  final String confidence;
}

class TransactionCategoryTotal {
  const TransactionCategoryTotal({
    required this.categoryId,
    required this.categoryName,
    required this.amount,
    required this.percentage,
  });

  factory TransactionCategoryTotal.fromJson(Map<String, Object?> json) {
    return TransactionCategoryTotal(
      categoryId: _asNullableString(json['category_id']),
      categoryName: _asString(json['category_name'], 'Kategorisiz'),
      amount: _asString(json['amount'], '0.00'),
      percentage: _asString(json['percentage'], '0'),
    );
  }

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

  factory TransactionRiskyCategory.fromJson(Map<String, Object?> json) {
    return TransactionRiskyCategory(
      slug: _asString(json['slug']),
      label: _asString(json['label']),
      categoryName: _asString(json['category_name']),
      budget: _asString(json['budget'], '0.00'),
      spent: _asString(json['spent'], '0.00'),
      remaining: _asString(json['remaining'], '0.00'),
      usedPercent: _asString(json['used_percent'], '0'),
    );
  }

  final String slug;
  final String label;
  final String categoryName;
  final String budget;
  final String spent;
  final String remaining;
  final String usedPercent;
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
    required this.usedPercent,
    required this.status,
    required this.isSavingsGoal,
    required this.isCustom,
  });

  factory TransactionBudgetEnvelope.fromJson(Map<String, Object?> json) {
    return TransactionBudgetEnvelope(
      slug: _asString(json['slug']),
      label: _asString(json['label']),
      categoryName: _asString(json['category_name']),
      budget: _asString(json['budget'], '0.00'),
      spent: _asString(json['spent'], '0.00'),
      remaining: _asString(json['remaining'], '0.00'),
      daysLeftInMonth: _asNullableInt(json['days_left_in_month']) ?? 0,
      safeDailyAmount: _asString(json['safe_daily_amount'], '0.00'),
      usedPercent: _asNullableString(json['used_percent']),
      status: switch (json['status']) {
        'over' => 'over',
        'watch' => 'watch',
        _ => 'safe',
      },
      isSavingsGoal: json['is_savings_goal'] == true,
      isCustom: json['is_custom'] == true,
    );
  }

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

  factory TransactionSummary.fromJson(Map<String, Object?> json) {
    final riskyRaw = json['risky_category'];
    return TransactionSummary(
      periodStart: _asString(json['period_start']),
      periodEnd: _asString(json['period_end']),
      income: _asString(json['income'], '0.00'),
      expense: _asString(json['expense'], '0.00'),
      balance: _asString(json['balance'], '0.00'),
      previousIncome: _asString(json['previous_income'], '0.00'),
      previousExpense: _asString(json['previous_expense'], '0.00'),
      incomeChangePercent: _asNullableString(json['income_change_percent']),
      expenseChangePercent: _asNullableString(json['expense_change_percent']),
      categoryTotals: _asList(json['category_totals'])
          .map((Object? e) => TransactionCategoryTotal.fromJson(_asMap(e)))
          .toList(),
      budgetedMonth: _asString(json['budgeted_month'], '0.00'),
      spentMonth: _asString(json['spent_month'], '0.00'),
      remainingBudget: _asString(json['remaining_budget'], '0.00'),
      riskyCategory: riskyRaw == null
          ? null
          : TransactionRiskyCategory.fromJson(_asMap(riskyRaw)),
      envelopes: _asList(json['envelopes'])
          .map((Object? e) => TransactionBudgetEnvelope.fromJson(_asMap(e)))
          .toList(),
    );
  }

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

  factory SavingGoal.fromJson(Map<String, Object?> json) {
    final strategyRaw = json['strategy'];
    return SavingGoal(
      id: _asString(json['id']),
      userId: _asString(json['user_id']),
      goalType: json['goal_type'] == 'accumulation'
          ? 'accumulation'
          : 'expense_reduction',
      categoryId: _asNullableString(json['category_id']),
      categoryName: _asString(json['category_name'], 'Genel'),
      title: _asString(json['title']),
      baselineAmount: _asString(json['baseline_amount'], '0.00'),
      targetSpendingAmount: _asString(json['target_spending_amount'], '0.00'),
      targetSavingAmount: _asString(json['target_saving_amount'], '0.00'),
      targetAmount: _asNullableString(json['target_amount']),
      currentAmount: _asString(json['current_amount'], '0.00'),
      monthlyContribution: _asNullableString(json['monthly_contribution']),
      startDate: _asString(json['start_date']),
      endDate: _asString(json['end_date']),
      status: switch (json['status']) {
        'completed' => 'completed',
        'paused' => 'paused',
        _ => 'active',
      },
      strategy: strategyRaw == null ? null : _asMap(strategyRaw),
      createdBy: json['created_by'] == 'agent' ? 'agent' : 'manual',
    );
  }

  final String id;
  final String userId;
  final String goalType; // 'accumulation' | 'expense_reduction'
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
  final String status; // 'active' | 'completed' | 'paused'
  final Map<String, Object?>? strategy;
  final String createdBy;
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

  factory SavingGoalProgress.fromJson(Map<String, Object?> json) {
    return SavingGoalProgress(
      goal: SavingGoal.fromJson(_asMap(json['goal'])),
      actualSpending: _asString(json['actual_spending'], '0.00'),
      savedAmount: _asString(json['saved_amount'], '0.00'),
      remainingLimit: _asString(json['remaining_limit'], '0.00'),
      remainingAmount: _asString(json['remaining_amount'], '0.00'),
      progressPercent: _asString(json['progress_percent'], '0'),
      expectedSpendingToDate: _asString(
        json['expected_spending_to_date'],
        '0.00',
      ),
      statusLabel: switch (json['status_label']) {
        'at_risk' => 'at_risk',
        'over_limit' => 'over_limit',
        'completed' => 'completed',
        _ => 'on_track',
      },
      tactics: _asList(json['tactics']).map(_asString).toList(),
    );
  }

  final SavingGoal goal;
  final String actualSpending;
  final String savedAmount;
  final String remainingLimit;
  final String remainingAmount;
  final String progressPercent;
  final String expectedSpendingToDate;
  final String
  statusLabel; // 'on_track' | 'at_risk' | 'over_limit' | 'completed'
  final List<String> tactics;
}

class SubscriptionItem {
  const SubscriptionItem({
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

  factory SubscriptionItem.fromJson(Map<String, Object?> json) {
    return SubscriptionItem(
      id: _asString(json['id']),
      userId: _asString(json['user_id']),
      name: _asString(json['name']),
      merchant: _asNullableString(json['merchant']),
      amount: _asString(json['amount'], '0.00'),
      type: TransactionType.fromJson(json['type']),
      billingCycle: BillingCycle.fromJson(json['billing_cycle']),
      recurrenceInterval: _asNullableInt(json['recurrence_interval']) ?? 1,
      recurrenceUnit: RecurrenceUnit.fromJson(json['recurrence_unit']),
      recurrenceLabel: _asString(json['recurrence_label']),
      nextBillingDate: _asNullableString(json['next_billing_date']),
      categoryId: _asNullableString(json['category_id']),
      isActive: json['is_active'] != false,
      detectedFromTransactions: json['detected_from_transactions'] == true,
      usageScore: _asNullableString(json['usage_score']),
      monthlyEquivalent: _asString(json['monthly_equivalent'], '0.00'),
    );
  }

  final String id;
  final String userId;
  final String name;
  final String? merchant;
  final String amount;
  final TransactionType type;
  final BillingCycle billingCycle;
  final int recurrenceInterval;
  final RecurrenceUnit recurrenceUnit;
  final String recurrenceLabel;
  final String? nextBillingDate;
  final String? categoryId;
  final bool isActive;
  final bool detectedFromTransactions;
  final String? usageScore;
  final String monthlyEquivalent;
}

class VoiceSessionResponse {
  const VoiceSessionResponse({
    required this.provider,
    required this.mode,
    required this.model,
    required this.voiceName,
    required this.ephemeralToken,
    required this.expiresAt,
  });

  factory VoiceSessionResponse.fromJson(Map<String, Object?> json) {
    return VoiceSessionResponse(
      provider: json['provider'] == 'openrouter' ? 'openrouter' : 'gemini',
      mode: json['mode'] == 'realtime' ? 'realtime' : 'cascade',
      model: _asNullableString(json['model']),
      voiceName: _asNullableString(json['voice_name']),
      ephemeralToken: _asNullableString(json['ephemeral_token']),
      expiresAt: _asNullableString(json['expires_at']),
    );
  }

  final String provider; // 'gemini' | 'openrouter'
  final String mode; // 'realtime' | 'cascade'
  final String? model;
  final String? voiceName;
  final String? ephemeralToken;
  final String? expiresAt;
}

enum ChatChartType {
  bar('bar'),
  pie('pie'),
  monthly('monthly');

  const ChatChartType(this.apiValue);
  final String apiValue;

  static ChatChartType? tryParse(Object? raw) {
    return switch (raw) {
      'bar' => ChatChartType.bar,
      'pie' => ChatChartType.pie,
      'monthly' => ChatChartType.monthly,
      _ => null,
    };
  }
}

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
}

class ChatChartSpec {
  const ChatChartSpec({
    required this.type,
    required this.title,
    required this.data,
    this.subtitle,
    this.valueLabel,
    this.currency,
  });

  static ChatChartSpec? tryExtract(Map<String, Object?> payload) {
    final candidateRaw = payload['chart'];
    if (candidateRaw is! Map) return null;
    final candidate = _asMap(candidateRaw);
    final type = ChatChartType.tryParse(candidate['type']);
    final title = candidate['title'];
    final dataRaw = candidate['data'];
    if (type == null || title is! String || dataRaw is! List) return null;

    final points = <ChatChartPoint>[];
    for (final entryRaw in dataRaw) {
      if (entryRaw is! Map) continue;
      final entry = _asMap(entryRaw);
      final label = entry['label'];
      final rawValue = entry['value'];
      final valueFormatted = entry['value_formatted'];
      double? value;
      if (rawValue is num) {
        value = rawValue.toDouble();
      } else if (rawValue is String) {
        value = double.tryParse(rawValue.replaceAll(',', '.'));
      }
      if (label is! String ||
          value == null ||
          !value.isFinite ||
          valueFormatted is! String) {
        continue;
      }
      points.add(
        ChatChartPoint(
          label: label,
          value: value,
          valueFormatted: valueFormatted,
          series: entry['series'] is String ? entry['series'] as String : null,
        ),
      );
    }
    if (points.isEmpty) return null;

    return ChatChartSpec(
      type: type,
      title: title,
      subtitle: candidate['subtitle'] is String
          ? candidate['subtitle'] as String
          : null,
      data: points,
      valueLabel: candidate['value_label'] is String
          ? candidate['value_label'] as String
          : null,
      currency: candidate['currency'] is String
          ? candidate['currency'] as String
          : null,
    );
  }

  final ChatChartType type;
  final String title;
  final String? subtitle;
  final List<ChatChartPoint> data;
  final String? valueLabel;
  final String? currency;
}

sealed class ChatAttachmentItem {
  const ChatAttachmentItem({required this.id});
  final String id;
}

class ChartChatAttachment extends ChatAttachmentItem {
  const ChartChatAttachment({required super.id, required this.spec});
  final ChatChartSpec spec;
}

class ImageChatAttachment extends ChatAttachmentItem {
  const ImageChatAttachment({
    required super.id,
    required this.imageUrl,
    required this.altText,
  });
  final String imageUrl;
  final String altText;
}

class ReportChatAttachment extends ChatAttachmentItem {
  const ReportChatAttachment({
    required super.id,
    required this.reportId,
    required this.downloadUrl,
    required this.filename,
    required this.title,
    required this.format,
  });

  static ReportChatAttachment? tryFromToolResult(
    String id,
    Map<String, Object?> result,
  ) {
    final reportId = result['report_id'];
    final downloadUrl = result['download_url'];
    final filename = result['filename'];
    if (reportId is! String || downloadUrl is! String || filename is! String) {
      return null;
    }
    return ReportChatAttachment(
      id: id,
      reportId: reportId,
      downloadUrl: downloadUrl,
      filename: filename,
      title: result['title'] is String
          ? result['title'] as String
          : 'Aylık Koç Raporu',
      format: result['format'] is String ? result['format'] as String : 'docx',
    );
  }

  final String reportId;
  final String downloadUrl;
  final String filename;
  final String title;
  final String format;
}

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
  final Map<String, Object?> input;
  final String status; // 'pending' | 'approved' | 'rejected'

  ApprovalRequestItem copyWith({String? status}) {
    return ApprovalRequestItem(
      approvalId: approvalId,
      toolName: toolName,
      actionLabel: actionLabel,
      summary: summary,
      details: details,
      input: input,
      status: status ?? this.status,
    );
  }
}

sealed class ChatStreamEvent {
  const ChatStreamEvent({required this.conversationId});
  final String conversationId;

  static ChatStreamEvent? tryParse(Map<String, Object?> json) {
    final type = json['type'];
    final conversationId = json['conversation_id'];
    if (type is! String || conversationId is! String) return null;

    switch (type) {
      case 'message_start':
        if (json['role'] != 'assistant') return null;
        return MessageStartEvent(conversationId: conversationId);
      case 'tool_call':
        final toolName = json['tool_name'];
        if (toolName is! String) return null;
        return ToolCallEvent(
          conversationId: conversationId,
          toolName: toolName,
          input: _asMap(json['input']),
        );
      case 'tool_result':
        final toolName = json['tool_name'];
        if (toolName is! String) return null;
        return ToolResultEvent(
          conversationId: conversationId,
          toolName: toolName,
          result: _asMap(json['result']),
        );
      case 'image':
        final imageUrl = json['image_url'];
        final altText = json['alt_text'];
        if (imageUrl is! String || altText is! String) return null;
        return ImageStreamEvent(
          conversationId: conversationId,
          imageUrl: imageUrl,
          altText: altText,
        );
      case 'approval_required':
        final approvalId = json['approval_id'];
        final toolName = json['tool_name'];
        final actionLabel = json['action_label'];
        final summary = json['summary'];
        if (approvalId is! String ||
            toolName is! String ||
            actionLabel is! String ||
            summary is! String) {
          return null;
        }
        return ApprovalRequiredEvent(
          conversationId: conversationId,
          approval: ApprovalRequestItem(
            approvalId: approvalId,
            toolName: toolName,
            actionLabel: actionLabel,
            summary: summary,
            details: _asList(json['details']).map(_asString).toList(),
            input: _asMap(json['input']),
          ),
        );
      case 'delta':
        final content = json['content'];
        if (content is! String) return null;
        return DeltaStreamEvent(
          conversationId: conversationId,
          content: content,
        );
      case 'done':
        return DoneStreamEvent(conversationId: conversationId);
      default:
        return null;
    }
  }
}

class MessageStartEvent extends ChatStreamEvent {
  const MessageStartEvent({required super.conversationId});
}

class ToolCallEvent extends ChatStreamEvent {
  const ToolCallEvent({
    required super.conversationId,
    required this.toolName,
    required this.input,
  });
  final String toolName;
  final Map<String, Object?> input;
}

class ToolResultEvent extends ChatStreamEvent {
  const ToolResultEvent({
    required super.conversationId,
    required this.toolName,
    required this.result,
  });
  final String toolName;
  final Map<String, Object?> result;
}

class ImageStreamEvent extends ChatStreamEvent {
  const ImageStreamEvent({
    required super.conversationId,
    required this.imageUrl,
    required this.altText,
  });
  final String imageUrl;
  final String altText;
}

class ApprovalRequiredEvent extends ChatStreamEvent {
  const ApprovalRequiredEvent({
    required super.conversationId,
    required this.approval,
  });
  final ApprovalRequestItem approval;
}

class DeltaStreamEvent extends ChatStreamEvent {
  const DeltaStreamEvent({
    required super.conversationId,
    required this.content,
  });
  final String content;
}

class DoneStreamEvent extends ChatStreamEvent {
  const DoneStreamEvent({required super.conversationId});
}

class FamilyMember {
  const FamilyMember({
    required this.user,
    required this.createdAt,
    required this.updatedAt,
  });

  factory FamilyMember.fromJson(Map<String, Object?> json) {
    return FamilyMember(
      user: AuthUser.fromJson(json),
      createdAt: _asString(json['created_at']),
      updatedAt: _asString(json['updated_at']),
    );
  }

  final AuthUser user;
  final String createdAt;
  final String updatedAt;
}

class FamilyMemberCategoryBreakdown {
  const FamilyMemberCategoryBreakdown({
    required this.categoryId,
    required this.categoryName,
    required this.amount,
    required this.sharePercent,
  });

  factory FamilyMemberCategoryBreakdown.fromJson(Map<String, Object?> json) {
    return FamilyMemberCategoryBreakdown(
      categoryId: _asNullableString(json['category_id']),
      categoryName: _asString(json['category_name'], 'Kategorisiz'),
      amount: _asString(json['amount'], '0.00'),
      sharePercent: _asString(json['share_percent'], '0'),
    );
  }

  final String? categoryId;
  final String categoryName;
  final String amount;
  final String sharePercent;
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

  factory FamilyMemberFinance.fromJson(Map<String, Object?> json) {
    final latestTypeRaw = json['latest_transaction_type'];
    return FamilyMemberFinance(
      userId: _asString(json['user_id']),
      name: _asString(json['name']),
      role: json['role'] == 'parent' ? UserRole.parent : UserRole.child,
      birthDate: _asNullableString(json['birth_date']),
      age: _asNullableInt(json['age']),
      ageStatus: AgeStatus.fromJson(json['age_status']),
      income: _asString(json['income'], '0.00'),
      expense: _asString(json['expense'], '0.00'),
      balance: _asString(json['balance'], '0.00'),
      expenseSharePercent: _asString(json['expense_share_percent'], '0'),
      recurringMonthly: _asString(json['recurring_monthly'], '0.00'),
      recurringCount: _asNullableInt(json['recurring_count']) ?? 0,
      transactionCount: _asNullableInt(json['transaction_count']) ?? 0,
      receiptTransactionCount:
          _asNullableInt(json['receipt_transaction_count']) ?? 0,
      latestTransactionAt: _asNullableString(json['latest_transaction_at']),
      latestTransactionMerchant: _asNullableString(
        json['latest_transaction_merchant'],
      ),
      latestTransactionAmount: _asNullableString(
        json['latest_transaction_amount'],
      ),
      latestTransactionType: latestTypeRaw == null
          ? null
          : TransactionType.fromJson(latestTypeRaw),
      categoryBreakdown: _asList(json['category_breakdown'])
          .map((Object? e) => FamilyMemberCategoryBreakdown.fromJson(_asMap(e)))
          .toList(),
    );
  }

  final String userId;
  final String name;
  final UserRole role;
  final String? birthDate;
  final int? age;
  final AgeStatus? ageStatus;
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
  final TransactionType? latestTransactionType;
  final List<FamilyMemberCategoryBreakdown> categoryBreakdown;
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

  factory FamilyOverview.fromJson(Map<String, Object?> json) {
    return FamilyOverview(
      periodStart: _asString(json['period_start']),
      periodEnd: _asString(json['period_end']),
      totalIncome: _asString(json['total_income'], '0.00'),
      totalExpense: _asString(json['total_expense'], '0.00'),
      totalBalance: _asString(json['total_balance'], '0.00'),
      totalRecurringMonthly: _asString(json['total_recurring_monthly'], '0.00'),
      members: _asList(json['members'])
          .map((Object? e) => FamilyMemberFinance.fromJson(_asMap(e)))
          .toList(),
    );
  }

  final String periodStart;
  final String periodEnd;
  final String totalIncome;
  final String totalExpense;
  final String totalBalance;
  final String totalRecurringMonthly;
  final List<FamilyMemberFinance> members;
}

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
    required this.updatedAt,
  });

  factory ProactiveInsight.fromJson(Map<String, Object?> json) {
    return ProactiveInsight(
      id: _asString(json['id']),
      userId: _asString(json['user_id']),
      insightType: _asString(json['insight_type']),
      title: _asString(json['title']),
      content: _asString(json['content']),
      severity: InsightSeverity.fromJson(json['severity']),
      actionLabel: _asNullableString(json['action_label']),
      isDismissed: json['is_dismissed'] == true,
      createdAt: _asString(json['created_at']),
      updatedAt: _asString(json['updated_at']),
    );
  }

  final String id;
  final String userId;
  final String insightType;
  final String title;
  final String content;
  final InsightSeverity severity;
  final String? actionLabel;
  final bool isDismissed;
  final String createdAt;
  final String updatedAt;
}

class ConversationListItem {
  const ConversationListItem({
    required this.id,
    required this.startedAt,
    required this.lastMessageAt,
    required this.messageCount,
    required this.preview,
  });

  factory ConversationListItem.fromJson(Map<String, Object?> json) {
    return ConversationListItem(
      id: _asString(json['id']),
      startedAt: _asString(json['started_at']),
      lastMessageAt: _asNullableString(json['last_message_at']),
      messageCount: _asNullableInt(json['message_count']) ?? 0,
      preview: _asNullableString(json['preview']),
    );
  }

  final String id;
  final String startedAt;
  final String? lastMessageAt;
  final int messageCount;
  final String? preview;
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

  factory ConversationMessage.fromJson(Map<String, Object?> json) {
    final msgId = _asString(json['id']);
    final rawAttachments = _asList(json['attachments']);
    final parsed = <ChatAttachmentItem>[];
    for (var i = 0; i < rawAttachments.length; i++) {
      final item = _asMap(rawAttachments[i]);
      final type = item['type'];
      if (type == 'chart' && item['chart'] is Map) {
        final spec = ChatChartSpec.tryExtract(<String, Object?>{
          'chart': _asMap(item['chart']),
        });
        if (spec != null) {
          parsed.add(ChartChatAttachment(id: '$msgId-chart-$i', spec: spec));
        }
      } else if (type == 'image' && item['image_url'] is String) {
        parsed.add(
          ImageChatAttachment(
            id: '$msgId-image-$i',
            imageUrl: item['image_url'] as String,
            altText:
                _asNullableString(item['alt_text']) ??
                'Finansal kavram görseli',
          ),
        );
      } else if (type == 'report' &&
          item['report_id'] is String &&
          item['download_url'] is String) {
        parsed.add(
          ReportChatAttachment(
            id: '$msgId-report-$i',
            reportId: item['report_id'] as String,
            downloadUrl: item['download_url'] as String,
            filename: _asString(item['filename'], 'cuzdan-kocu-rapor.docx'),
            title: _asNullableString(item['title']) ?? 'Aylık Koç Raporu',
            format: _asNullableString(item['format']) ?? 'docx',
          ),
        );
      }
    }

    return ConversationMessage(
      id: msgId,
      role: switch (json['role']) {
        'user' => 'user',
        'tool' => 'tool',
        _ => 'assistant',
      },
      content: _asString(json['content']),
      toolName: _asNullableString(json['tool_name']),
      createdAt: _asString(json['created_at']),
      attachments: parsed,
    );
  }

  final String id;
  final String role; // 'user' | 'assistant' | 'tool'
  final String content;
  final String? toolName;
  final String createdAt;
  final List<ChatAttachmentItem> attachments;
}

class ConversationMessages {
  const ConversationMessages({
    required this.conversationId,
    required this.startedAt,
    required this.messageCount,
    required this.messages,
  });

  factory ConversationMessages.fromJson(Map<String, Object?> json) {
    return ConversationMessages(
      conversationId: _asString(json['conversation_id']),
      startedAt: _asString(json['started_at']),
      messageCount: _asNullableInt(json['message_count']) ?? 0,
      messages: _asList(json['messages'])
          .map((Object? e) => ConversationMessage.fromJson(_asMap(e)))
          .toList(),
    );
  }

  final String conversationId;
  final String startedAt;
  final int messageCount;
  final List<ConversationMessage> messages;
}

class MemoryEntry {
  const MemoryEntry({
    required this.key,
    required this.value,
    required this.createdAt,
    required this.updatedAt,
  });

  factory MemoryEntry.fromJson(Map<String, Object?> json) {
    return MemoryEntry(
      key: _asString(json['key']),
      value: _asMap(json['value']),
      createdAt: _asString(json['created_at']),
      updatedAt: _asString(json['updated_at']),
    );
  }

  final String key;
  final Map<String, Object?> value;
  final String createdAt;
  final String updatedAt;
}
