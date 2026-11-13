import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/money_text.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_format.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_tone.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_widgets.dart';

/// One goal in the grouped list: kind badge, title, status, progress and what is left.
class GoalTile extends StatelessWidget {
  const GoalTile({super.key, required this.entry, required this.onTap});

  final SavingGoalProgress entry;
  final VoidCallback onTap;

  static const double _radius = 18;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final goal = entry.goal;
    final mode = GoalMode.ofGoal(goal);
    final tone = GoalTone.of(palette, mode);
    final accumulation = goal.isAccumulation;
    final remaining = accumulation ? entry.remainingAmount : entry.remainingLimit;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(_radius),
        border: Border.all(color: palette.border),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(_radius),
        child: InkWell(
          borderRadius: BorderRadius.circular(_radius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          GoalTypeBadge(mode: mode),
                          const SizedBox(height: 8),
                          Text(
                            goal.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            accumulation ? 'Hedef tutar' : goal.categoryName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    GoalStatusPill(text: goalStatusText(goal, entry)),
                  ],
                ),
                const SizedBox(height: 14),
                GoalProgressBar(
                  fraction: progressFraction(entry.progressPercent),
                  color: tone.bar,
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(accumulation ? 'Kalan' : 'Kalan limit', style: textTheme.bodySmall),
                    MoneyText.api(remaining, style: textTheme.titleSmall),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  upperTr('Detayı aç'),
                  style: textTheme.labelSmall?.copyWith(color: tone.ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
