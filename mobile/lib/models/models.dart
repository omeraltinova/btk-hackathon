import 'dart:convert';

enum UserRole {
  parent('parent'),
  child('child'),
  individual('individual');

  const UserRole(this.value);
  final String value;

  static UserRole fromString(String? raw) {
    switch (raw) {
      case 'parent':
        return UserRole.parent;
      case 'child':
        return UserRole.child;
      default:
        return UserRole.individual;
    }
  }
}

enum AgeStatus {
  minor('minor'),
  adult('adult');

  const AgeStatus(this.value);
  final String value;

  static AgeStatus? fromString(String? raw) {
    if (raw == 'minor') return AgeStatus.minor;
    if (raw == 'adult') return AgeStatus.adult;
    return null;
  }

  String get labelTR => this == AgeStatus.minor ? '18 yaş altı' : 'Yetişkin';
}

enum FinanceLevel {
  beginner('beginner'),
  intermediate('intermediate'),
  advanced('advanced'),
  child('child');

  const FinanceLevel(this.value);
  final String value;

  static FinanceLevel fromString(String? raw) {
    switch (raw) {
      case 'intermediate':
        return FinanceLevel.intermediate;
      case 'advanced':
        return FinanceLevel.advanced;
      case 'child':
        return FinanceLevel.child;
      default:
        return FinanceLevel.beginner;
    }
  }

  String get labelTR {
    switch (this) {
      case FinanceLevel.child:
        return 'Çocuk koç dili';
      case FinanceLevel.beginner:
        return 'Başlangıç';
      case FinanceLevel.intermediate:
        return 'Orta';
      case FinanceLevel.advanced:
        return 'İleri';
    }
  }
}

enum TransactionType {
  income('income'),
  expense('expense');

  const TransactionType(this.value);
  final String value;

  static TransactionType fromString(String? raw) =>
      raw == 'income' ? TransactionType.income : TransactionType.expense;

  String get labelTR => this == TransactionType.income ? 'Gelir' : 'Gider';
}

enum TransactionSource {
  manual('manual'),
  receipt('receipt'),
  recurring('recurring');

  const TransactionSource(this.value);
  final String value;

  static TransactionSource fromString(String? raw) {
    switch (raw) {
      case 'receipt':
        return TransactionSource.receipt;
      case 'recurring':
        return TransactionSource.recurring;
      default:
        return TransactionSource.manual;
    }
  }

  String get labelTR {
    switch (this) {
      case TransactionSource.receipt:
        return 'Fiş OCR';
      case TransactionSource.recurring:
        return 'Tekrarlayan';
      case TransactionSource.manual:
        return 'Manuel';
    }
  }
}

enum BillingCycle {
  weekly('weekly'),
  monthly('monthly'),
  yearly('yearly'),
  custom('custom');

  const BillingCycle(this.value);
  final String value;

  static BillingCycle fromString(String? raw) {
    switch (raw) {
      case 'weekly':
        return BillingCycle.weekly;
      case 'yearly':
        return BillingCycle.yearly;
      case 'custom':
        return BillingCycle.custom;
      default:
        return BillingCycle.monthly;
    }
  }
}

enum BillingUnit {
  day('day'),
  week('week'),
  month('month'),
  year('year');

  const BillingUnit(this.value);
  final String value;

  static BillingUnit fromString(String? raw) {
    switch (raw) {
      case 'day':
        return BillingUnit.day;
      case 'week':
        return BillingUnit.week;
      case 'year':
        return BillingUnit.year;
      default:
        return BillingUnit.month;
    }
  }

  String get labelTR {
    switch (this) {
      case BillingUnit.day:
        return 'gün';
      case BillingUnit.week:
        return 'hafta';
      case BillingUnit.month:
        return 'ay';
      case BillingUnit.year:
        return 'yıl';
    }
  }
}

enum InsightSeverity {
  info('info'),
  warning('warning'),
  critical('critical');

  const InsightSeverity(this.value);
  final String value;

  static InsightSeverity fromString(String? raw) {
    switch (raw) {
      case 'warning':
        return InsightSeverity.warning;
      case 'critical':
        return InsightSeverity.critical;
      default:
        return InsightSeverity.info;
    }
  }

  String get labelTR {
    switch (this) {
      case InsightSeverity.info:
        return 'Bilgi';
      case InsightSeverity.warning:
        return 'Dikkat';
      case InsightSeverity.critical:
        return 'Öncelikli';
    }
  }
}

enum SavingGoalType {
  expenseReduction('expense_reduction'),
  accumulation('accumulation');

  const SavingGoalType(this.value);
  final String value;

  static SavingGoalType fromString(String? raw) =>
      raw == 'accumulation'
          ? SavingGoalType.accumulation
          : SavingGoalType.expenseReduction;

  String get labelTR =>
      this == SavingGoalType.accumulation ? 'Birikim hedefi' : 'Tasarruf hedefi';
}

enum SavingGoalStatus {
  active('active'),
  paused('paused'),
  completed('completed');

  const SavingGoalStatus(this.value);
  final String value;

  static SavingGoalStatus fromString(String? raw) {
    switch (raw) {
      case 'paused':
        return SavingGoalStatus.paused;
      case 'completed':
        return SavingGoalStatus.completed;
      default:
        return SavingGoalStatus.active;
    }
  }

  String get labelTR {
    switch (this) {
      case SavingGoalStatus.active:
        return 'Aktif';
      case SavingGoalStatus.paused:
        return 'Duraklatıldı';
      case SavingGoalStatus.completed:
        return 'Tamamlandı';
    }
  }
}

enum EnvelopeStatus {
  good('good'),
  warning('warning'),
  over('over'),
  savings('savings');

  const EnvelopeStatus(this.value);
  final String value;

  static EnvelopeStatus fromString(String? raw) {
    switch (raw) {
      case 'warning':
        return EnvelopeStatus.warning;
      case 'over':
        return EnvelopeStatus.over;
      case 'savings':
        return EnvelopeStatus.savings;
      default:
        return EnvelopeStatus.good;
    }
  }

  String get labelTR {
    switch (this) {
      case EnvelopeStatus.good:
        return 'Rahat';
      case EnvelopeStatus.warning:
        return 'Dikkat';
      case EnvelopeStatus.over:
        return 'Aşıldı';
      case EnvelopeStatus.savings:
        return 'Birikim';
    }
  }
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
  final UserRole role;
  final String? parentId;
  final String? familyId;
  final String? birthDate;
  final int? age;
  final AgeStatus? ageStatus;
  final FinanceLevel financeLevel;
  final bool isDemo;

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: (json['id'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      role: UserRole.fromString(json['role']?.toString()),
      parentId: json['parent_id']?.toString(),
      familyId: json['family_id']?.toString(),
      birthDate: json['birth_date']?.toString(),
      age: json['age'] is num ? (json['age'] as num).toInt() : null,
      ageStatus: AgeStatus.fromString(json['age_status']?.toString()),
      financeLevel: FinanceLevel.fromString(json['finance_level']?.toString()),
      isDemo: json['is_demo'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'name': name,
        'role': role.value,
        'parent_id': parentId,
        'family_id': familyId,
        'birth_date': birthDate,
        'age': age,
        'age_status': ageStatus?.value,
        'finance_level': financeLevel.value,
        'is_demo': isDemo,
      };
}

class DemoAccount {
  const DemoAccount({
    required this.email,
    required this.name,
    required this.role,
    this.birthDate,
    this.age,
    this.ageStatus,
    required this.financeLevel,
    required this.summary,
  });

  final String email;
  final String name;
  final UserRole role;
  final String? birthDate;
  final int? age;
  final AgeStatus? ageStatus;
  final FinanceLevel financeLevel;
  final String summary;

  factory DemoAccount.fromJson(Map<String, dynamic> json) {
    return DemoAccount(
      email: (json['email'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      role: UserRole.fromString(json['role']?.toString()),
      birthDate: json['birth_date']?.toString(),
      age: json['age'] is num ? (json['age'] as num).toInt() : null,
      ageStatus: AgeStatus.fromString(json['age_status']?.toString()),
      financeLevel: FinanceLevel.fromString(json['finance_level']?.toString()),
      summary: (json['summary'] ?? '').toString(),
    );
  }
}

class TokenResponse {
  const TokenResponse({
    required this.accessToken,
    required this.tokenType,
    required this.user,
  });

  final String accessToken;
  final String tokenType;
  final AuthUser user;

  factory TokenResponse.fromJson(Map<String, dynamic> json) {
    return TokenResponse(
      accessToken: (json['access_token'] ?? '').toString(),
      tokenType: (json['token_type'] ?? 'bearer').toString(),
      user: AuthUser.fromJson(
        (json['user'] as Map<String, dynamic>?) ?? const <String, dynamic>{},
      ),
    );
  }

  Map<String, dynamic> toJson() => {
        'access_token': accessToken,
        'token_type': tokenType,
        'user': user.toJson(),
      };
}

class ActiveProfile {
  const ActiveProfile({
    required this.accessToken,
    required this.user,
  });

  final String accessToken;
  final AuthUser user;

  factory ActiveProfile.fromJson(Map<String, dynamic> json) {
    return ActiveProfile(
      accessToken: (json['accessToken'] ?? json['access_token'] ?? '').toString(),
      user: AuthUser.fromJson(
        (json['user'] as Map<String, dynamic>?) ?? const <String, dynamic>{},
      ),
    );
  }

  Map<String, dynamic> toJson() => {
        'accessToken': accessToken,
        'user': user.toJson(),
      };
}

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
  final String? userId;
  final String name;
  final String? icon;
  final String? parentId;
  final String? budgetMonthly;

  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      id: (json['id'] ?? '').toString(),
      userId: json['user_id']?.toString(),
      name: (json['name'] ?? '').toString(),
      icon: json['icon']?.toString(),
      parentId: json['parent_id']?.toString(),
      budgetMonthly: json['budget_monthly']?.toString(),
    );
  }
}

class EnvelopeItem {
  const EnvelopeItem({
    required this.slug,
    required this.name,
    required this.description,
    required this.envelopeType,
    this.categoryId,
    required this.categoryName,
    this.icon,
    required this.budgetMonthly,
    required this.spentAmount,
    required this.remainingAmount,
    required this.progressPercent,
    required this.dailySafeAmount,
    required this.status,
  });

  final String slug;
  final String name;
  final String description;
  final String envelopeType; // "expense" | "savings"
  final String? categoryId;
  final String categoryName;
  final String? icon;
  final String budgetMonthly;
  final String spentAmount;
  final String remainingAmount;
  final int progressPercent;
  final String dailySafeAmount;
  final EnvelopeStatus status;

  factory EnvelopeItem.fromJson(Map<String, dynamic> json) {
    return EnvelopeItem(
      slug: (json['slug'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      envelopeType: (json['envelope_type'] ?? 'expense').toString(),
      categoryId: json['category_id']?.toString(),
      categoryName: (json['category_name'] ?? '').toString(),
      icon: json['icon']?.toString(),
      budgetMonthly: (json['budget_monthly'] ?? '0.00').toString(),
      spentAmount: (json['spent_amount'] ?? '0.00').toString(),
      remainingAmount: (json['remaining_amount'] ?? '0.00').toString(),
      progressPercent: json['progress_percent'] is num
          ? (json['progress_percent'] as num).round()
          : 0,
      dailySafeAmount: (json['daily_safe_amount'] ?? '0.00').toString(),
      status: EnvelopeStatus.fromString(json['status']?.toString()),
    );
  }
}

class EnvelopeSummary {
  const EnvelopeSummary({
    required this.daysRemainingInMonth,
    required this.totalExpenseBudget,
    required this.totalExpenseSpent,
    required this.totalExpenseRemaining,
    required this.dailySafeLimit,
    required this.savingsTarget,
    required this.currentNetSavings,
    required this.savingsProgressPercent,
    required this.envelopes,
  });

  final int daysRemainingInMonth;
  final String totalExpenseBudget;
  final String totalExpenseSpent;
  final String totalExpenseRemaining;
  final String dailySafeLimit;
  final String savingsTarget;
  final String currentNetSavings;
  final int savingsProgressPercent;
  final List<EnvelopeItem> envelopes;

  factory EnvelopeSummary.fromJson(Map<String, dynamic> json) {
    final rawEnvelopes = json['envelopes'];
    return EnvelopeSummary(
      daysRemainingInMonth: json['days_remaining_in_month'] is num
          ? (json['days_remaining_in_month'] as num).toInt()
          : 1,
      totalExpenseBudget: (json['total_expense_budget'] ?? '0.00').toString(),
      totalExpenseSpent: (json['total_expense_spent'] ?? '0.00').toString(),
      totalExpenseRemaining: (json['total_expense_remaining'] ?? '0.00').toString(),
      dailySafeLimit: (json['daily_safe_limit'] ?? '0.00').toString(),
      savingsTarget: (json['savings_target'] ?? '0.00').toString(),
      currentNetSavings: (json['current_net_savings'] ?? '0.00').toString(),
      savingsProgressPercent: json['savings_progress_percent'] is num
          ? (json['savings_progress_percent'] as num).round()
          : 0,
      envelopes: rawEnvelopes is List
          ? rawEnvelopes
              .whereType<Map<String, dynamic>>()
              .map(EnvelopeItem.fromJson)
              .toList()
          : const <EnvelopeItem>[],
    );
  }
}

class BenchmarkComparison {
  const BenchmarkComparison({
    required this.slug,
    required this.categoryName,
    required this.typicalRangeMin,
    required this.typicalRangeMax,
    required this.userSpent,
    required this.ratioPercent,
    required this.status,
    required this.summary,
  });

  final String slug;
  final String categoryName;
  final String typicalRangeMin;
  final String typicalRangeMax;
  final String userSpent;
  final int ratioPercent;
  final String status; // "below" | "within" | "above"
  final String summary;

  factory BenchmarkComparison.fromJson(Map<String, dynamic> json) {
    return BenchmarkComparison(
      slug: (json['slug'] ?? '').toString(),
      categoryName: (json['category_name'] ?? '').toString(),
      typicalRangeMin: (json['typical_range_min'] ?? '0.00').toString(),
      typicalRangeMax: (json['typical_range_max'] ?? '0.00').toString(),
      userSpent: (json['user_spent'] ?? '0.00').toString(),
      ratioPercent:
          json['ratio_percent'] is num ? (json['ratio_percent'] as num).round() : 0,
      status: (json['status'] ?? 'within').toString(),
      summary: (json['summary'] ?? '').toString(),
    );
  }
}

class BenchmarksResponse {
  const BenchmarksResponse({
    required this.disclaimer,
    required this.items,
  });

  final String disclaimer;
  final List<BenchmarkComparison> items;

  factory BenchmarksResponse.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return BenchmarksResponse(
      disclaimer: (json['disclaimer'] ?? '').toString(),
      items: rawItems is List
          ? rawItems
              .whereType<Map<String, dynamic>>()
              .map(BenchmarkComparison.fromJson)
              .toList()
          : const <BenchmarkComparison>[],
    );
  }
}

class TransactionItem {
  const TransactionItem({
    required this.id,
    required this.userId,
    this.subscriptionId,
    required this.amount,
    required this.type,
    this.categoryId,
    this.description,
    this.merchant,
    required this.occurredAt,
    required this.source,
    required this.isDemo,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String? subscriptionId;
  final String amount;
  final TransactionType type;
  final String? categoryId;
  final String? description;
  final String? merchant;
  final String occurredAt;
  final TransactionSource source;
  final bool isDemo;
  final String createdAt;

  factory TransactionItem.fromJson(Map<String, dynamic> json) {
    return TransactionItem(
      id: (json['id'] ?? '').toString(),
      userId: (json['user_id'] ?? '').toString(),
      subscriptionId: json['subscription_id']?.toString(),
      amount: (json['amount'] ?? '0.00').toString(),
      type: TransactionType.fromString(json['type']?.toString()),
      categoryId: json['category_id']?.toString(),
      description: json['description']?.toString(),
      merchant: json['merchant']?.toString(),
      occurredAt: (json['occurred_at'] ?? '').toString(),
      source: TransactionSource.fromString(json['source']?.toString()),
      isDemo: json['is_demo'] == true,
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}

class SubscriptionItem {
  const SubscriptionItem({
    required this.id,
    required this.userId,
    required this.name,
    required this.type,
    required this.amount,
    required this.billingCycle,
    required this.billingInterval,
    required this.billingUnit,
    this.nextBillingDate,
    this.categoryId,
    required this.isActive,
    this.lastUsedScore,
    required this.isDemo,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String name;
  final TransactionType type;
  final String amount;
  final BillingCycle billingCycle;
  final int billingInterval;
  final BillingUnit billingUnit;
  final String? nextBillingDate;
  final String? categoryId;
  final bool isActive;
  final double? lastUsedScore;
  final bool isDemo;
  final String createdAt;

  factory SubscriptionItem.fromJson(Map<String, dynamic> json) {
    return SubscriptionItem(
      id: (json['id'] ?? '').toString(),
      userId: (json['user_id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      type: TransactionType.fromString(json['type']?.toString()),
      amount: (json['amount'] ?? '0.00').toString(),
      billingCycle: BillingCycle.fromString(json['billing_cycle']?.toString()),
      billingInterval: json['billing_interval'] is num
          ? (json['billing_interval'] as num).toInt()
          : 1,
      billingUnit: BillingUnit.fromString(json['billing_unit']?.toString()),
      nextBillingDate: json['next_billing_date']?.toString(),
      categoryId: json['category_id']?.toString(),
      isActive: json['is_active'] != false,
      lastUsedScore: json['last_used_score'] is num
          ? (json['last_used_score'] as num).toDouble()
          : null,
      isDemo: json['is_demo'] == true,
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}

class ReceiptLineItem {
  const ReceiptLineItem({
    required this.name,
    required this.price,
    required this.qty,
  });

  final String name;
  final String price;
  final int qty;

  factory ReceiptLineItem.fromJson(Map<String, dynamic> json) {
    return ReceiptLineItem(
      name: (json['name'] ?? 'Ürün').toString(),
      price: (json['price'] ?? '0.00').toString(),
      qty: json['qty'] is num ? (json['qty'] as num).toInt() : 1,
    );
  }
}

class ReceiptItem {
  const ReceiptItem({
    required this.id,
    required this.userId,
    this.transactionId,
    required this.imageUrl,
    this.ocrConfidence,
    this.merchant,
    this.totalAmount,
    this.occurredAt,
    this.suggestedCategoryId,
    this.suggestedCategoryName,
    required this.items,
    required this.isDemo,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String? transactionId;
  final String imageUrl;
  final String? ocrConfidence;
  final String? merchant;
  final String? totalAmount;
  final String? occurredAt;
  final String? suggestedCategoryId;
  final String? suggestedCategoryName;
  final List<ReceiptLineItem> items;
  final bool isDemo;
  final String createdAt;

  factory ReceiptItem.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return ReceiptItem(
      id: (json['id'] ?? '').toString(),
      userId: (json['user_id'] ?? '').toString(),
      transactionId: json['transaction_id']?.toString(),
      imageUrl: (json['image_url'] ?? '').toString(),
      ocrConfidence: json['ocr_confidence']?.toString(),
      merchant: json['merchant']?.toString(),
      totalAmount: json['total_amount']?.toString(),
      occurredAt: json['occurred_at']?.toString(),
      suggestedCategoryId: json['suggested_category_id']?.toString(),
      suggestedCategoryName: json['suggested_category_name']?.toString(),
      items: rawItems is List
          ? rawItems
              .whereType<Map<String, dynamic>>()
              .map(ReceiptLineItem.fromJson)
              .toList()
          : const <ReceiptLineItem>[],
      isDemo: json['is_demo'] == true,
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}

class ProactiveInsight {
  const ProactiveInsight({
    required this.id,
    required this.userId,
    required this.insightType,
    required this.title,
    required this.content,
    this.actionLabel,
    required this.severity,
    required this.isDismissed,
    required this.isDemo,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String insightType;
  final String title;
  final String content;
  final String? actionLabel;
  final InsightSeverity severity;
  final bool isDismissed;
  final bool isDemo;
  final String createdAt;

  factory ProactiveInsight.fromJson(Map<String, dynamic> json) {
    return ProactiveInsight(
      id: (json['id'] ?? '').toString(),
      userId: (json['user_id'] ?? '').toString(),
      insightType: (json['insight_type'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      content: (json['content'] ?? '').toString(),
      actionLabel: json['action_label']?.toString(),
      severity: InsightSeverity.fromString(json['severity']?.toString()),
      isDismissed: json['is_dismissed'] == true,
      isDemo: json['is_demo'] == true,
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}

class SavingGoalProgress {
  const SavingGoalProgress({
    required this.id,
    required this.userId,
    required this.goalType,
    this.categoryId,
    required this.categoryName,
    this.categoryIcon,
    required this.title,
    required this.reductionPercent,
    required this.baselineMonthlyAmount,
    required this.targetMonthlyAmount,
    required this.monthlySavingTarget,
    required this.currentMonthSpent,
    required this.remainingThisMonth,
    required this.estimatedSavedThisMonth,
    required this.targetAmount,
    required this.currentAmount,
    required this.remainingTargetAmount,
    required this.monthlyContribution,
    this.targetDate,
    this.monthsRemaining,
    required this.progressPercent,
    required this.isOnTrack,
    required this.tactics,
    this.notes,
    required this.status,
    required this.isDemo,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final SavingGoalType goalType;
  final String? categoryId;
  final String categoryName;
  final String? categoryIcon;
  final String title;
  final int reductionPercent;
  final String baselineMonthlyAmount;
  final String targetMonthlyAmount;
  final String monthlySavingTarget;
  final String currentMonthSpent;
  final String remainingThisMonth;
  final String estimatedSavedThisMonth;
  final String targetAmount;
  final String currentAmount;
  final String remainingTargetAmount;
  final String monthlyContribution;
  final String? targetDate;
  final int? monthsRemaining;
  final int progressPercent;
  final bool isOnTrack;
  final List<String> tactics;
  final String? notes;
  final SavingGoalStatus status;
  final bool isDemo;
  final String createdAt;
  final String updatedAt;

  factory SavingGoalProgress.fromJson(Map<String, dynamic> json) {
    final rawTactics = json['tactics'];
    return SavingGoalProgress(
      id: (json['id'] ?? '').toString(),
      userId: (json['user_id'] ?? '').toString(),
      goalType: SavingGoalType.fromString(json['goal_type']?.toString()),
      categoryId: json['category_id']?.toString(),
      categoryName: (json['category_name'] ?? '').toString(),
      categoryIcon: json['category_icon']?.toString(),
      title: (json['title'] ?? '').toString(),
      reductionPercent: json['reduction_percent'] is num
          ? (json['reduction_percent'] as num).toInt()
          : 10,
      baselineMonthlyAmount:
          (json['baseline_monthly_amount'] ?? '0.00').toString(),
      targetMonthlyAmount: (json['target_monthly_amount'] ?? '0.00').toString(),
      monthlySavingTarget: (json['monthly_saving_target'] ?? '0.00').toString(),
      currentMonthSpent: (json['current_month_spent'] ?? '0.00').toString(),
      remainingThisMonth: (json['remaining_this_month'] ?? '0.00').toString(),
      estimatedSavedThisMonth:
          (json['estimated_saved_this_month'] ?? '0.00').toString(),
      targetAmount: (json['target_amount'] ?? '0.00').toString(),
      currentAmount: (json['current_amount'] ?? '0.00').toString(),
      remainingTargetAmount:
          (json['remaining_target_amount'] ?? '0.00').toString(),
      monthlyContribution: (json['monthly_contribution'] ?? '0.00').toString(),
      targetDate: json['target_date']?.toString(),
      monthsRemaining: json['months_remaining'] is num
          ? (json['months_remaining'] as num).toInt()
          : null,
      progressPercent: json['progress_percent'] is num
          ? (json['progress_percent'] as num).round()
          : 0,
      isOnTrack: json['is_on_track'] == true,
      tactics: rawTactics is List
          ? rawTactics.map((item) => item.toString()).toList()
          : const <String>[],
      notes: json['notes']?.toString(),
      status: SavingGoalStatus.fromString(json['status']?.toString()),
      isDemo: json['is_demo'] == true,
      createdAt: (json['created_at'] ?? '').toString(),
      updatedAt: (json['updated_at'] ?? '').toString(),
    );
  }
}

class FamilyMember {
  const FamilyMember({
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
  final UserRole role;
  final String? parentId;
  final String? familyId;
  final String? birthDate;
  final int? age;
  final AgeStatus? ageStatus;
  final FinanceLevel financeLevel;
  final bool isDemo;

  factory FamilyMember.fromJson(Map<String, dynamic> json) {
    return FamilyMember(
      id: (json['id'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      role: UserRole.fromString(json['role']?.toString()),
      parentId: json['parent_id']?.toString(),
      familyId: json['family_id']?.toString(),
      birthDate: json['birth_date']?.toString(),
      age: json['age'] is num ? (json['age'] as num).toInt() : null,
      ageStatus: AgeStatus.fromString(json['age_status']?.toString()),
      financeLevel: FinanceLevel.fromString(json['finance_level']?.toString()),
      isDemo: json['is_demo'] == true,
    );
  }
}

class FamilyMemberCategorySlice {
  const FamilyMemberCategorySlice({
    this.categoryId,
    required this.categoryName,
    required this.amount,
    required this.sharePercent,
  });

  final String? categoryId;
  final String categoryName;
  final String amount;
  final String sharePercent;

  factory FamilyMemberCategorySlice.fromJson(Map<String, dynamic> json) {
    return FamilyMemberCategorySlice(
      categoryId: json['category_id']?.toString(),
      categoryName: (json['category_name'] ?? '').toString(),
      amount: (json['amount'] ?? '0.00').toString(),
      sharePercent: (json['share_percent'] ?? '0').toString(),
    );
  }
}

class FamilyMemberFinance {
  const FamilyMemberFinance({
    required this.userId,
    required this.name,
    required this.role,
    this.birthDate,
    this.age,
    this.ageStatus,
    required this.financeLevel,
    required this.income,
    required this.expense,
    required this.balance,
    required this.expenseSharePercent,
    required this.transactionCount,
    required this.receiptTransactionCount,
    required this.recurringMonthly,
    required this.recurringCount,
    this.latestTransactionAt,
    this.latestTransactionMerchant,
    this.latestTransactionAmount,
    this.latestTransactionType,
    required this.categoryBreakdown,
  });

  final String userId;
  final String name;
  final UserRole role;
  final String? birthDate;
  final int? age;
  final AgeStatus? ageStatus;
  final FinanceLevel financeLevel;
  final String income;
  final String expense;
  final String balance;
  final String expenseSharePercent;
  final int transactionCount;
  final int receiptTransactionCount;
  final String recurringMonthly;
  final int recurringCount;
  final String? latestTransactionAt;
  final String? latestTransactionMerchant;
  final String? latestTransactionAmount;
  final TransactionType? latestTransactionType;
  final List<FamilyMemberCategorySlice> categoryBreakdown;

  factory FamilyMemberFinance.fromJson(Map<String, dynamic> json) {
    final rawBreakdown = json['category_breakdown'];
    return FamilyMemberFinance(
      userId: (json['user_id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      role: UserRole.fromString(json['role']?.toString()),
      birthDate: json['birth_date']?.toString(),
      age: json['age'] is num ? (json['age'] as num).toInt() : null,
      ageStatus: AgeStatus.fromString(json['age_status']?.toString()),
      financeLevel: FinanceLevel.fromString(json['finance_level']?.toString()),
      income: (json['income'] ?? '0.00').toString(),
      expense: (json['expense'] ?? '0.00').toString(),
      balance: (json['balance'] ?? '0.00').toString(),
      expenseSharePercent: (json['expense_share_percent'] ?? '0').toString(),
      transactionCount: json['transaction_count'] is num
          ? (json['transaction_count'] as num).toInt()
          : 0,
      receiptTransactionCount: json['receipt_transaction_count'] is num
          ? (json['receipt_transaction_count'] as num).toInt()
          : 0,
      recurringMonthly: (json['recurring_monthly'] ?? '0.00').toString(),
      recurringCount:
          json['recurring_count'] is num ? (json['recurring_count'] as num).toInt() : 0,
      latestTransactionAt: json['latest_transaction_at']?.toString(),
      latestTransactionMerchant: json['latest_transaction_merchant']?.toString(),
      latestTransactionAmount: json['latest_transaction_amount']?.toString(),
      latestTransactionType: json['latest_transaction_type'] != null
          ? TransactionType.fromString(json['latest_transaction_type'].toString())
          : null,
      categoryBreakdown: rawBreakdown is List
          ? rawBreakdown
              .whereType<Map<String, dynamic>>()
              .map(FamilyMemberCategorySlice.fromJson)
              .toList()
          : const <FamilyMemberCategorySlice>[],
    );
  }
}

class FamilyOverview {
  const FamilyOverview({
    required this.totalIncome,
    required this.totalExpense,
    required this.totalBalance,
    required this.totalRecurringMonthly,
    required this.members,
  });

  final String totalIncome;
  final String totalExpense;
  final String totalBalance;
  final String totalRecurringMonthly;
  final List<FamilyMemberFinance> members;

  factory FamilyOverview.fromJson(Map<String, dynamic> json) {
    final rawMembers = json['members'];
    return FamilyOverview(
      totalIncome: (json['total_income'] ?? '0.00').toString(),
      totalExpense: (json['total_expense'] ?? '0.00').toString(),
      totalBalance: (json['total_balance'] ?? '0.00').toString(),
      totalRecurringMonthly:
          (json['total_recurring_monthly'] ?? '0.00').toString(),
      members: rawMembers is List
          ? rawMembers
              .whereType<Map<String, dynamic>>()
              .map(FamilyMemberFinance.fromJson)
              .toList()
          : const <FamilyMemberFinance>[],
    );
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

  factory ChatChartPoint.fromJson(Map<String, dynamic> json) {
    return ChatChartPoint(
      label: (json['label'] ?? '').toString(),
      value: json['value'] is num ? (json['value'] as num).toDouble() : 0.0,
      valueFormatted: (json['value_formatted'] ?? '0,00 ₺').toString(),
      series: json['series']?.toString(),
    );
  }
}

class ChatChartSpec {
  const ChatChartSpec({
    required this.type,
    required this.title,
    this.subtitle,
    required this.unit,
    required this.data,
  });

  final String type; // "bar" | "pie" | "monthly"
  final String title;
  final String? subtitle;
  final String unit;
  final List<ChatChartPoint> data;

  factory ChatChartSpec.fromJson(Map<String, dynamic> json) {
    final rawData = json['data'];
    return ChatChartSpec(
      type: (json['type'] ?? 'bar').toString(),
      title: (json['title'] ?? '').toString(),
      subtitle: json['subtitle']?.toString(),
      unit: (json['unit'] ?? 'TRY').toString(),
      data: rawData is List
          ? rawData
              .whereType<Map<String, dynamic>>()
              .map(ChatChartPoint.fromJson)
              .toList()
          : const <ChatChartPoint>[],
    );
  }
}

class ChatAttachmentItem {
  const ChatAttachmentItem({
    required this.id,
    required this.type,
    this.chartSpec,
    this.imageUrl,
    this.altText,
    this.reportId,
    this.downloadUrl,
    this.filename,
    this.title,
    this.format,
  });

  final String id;
  final String type; // "chart" | "image" | "report"
  final ChatChartSpec? chartSpec;
  final String? imageUrl;
  final String? altText;
  final String? reportId;
  final String? downloadUrl;
  final String? filename;
  final String? title;
  final String? format;

  static ChatChartSpec? extractChart(Map<String, dynamic>? result) {
    if (result == null) return null;
    final rawChart = result['chart'];
    if (rawChart is! Map<String, dynamic>) return null;
    return ChatChartSpec.fromJson(rawChart);
  }

  static ChatAttachmentItem? extractReport(Map<String, dynamic>? result, String id) {
    if (result == null) return null;
    final reportId = result['report_id']?.toString();
    final downloadUrl = result['download_url']?.toString();
    final filename = result['filename']?.toString();
    if (reportId == null || downloadUrl == null || filename == null) return null;
    return ChatAttachmentItem(
      id: id,
      type: 'report',
      reportId: reportId,
      downloadUrl: downloadUrl,
      filename: filename,
      title: result['title']?.toString() ?? 'Aylık Koç Raporu',
      format: result['format']?.toString() ?? 'docx',
    );
  }

  static List<ChatAttachmentItem> fromHistoryAttachments(
    List<dynamic>? rawAttachments,
    String messageId,
  ) {
    if (rawAttachments == null) return const <ChatAttachmentItem>[];
    final items = <ChatAttachmentItem>[];
    for (var i = 0; i < rawAttachments.length; i++) {
      final raw = rawAttachments[i];
      if (raw is! Map<String, dynamic>) continue;
      final type = raw['type']?.toString();
      if (type == 'chart' && raw['spec'] is Map<String, dynamic>) {
        items.add(
          ChatAttachmentItem(
            id: '$messageId-chart-$i',
            type: 'chart',
            chartSpec:
                ChatChartSpec.fromJson(raw['spec'] as Map<String, dynamic>),
          ),
        );
      } else if (type == 'image' && raw['image_url'] != null) {
        items.add(
          ChatAttachmentItem(
            id: '$messageId-image-$i',
            type: 'image',
            imageUrl: raw['image_url'].toString(),
            altText: raw['alt_text']?.toString() ?? 'Finans kavramı görseli',
          ),
        );
      } else if (type == 'report' &&
          raw['report_id'] != null &&
          raw['download_url'] != null &&
          raw['filename'] != null) {
        items.add(
          ChatAttachmentItem(
            id: '$messageId-report-$i',
            type: 'report',
            reportId: raw['report_id'].toString(),
            downloadUrl: raw['download_url'].toString(),
            filename: raw['filename'].toString(),
            title: raw['title']?.toString() ?? 'Aylık Koç Raporu',
            format: raw['format']?.toString() ?? 'docx',
          ),
        );
      }
    }
    return items;
  }
}

class ApprovalRequestItem {
  const ApprovalRequestItem({
    required this.approvalId,
    required this.toolName,
    required this.actionLabel,
    required this.summary,
    required this.details,
    required this.input,
    required this.status,
  });

  final String approvalId;
  final String toolName;
  final String actionLabel;
  final String summary;
  final List<String> details;
  final Map<String, dynamic> input;
  final String status; // "pending" | "approved" | "rejected"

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

class ToolTraceItem {
  const ToolTraceItem({
    required this.id,
    required this.name,
    required this.status,
    required this.detail,
  });

  final String id;
  final String name;
  final String status; // "running" | "done"
  final String detail;

  ToolTraceItem copyWith({String? status, String? detail}) {
    return ToolTraceItem(
      id: id,
      name: name,
      status: status ?? this.status,
      detail: detail ?? this.detail,
    );
  }
}

class ChatMessageItem {
  const ChatMessageItem({
    required this.id,
    required this.role,
    required this.content,
    this.isStreaming = false,
    this.attachments = const <ChatAttachmentItem>[],
    this.approval,
  });

  final String id;
  final String role; // "user" | "assistant"
  final String content;
  final bool isStreaming;
  final List<ChatAttachmentItem> attachments;
  final ApprovalRequestItem? approval;

  ChatMessageItem copyWith({
    String? content,
    bool? isStreaming,
    List<ChatAttachmentItem>? attachments,
    ApprovalRequestItem? approval,
  }) {
    return ChatMessageItem(
      id: id,
      role: role,
      content: content ?? this.content,
      isStreaming: isStreaming ?? this.isStreaming,
      attachments: attachments ?? this.attachments,
      approval: approval ?? this.approval,
    );
  }
}

class ConversationListItem {
  const ConversationListItem({
    required this.id,
    required this.startedAt,
    this.lastMessageAt,
    required this.messageCount,
    required this.preview,
  });

  final String id;
  final String startedAt;
  final String? lastMessageAt;
  final int messageCount;
  final String preview;

  factory ConversationListItem.fromJson(Map<String, dynamic> json) {
    return ConversationListItem(
      id: (json['id'] ?? '').toString(),
      startedAt: (json['started_at'] ?? '').toString(),
      lastMessageAt: json['last_message_at']?.toString(),
      messageCount:
          json['message_count'] is num ? (json['message_count'] as num).toInt() : 0,
      preview: (json['preview'] ?? '').toString(),
    );
  }
}

class ConversationMessageItem {
  const ConversationMessageItem({
    required this.id,
    required this.role,
    required this.content,
    this.toolName,
    required this.attachments,
    required this.createdAt,
  });

  final String id;
  final String role; // "user" | "assistant" | "tool"
  final String content;
  final String? toolName;
  final List<ChatAttachmentItem> attachments;
  final String createdAt;

  factory ConversationMessageItem.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] ?? '').toString();
    return ConversationMessageItem(
      id: id,
      role: (json['role'] ?? 'user').toString(),
      content: (json['content'] ?? '').toString(),
      toolName: json['tool_name']?.toString(),
      attachments: ChatAttachmentItem.fromHistoryAttachments(
        json['attachments'] as List<dynamic>?,
        id,
      ),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}

class ConversationMessages {
  const ConversationMessages({
    required this.conversationId,
    required this.startedAt,
    required this.messages,
  });

  final String conversationId;
  final String startedAt;
  final List<ConversationMessageItem> messages;

  factory ConversationMessages.fromJson(Map<String, dynamic> json) {
    final rawMessages = json['messages'];
    return ConversationMessages(
      conversationId: (json['conversation_id'] ?? '').toString(),
      startedAt: (json['started_at'] ?? '').toString(),
      messages: rawMessages is List
          ? rawMessages
              .whereType<Map<String, dynamic>>()
              .map(ConversationMessageItem.fromJson)
              .toList()
          : const <ConversationMessageItem>[],
    );
  }
}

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
    final rawValue = json['value'];
    return MemoryEntry(
      key: (json['key'] ?? '').toString(),
      value: rawValue is Map<String, dynamic>
          ? rawValue
          : <String, dynamic>{'deger': rawValue?.toString() ?? ''},
      updatedAt: (json['updated_at'] ?? '').toString(),
    );
  }

  String get formattedJson =>
      const JsonEncoder.withIndent('  ').convert(value);
}

class VoiceSessionResponse {
  const VoiceSessionResponse({
    required this.provider,
    required this.mode,
    this.model,
    this.voiceName,
    this.ephemeralToken,
  });

  final String provider; // "gemini" | "openrouter"
  final String mode; // "realtime" | "cascade"
  final String? model;
  final String? voiceName;
  final String? ephemeralToken;

  factory VoiceSessionResponse.fromJson(Map<String, dynamic> json) {
    return VoiceSessionResponse(
      provider: (json['provider'] ?? 'openrouter').toString(),
      mode: (json['mode'] ?? 'cascade').toString(),
      model: json['model']?.toString(),
      voiceName: json['voice_name']?.toString(),
      ephemeralToken: json['ephemeral_token']?.toString(),
    );
  }
}

class PendingChatMessage {
  const PendingChatMessage({
    required this.message,
    required this.source,
    this.title,
    this.startNew = false,
  });

  final String message;
  final String source;
  final String? title;
  final bool startNew;
}
