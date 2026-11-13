import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/features/goals/application/saving_goals_providers.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_format.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_tone.dart';

/// Reloads the goal list and its progress for pull-to-refresh. A failure stays in the
/// provider, so the screen shows its error state with a retry button.
Future<void> reloadSavingGoals(WidgetRef ref) async {
  ref.invalidate(savingGoalsProvider);
  try {
    await ref.read(savingGoalsProvider.future);
  } on Object {
    // The error state renders the failure, so nothing else to do here.
  }
}

/// Pill with the goal kind and its icon, e.g. `Birikim`. [label] overrides the text.
class GoalTypeBadge extends StatelessWidget {
  const GoalTypeBadge({super.key, required this.mode, this.label});

  final GoalMode mode;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final tone = GoalTone.of(context.palette, mode);
    final style = Theme.of(context).textTheme.labelMedium?.copyWith(color: tone.ink);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone.badgeFill,
        border: Border.all(color: tone.badgeBorder),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(mode.icon, size: 16, color: tone.ink),
            const SizedBox(width: 6),
            Text(label ?? mode.label, style: style),
          ],
        ),
      ),
    );
  }
}

/// Status pill on the secondary (sage) surface, e.g. `İyi gidiyor`.
class GoalStatusPill extends StatelessWidget {
  const GoalStatusPill({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.secondary,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(
          text,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: palette.secondaryForeground,
          ),
        ),
      ),
    );
  }
}

/// Rounded progress bar. The fill animates whenever [fraction] changes.
class GoalProgressBar extends StatelessWidget {
  const GoalProgressBar({
    super.key,
    required this.fraction,
    required this.color,
    this.height = 10,
  });

  /// Fill from 0 to 1.
  final double fraction;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final track = context.palette.muted;
    final target = fraction.clamp(0.0, 1.0).toDouble();
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: target),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: SizedBox(
          height: height,
          child: Stack(
            children: <Widget>[
              Positioned.fill(child: ColoredBox(color: track)),
              Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: value,
                  heightFactor: 1,
                  child: ColoredBox(color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Destructive-tinted box for inline errors, as on the web.
class GoalErrorBanner extends StatelessWidget {
  const GoalErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.destructive.withValues(alpha: 0.10),
        border: Border.all(color: palette.destructive.withValues(alpha: 0.30)),
        borderRadius: BorderRadius.circular(palette.radius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          message,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: palette.destructive),
        ),
      ),
    );
  }
}

/// Small uppercase label above a block, e.g. `HIZLI:`.
class GoalSectionLabel extends StatelessWidget {
  const GoalSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      upperTr(text),
      style: Theme.of(
        context,
      ).textTheme.labelSmall?.copyWith(color: context.palette.mutedForeground),
    );
  }
}
