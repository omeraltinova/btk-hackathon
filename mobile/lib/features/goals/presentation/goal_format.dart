import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';

/// The two goal kinds: birikim (accumulation) and tasarruf (expense reduction).
enum GoalMode {
  accumulation,
  expenseReduction;

  static GoalMode ofGoal(SavingGoal goal) => goal.isAccumulation ? accumulation : expenseReduction;

  String get label => this == accumulation ? 'Birikim' : 'Tasarruf';

  String get description => this == accumulation
      ? 'Bir tutara ulaşmak için para ayırma'
      : 'Bir gider kategorisini kontrollü azaltma';

  IconData get icon => this == accumulation ? Icons.savings_outlined : Icons.track_changes;
}

/// Copy for `status_label` (`on_track`, `at_risk`, `over_limit`, `completed`).
String progressStatusText(String statusLabel) => switch (statusLabel) {
  'on_track' => 'İyi gidiyor',
  'at_risk' => 'Riskte',
  'over_limit' => 'Limit aşıldı',
  _ => 'Tamamlandı',
};

/// Status pill copy. Paused and completed goals win over the progress label.
String goalStatusText(SavingGoal goal, SavingGoalProgress? progress) {
  if (goal.status == 'paused') return 'Duraklatıldı';
  if (goal.status == 'completed') return 'Tamamlandı';
  return progress == null ? 'Yükleniyor' : progressStatusText(progress.statusLabel);
}

/// A progress percentage clamped to 0 to 100. Missing or invalid values count as 0.
double goalProgressPercent(String? raw) {
  final value = double.tryParse((raw ?? '0').trim()) ?? 0.0;
  return value.isFinite ? value.clamp(0, 100).toDouble() : 0.0;
}

/// The progress bar fill, 0 to 1.
double progressFraction(String? raw) => goalProgressPercent(raw) / 100;

/// Comparison bar width. A non-zero value keeps at least a 6% sliver, as on the web.
double comparisonBarFraction(int kurus, int maxKurus) {
  if (maxKurus <= 0 || kurus <= 0) return 0;
  return (kurus / maxKurus).clamp(0.06, 1.0).toDouble();
}

/// The backend's Turkish message when there is one, otherwise [fallback].
String goalErrorText(Object error, String fallback) =>
    error is ApiException ? error.message : fallback;
