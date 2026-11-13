import 'json.dart';

class SavingGoal {
  const SavingGoal({
    required this.id,
    required this.userId,
    required this.goalType,
    required this.title,
    required this.baselineAmount,
    required this.targetSpendingAmount,
    required this.targetSavingAmount,
    required this.currentAmount,
    required this.startDate,
    required this.endDate,
    required this.status,
    required this.createdBy,
    required this.categoryName,
    this.categoryId,
    this.targetAmount,
    this.monthlyContribution,
    this.strategy,
  });

  final String id;
  final String userId;
  final String goalType; // expense_reduction | accumulation
  final String title;
  final String baselineAmount;
  final String targetSpendingAmount;
  final String targetSavingAmount;
  final String currentAmount;
  final String startDate;
  final String endDate;
  final String status; // active | completed | paused
  final String createdBy; // manual | agent
  final String categoryName;
  final String? categoryId;
  final String? targetAmount;
  final String? monthlyContribution;
  final Map<String, dynamic>? strategy;

  bool get isAccumulation => goalType == 'accumulation';
  bool get isReduction => goalType == 'expense_reduction';
  bool get isActive => status == 'active';
  bool get isCompleted => status == 'completed';
  bool get isPaused => status == 'paused';

  String get typeLabel => isAccumulation ? 'Birikim hedefi' : 'Tasarruf hedefi';

  String get statusLabel {
    switch (status) {
      case 'completed':
        return 'Tamamlandı';
      case 'paused':
        return 'Duraklatıldı';
      default:
        return 'Aktif';
    }
  }

  double get progressRatio {
    if (isAccumulation) {
      final target = double.tryParse(targetAmount ?? '0') ?? 0;
      if (target <= 0) return 0;
      return ((double.tryParse(currentAmount) ?? 0) / target).clamp(0, 1);
    }
    final baseline = double.tryParse(baselineAmount) ?? 0;
    final target = double.tryParse(targetSpendingAmount) ?? 0;
    if (baseline <= 0) return 0;
    return ((baseline - target) / baseline).clamp(0, 1);
  }

  factory SavingGoal.fromJson(Map<String, dynamic> json) => SavingGoal(
    id: asString(json['id']),
    userId: asString(json['user_id']),
    goalType: asString(json['goal_type'], fallback: 'expense_reduction'),
    title: asString(json['title']),
    baselineAmount: asString(json['baseline_amount'], fallback: '0'),
    targetSpendingAmount: asString(
      json['target_spending_amount'],
      fallback: '0',
    ),
    targetSavingAmount: asString(json['target_saving_amount'], fallback: '0'),
    currentAmount: asString(json['current_amount'], fallback: '0'),
    startDate: asString(json['start_date']),
    endDate: asString(json['end_date']),
    status: asString(json['status'], fallback: 'active'),
    createdBy: asString(json['created_by'], fallback: 'manual'),
    categoryName: asString(json['category_name'], fallback: 'Kategorisiz'),
    categoryId: asStringOrNull(json['category_id']),
    targetAmount: asStringOrNull(json['target_amount']),
    monthlyContribution: asStringOrNull(json['monthly_contribution']),
    strategy: json['strategy'] == null ? null : asMap(json['strategy']),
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

  String get statusText {
    switch (statusLabel) {
      case 'on_track':
        return 'Yolunda';
      case 'at_risk':
        return 'Dikkat';
      case 'over_limit':
        return 'Limit aşıldı';
      case 'completed':
        return 'Tamamlandı';
      default:
        return statusLabel;
    }
  }

  factory SavingGoalProgress.fromJson(Map<String, dynamic> json) =>
      SavingGoalProgress(
        goal: SavingGoal.fromJson(asMap(json['goal'])),
        actualSpending: asString(json['actual_spending'], fallback: '0'),
        savedAmount: asString(json['saved_amount'], fallback: '0'),
        remainingLimit: asString(json['remaining_limit'], fallback: '0'),
        remainingAmount: asString(json['remaining_amount'], fallback: '0'),
        progressPercent: asString(json['progress_percent'], fallback: '0'),
        expectedSpendingToDate: asString(
          json['expected_spending_to_date'],
          fallback: '0',
        ),
        statusLabel: asString(json['status_label'], fallback: 'on_track'),
        tactics: asList(json['tactics']).map((e) => e.toString()).toList(),
      );
}

class SavingGoalCreateInput {
  const SavingGoalCreateInput({
    required this.goalType,
    this.categoryId,
    this.categoryName,
    this.title,
    this.targetReductionPercent,
    this.baselineAmount,
    this.targetAmount,
    this.currentAmount,
    this.monthlyContribution,
    this.targetDate,
  });

  final String goalType;
  final String? categoryId;
  final String? categoryName;
  final String? title;
  final String? targetReductionPercent;
  final String? baselineAmount;
  final String? targetAmount;
  final String? currentAmount;
  final String? monthlyContribution;
  final String? targetDate;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'goal_type': goalType,
    if (categoryId != null) 'category_id': categoryId,
    if (categoryName != null) 'category_name': categoryName,
    if (title != null) 'title': title,
    if (targetReductionPercent != null)
      'target_reduction_percent': targetReductionPercent,
    if (baselineAmount != null) 'baseline_amount': baselineAmount,
    if (targetAmount != null) 'target_amount': targetAmount,
    if (currentAmount != null) 'current_amount': currentAmount,
    if (monthlyContribution != null)
      'monthly_contribution': monthlyContribution,
    if (targetDate != null) 'target_date': targetDate,
  };
}

class SavingGoalUpdateInput {
  const SavingGoalUpdateInput({
    this.title,
    this.status,
    this.currentAmount,
    this.contributionAmount,
    this.monthlyContribution,
  });

  final String? title;
  final String? status;
  final String? currentAmount;
  final String? contributionAmount;
  final String? monthlyContribution;

  Map<String, dynamic> toJson() => <String, dynamic>{
    if (title != null) 'title': title,
    if (status != null) 'status': status,
    if (currentAmount != null) 'current_amount': currentAmount,
    if (contributionAmount != null) 'contribution_amount': contributionAmount,
    if (monthlyContribution != null)
      'monthly_contribution': monthlyContribution,
  };
}
