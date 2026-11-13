import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_format.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_tone.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_widgets.dart';

/// Title block of the detail page: kind badge, status pill, name and one-line description.
class GoalHeaderPanel extends StatelessWidget {
  const GoalHeaderPanel({super.key, required this.goal, required this.progress});

  final SavingGoal goal;
  final SavingGoalProgress progress;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final mode = GoalMode.ofGoal(goal);
    final tone = GoalTone.of(palette, mode);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone.panelFill,
        border: Border.all(color: tone.panelBorder),
        borderRadius: BorderRadius.circular(palette.radiusLarge),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                GoalTypeBadge(mode: mode, label: '${mode.label} hedefi'),
                GoalStatusPill(text: goalStatusText(goal, progress)),
              ],
            ),
            const SizedBox(height: 14),
            Text(goal.title, style: textTheme.headlineSmall),
            const SizedBox(height: 6),
            Text(
              goal.isAccumulation
                  ? 'Birikim ilerlemesi, kalan tutar ve aylık katkı planı.'
                  : '${goal.categoryName} harcaması için hedef limit ve taktikler.',
              style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
            ),
          ],
        ),
      ),
    );
  }
}

/// Goal actions: contribution (birikim only, while active), pause or resume, complete,
/// coach plan and delete. Enablement follows the web's rules.
class GoalActionsPanel extends StatefulWidget {
  const GoalActionsPanel({
    super.key,
    required this.goal,
    required this.busy,
    required this.onStatus,
    required this.onContribute,
    required this.onCoach,
    required this.onDelete,
  });

  final SavingGoal goal;
  final bool busy;

  /// Receives `active`, `paused` or `completed`.
  final ValueChanged<String> onStatus;

  /// Resolves true once the contribution is saved, so the field can be cleared.
  final Future<bool> Function(String amount) onContribute;
  final VoidCallback onCoach;
  final VoidCallback onDelete;

  @override
  State<GoalActionsPanel> createState() => _GoalActionsPanelState();
}

class _GoalActionsPanelState extends State<GoalActionsPanel> {
  final TextEditingController _contribution = TextEditingController();

  @override
  void dispose() {
    _contribution.dispose();
    super.dispose();
  }

  Future<void> _submitContribution() async {
    final saved = await widget.onContribute(_contribution.text);
    if (saved && mounted) _contribution.clear();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final goal = widget.goal;
    final busy = widget.busy;
    final tone = GoalTone.of(palette, GoalMode.ofGoal(goal));
    final isActive = goal.status == 'active';
    final isPaused = goal.status == 'paused';
    final isCompleted = goal.status == 'completed';
    final canContribute = goal.isAccumulation && isActive;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone.panelFill,
        border: Border.all(color: tone.panelBorder),
        borderRadius: BorderRadius.circular(palette.radiusLarge),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const GoalSectionLabel('Hedef aksiyonları'),
            const SizedBox(height: 12),
            if (canContribute)
              _ContributionRow(
                controller: _contribution,
                busy: busy,
                onSubmit: _submitContribution,
              )
            else
              Text(
                goal.isAccumulation
                    ? 'Bu hedef aktif değil; yeni katkı eklenmiyor.'
                    : 'Tasarruf hedeflerinde ilerleme ilgili kategori harcamalarından hesaplanır.',
                style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
              ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: busy || (!isPaused && !isActive)
                      ? null
                      : () => widget.onStatus(isPaused ? 'active' : 'paused'),
                  icon: Icon(
                    isPaused ? Icons.play_circle_outline : Icons.pause_circle_outline,
                  ),
                  label: Text(isPaused ? 'Sürdür' : 'Duraklat'),
                ),
                OutlinedButton.icon(
                  onPressed: busy || isCompleted ? null : () => widget.onStatus('completed'),
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Tamamlandı'),
                ),
                FilledButton.icon(
                  onPressed: widget.onCoach,
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: const Text('Koçtan plan iste'),
                ),
                TextButton.icon(
                  onPressed: busy ? null : widget.onDelete,
                  style: TextButton.styleFrom(foregroundColor: palette.destructive),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Sil'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ContributionRow extends StatelessWidget {
  const _ContributionRow({
    required this.controller,
    required this.busy,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final bool busy;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      children: <Widget>[
        Expanded(
          child: TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(hintText: 'Katkı tutarı'),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton.icon(
          onPressed: busy ? null : onSubmit,
          style: FilledButton.styleFrom(
            backgroundColor: palette.secondary,
            foregroundColor: palette.secondaryForeground,
          ),
          icon: const Icon(Icons.add),
          label: const Text('Katkı ekle'),
        ),
      ],
    );
  }
}
