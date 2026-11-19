/// Saving goals (expense_reduction + accumulation) and progress models.
class SavingGoalModel {
  const SavingGoalModel({
    required this.id,
    required this.userId,
    required this.goalType,
    required this.categoryName,
    required this.title,
    required this.baselineAmount,
    required this.targetSpendingAmount,
    required this.targetSavingAmount,
    required this.currentAmount,
    required this.startDate,
    required this.endDate,
    required this.status,
    required this.createdBy,
    this.categoryId,
    this.targetAmount,
    this.monthlyContribution,
    this.strategy,
  });

  final String id;
  final String userId;
  final String goalType; // 'expense_reduction' | 'accumulation'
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
  final Map<String, dynamic>? strategy;
  final String createdBy; // 'manual' | 'agent'

  bool get isAccumulation => goalType == 'accumulation';
  bool get isActive => status == 'active';
  bool get isPaused => status == 'paused';
  bool get isCompleted => status == 'completed';

  factory SavingGoalModel.fromJson(Map<String, dynamic> json) {
    return SavingGoalModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      goalType: (json['goal_type'] as String?) ?? 'expense_reduction',
      categoryId: json['category_id'] as String?,
      categoryName: (json['category_name'] as String?) ?? 'Kategorisiz',
      title: json['title'] as String,
      baselineAmount: json['baseline_amount'].toString(),
      targetSpendingAmount: json['target_spending_amount'].toString(),
      targetSavingAmount: json['target_saving_amount'].toString(),
      targetAmount: json['target_amount']?.toString(),
      currentAmount: json['current_amount'].toString(),
      monthlyContribution: json['monthly_contribution']?.toString(),
      startDate: json['start_date'] as String,
      endDate: json['end_date'] as String,
      status: (json['status'] as String?) ?? 'active',
      strategy: json['strategy'] is Map<String, dynamic>
          ? json['strategy'] as Map<String, dynamic>
          : null,
      createdBy: (json['created_by'] as String?) ?? 'manual',
    );
  }
}

class SavingGoalProgressModel {
  const SavingGoalProgressModel({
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

  final SavingGoalModel goal;
  final String actualSpending;
  final String savedAmount;
  final String remainingLimit;
  final String remainingAmount;
  final String progressPercent;
  final String expectedSpendingToDate;
  final String
  statusLabel; // 'on_track' | 'at_risk' | 'over_limit' | 'completed'
  final List<String> tactics;

  double get clampedPercent {
    final parsed = double.tryParse(progressPercent.replaceAll(',', '.')) ?? 0;
    if (!parsed.isFinite) return 0;
    return parsed.clamp(0, 100);
  }

  factory SavingGoalProgressModel.fromJson(Map<String, dynamic> json) {
    return SavingGoalProgressModel(
      goal: SavingGoalModel.fromJson(json['goal'] as Map<String, dynamic>),
      actualSpending: json['actual_spending'].toString(),
      savedAmount: json['saved_amount'].toString(),
      remainingLimit: json['remaining_limit'].toString(),
      remainingAmount: json['remaining_amount'].toString(),
      progressPercent: json['progress_percent'].toString(),
      expectedSpendingToDate: json['expected_spending_to_date'].toString(),
      statusLabel: (json['status_label'] as String?) ?? 'on_track',
      tactics: (json['tactics'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}
