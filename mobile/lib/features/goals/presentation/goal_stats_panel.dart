import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/core/widgets/money_text.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_format.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_tone.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_widgets.dart';

/// Progress panel: the completion bar, six figures, the comparison bars and the tactics.
class GoalStatsPanel extends StatelessWidget {
  const GoalStatsPanel({super.key, required this.goal, required this.progress});

  final SavingGoal goal;
  final SavingGoalProgress progress;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final accumulation = goal.isAccumulation;
    final tone = GoalTone.of(palette, GoalMode.ofGoal(goal));
    final actual = accumulation ? goal.currentAmount : progress.actualSpending;
    final target = accumulation ? (goal.targetAmount ?? '0') : goal.targetSpendingAmount;
    final remaining = accumulation ? progress.remainingAmount : progress.remainingLimit;
    final period = accumulation
        ? formatApiDate(goal.endDate)
        : '${formatApiDate(goal.startDate)}-${formatApiDate(goal.endDate)}';
    final actualKurus = _positiveKurus(actual);
    final targetKurus = _positiveKurus(target);
    final maxKurus = math.max(math.max(actualKurus, targetKurus), 1);
    final figureStyle = textTheme.titleMedium;

    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          GoalProgressBar(
            fraction: progressFraction(progress.progressPercent),
            color: tone.bar,
            height: 14,
          ),
          const SizedBox(height: 20),
          _StatGrid(
            tiles: <Widget>[
              _StatTile(
                label: accumulation ? 'Şu an' : 'Şu ana kadar',
                value: _moneyFigure(actual, figureStyle),
              ),
              _StatTile(
                label: accumulation ? 'Hedef tutar' : 'Hedef limit',
                value: _moneyFigure(target, figureStyle?.copyWith(color: tone.ink)),
              ),
              _StatTile(
                label: accumulation ? 'Kalan' : 'Kalan limit',
                value: _moneyFigure(remaining, figureStyle),
              ),
              _StatTile(
                label: accumulation ? 'Hedef tarih' : 'Dönem',
                value: _fitted(Text(period, style: figureStyle)),
              ),
              accumulation
                  ? _StatTile(
                      label: 'Aylık katkı',
                      value: _moneyFigure(goal.monthlyContribution ?? '0', figureStyle),
                    )
                  : _StatTile(
                      label: 'Biriken',
                      value: _moneyFigure(progress.savedAmount, figureStyle),
                    ),
              _StatTile(
                label: accumulation ? 'Beklenen birikim' : 'Beklenen harcama',
                value: _moneyFigure(progress.expectedSpendingToDate, figureStyle),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const GoalSectionLabel('İlerleme grafiği'),
          const SizedBox(height: 12),
          _CompareBar(
            label: accumulation ? 'Şu an' : 'Bu ay harcama',
            amount: actual,
            fraction: comparisonBarFraction(actualKurus, maxKurus),
            color: tone.bar,
          ),
          const SizedBox(height: 12),
          _CompareBar(
            label: accumulation ? 'Hedef' : 'Hedef limit',
            amount: target,
            fraction: comparisonBarFraction(targetKurus, maxKurus),
            color: palette.mutedForeground.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 20),
          const GoalSectionLabel('AI taktikleri'),
          const SizedBox(height: 10),
          for (final tactic in progress.tactics)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _TacticTile(text: tactic),
            ),
        ],
      ),
    );
  }
}

/// Non-negative kuruş for chart scaling; negative remaining amounts never shrink a bar.
int _positiveKurus(String raw) => math.max(0, Money.fromApi(raw));

/// Scales a figure down instead of overflowing a narrow tile.
Widget _fitted(Widget child) => FittedBox(
  fit: BoxFit.scaleDown,
  alignment: AlignmentDirectional.centerStart,
  child: child,
);

Widget _moneyFigure(String amount, TextStyle? style) =>
    _fitted(MoneyText.api(amount, style: style));

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        for (var index = 0; index < tiles.length; index += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: <Widget>[
                Expanded(child: tiles[index]),
                const SizedBox(width: 10),
                Expanded(
                  child: index + 1 < tiles.length ? tiles[index + 1] : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});

  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.palette.muted.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            value,
          ],
        ),
      ),
    );
  }
}

class _CompareBar extends StatelessWidget {
  const _CompareBar({
    required this.label,
    required this.amount,
    required this.fraction,
    required this.color,
  });

  final String label;
  final String amount;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(label, style: textTheme.bodySmall?.copyWith(color: palette.foreground)),
            MoneyText.api(
              amount,
              style: textTheme.bodySmall?.copyWith(color: palette.foreground),
            ),
          ],
        ),
        const SizedBox(height: 6),
        GoalProgressBar(fraction: fraction, color: color, height: 12),
      ],
    );
  }
}

class _TacticTile extends StatelessWidget {
  const _TacticTile({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
      ),
    );
  }
}
