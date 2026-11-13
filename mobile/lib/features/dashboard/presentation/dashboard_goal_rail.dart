import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/core/widgets/money_text.dart';
import 'package:cuzdan_kocu/features/dashboard/application/dashboard_calculations.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_common.dart';

/// Horizontal rail of active saving goals (web: GoalSlider). Birikim (accumulation)
/// uses the accumulation colour, tasarruf (expense reduction) the reduction colour.
class DashboardGoalRail extends StatelessWidget {
  const DashboardGoalRail({
    super.key,
    required this.goals,
    required this.progress,
    required this.isLoading,
    required this.hasError,
    required this.onRetry,
  });

  /// Every goal the API returned; the rail keeps the active ones.
  final List<SavingGoal> goals;
  final Map<String, SavingGoalProgress> progress;
  final bool isLoading;
  final bool hasError;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final active = goals.where((goal) => goal.status == 'active').toList(growable: false);

    return LedgerSheet(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const DashboardEyebrow('Hedef rayı'),
                    const SizedBox(height: 6),
                    Text('Birikim ve tasarruf', style: textTheme.headlineSmall),
                  ],
                ),
              ),
              OutlinedButton(
                onPressed: () => context.go('/goals'),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text('Hedefleri aç'),
                    SizedBox(width: 6),
                    Icon(Icons.arrow_forward, size: 16),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _body(context, palette, active),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, AppPalette palette, List<SavingGoal> active) {
    final textTheme = Theme.of(context).textTheme;
    if (active.isEmpty && isLoading) {
      return _Notice(
        child: Row(
          children: <Widget>[
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 10),
            Text('Hedefler yükleniyor.', style: textTheme.labelLarge),
          ],
        ),
      );
    }
    if (active.isEmpty && hasError) {
      return _Notice(
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: <Widget>[
            Text(
              'Bütçe verileri yüklenemedi, biraz sonra tekrar dener misin?',
              style: textTheme.bodyMedium,
            ),
            TextButton(onPressed: onRetry, child: const Text('Tekrar dene')),
          ],
        ),
      );
    }
    if (active.isEmpty) {
      return _Notice(
        child: Text(
          'Aktif hedef yok. Birikim veya tasarruf hedefi eklediğinde burada kayan liste görünür.',
          style: textTheme.bodyMedium,
        ),
      );
    }

    final visible = active.take(dashboardGoalRailLimit).toList(growable: false);
    final hidden = active.length - visible.length;
    final itemCount = visible.length + (hidden > 0 ? 1 : 0);
    return SizedBox(
      height: 178,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(right: 4),
        itemCount: itemCount,
        separatorBuilder: (context, index) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          if (index < visible.length) {
            final goal = visible[index];
            return _GoalCard(goal: goal, progress: progress[goal.id]);
          }
          return _MoreGoalsCard(count: hidden);
        },
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(palette.radius),
        border: Border.all(color: palette.border.withValues(alpha: 0.7)),
      ),
      child: Padding(padding: const EdgeInsets.all(14), child: child),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.goal, required this.progress});

  final SavingGoal goal;
  final SavingGoalProgress? progress;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final tone = _GoalTone.of(goal, palette);
    final percent = dashboardParsePercent(progress?.progressPercent) ?? 0.0;
    final remaining = goal.isAccumulation
        ? progress?.remainingAmount ?? goal.targetAmount ?? '0'
        : progress?.remainingLimit ?? goal.targetSpendingAmount;

    return SizedBox(
      width: 220,
      child: Material(
        color: tone.fill,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: tone.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => context.go('/goals?hedef=${Uri.encodeQueryComponent(goal.id)}'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                DashboardPill(
                  label: tone.label,
                  background: tone.pillFill,
                  foreground: tone.pillText,
                  border: tone.pillBorder,
                ),
                const SizedBox(height: 10),
                Text(
                  goal.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  goal.isAccumulation ? 'Kalan tutar' : goal.categoryName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall,
                ),
                const Spacer(),
                DashboardTrack(fraction: percent / 100, color: tone.bar),
                const SizedBox(height: 10),
                MoneyText.api(
                  remaining,
                  maxLines: 1,
                  style: textTheme.titleLarge?.copyWith(color: tone.text),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MoreGoalsCard extends StatelessWidget {
  const _MoreGoalsCard({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SizedBox(
      width: 140,
      child: Material(
        color: palette.background.withValues(alpha: 0.65),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: palette.border.withValues(alpha: 0.8)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => context.go('/goals'),
          child: Center(
            child: Text(
              '+$count hedef daha',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: palette.mutedForeground,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Colours for one goal kind. Birikim is the accumulation colour, tasarruf the reduction colour.
class _GoalTone {
  const _GoalTone({
    required this.label,
    required this.fill,
    required this.border,
    required this.bar,
    required this.text,
    required this.pillFill,
    required this.pillText,
    required this.pillBorder,
  });

  factory _GoalTone.of(SavingGoal goal, AppPalette palette) {
    if (goal.isAccumulation) {
      final base = palette.accumulation;
      return _GoalTone(
        label: 'Birikim',
        fill: base.withValues(alpha: 0.1),
        border: base.withValues(alpha: 0.25),
        bar: base,
        text: base,
        pillFill: base.withValues(alpha: 0.1),
        pillText: base,
        pillBorder: base.withValues(alpha: 0.4),
      );
    }
    final base = palette.reduction;
    return _GoalTone(
      label: 'Tasarruf',
      fill: base.withValues(alpha: 0.15),
      border: base.withValues(alpha: 0.4),
      bar: base,
      text: palette.accentForeground,
      pillFill: base.withValues(alpha: 0.25),
      pillText: palette.accentForeground,
      pillBorder: base.withValues(alpha: 0.6),
    );
  }

  final String label;
  final Color fill;
  final Color border;
  final Color bar;
  final Color text;
  final Color pillFill;
  final Color pillText;
  final Color pillBorder;
}
