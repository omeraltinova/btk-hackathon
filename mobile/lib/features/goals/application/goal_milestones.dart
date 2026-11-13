class GoalMilestone {
  const GoalMilestone({required this.threshold, required this.message});

  final int threshold;
  final String message;
}

const List<GoalMilestone> goalMilestones = <GoalMilestone>[
  GoalMilestone(threshold: 25, message: "Güzel başlangıç! Hedefin %25'ine ulaştın."),
  GoalMilestone(threshold: 50, message: "Yarısını geçtin. Hedefin %50'si tamam."),
  GoalMilestone(threshold: 75, message: "Son düzlük. Hedefin %75'ine ulaştın."),
  GoalMilestone(threshold: 100, message: 'Hedef tamamlandı. Harika iş!'),
];

/// The highest milestone reached between two progress percentages, or null.
GoalMilestone? crossedMilestone({required double previous, required double current}) {
  for (final milestone in goalMilestones.reversed) {
    if (previous < milestone.threshold && current >= milestone.threshold) return milestone;
  }
  return null;
}
