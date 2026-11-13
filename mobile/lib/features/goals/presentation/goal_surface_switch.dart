import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';

/// Which half of the screen is showing: goal list or zarf (envelope) budgets.
enum GoalSurface { goals, envelopes }

/// Two-cell switch at the top of the screen, mirroring the web's Hedefler | Zarflar nav.
class GoalSurfaceSwitch extends StatelessWidget {
  const GoalSurfaceSwitch({super.key, required this.value, required this.onChanged});

  final GoalSurface value;
  final ValueChanged<GoalSurface> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(palette.radiusLarge),
        border: Border.all(color: palette.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Row(
          children: <Widget>[
            Expanded(
              child: _SurfaceOption(
                label: 'Hedefler',
                helper: 'Birikim ve tasarruf planları',
                selected: value == GoalSurface.goals,
                onTap: () => onChanged(GoalSurface.goals),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _SurfaceOption(
                label: 'Zarflar',
                helper: 'Aylık harcama sınırları',
                selected: value == GoalSurface.envelopes,
                onTap: () => onChanged(GoalSurface.envelopes),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SurfaceOption extends StatelessWidget {
  const _SurfaceOption({
    required this.label,
    required this.helper,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String helper;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final ink = selected ? palette.primaryForeground : palette.mutedForeground;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(palette.radius),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? palette.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(palette.radius),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(label, style: textTheme.titleMedium?.copyWith(color: ink)),
              const SizedBox(height: 2),
              Text(
                helper,
                style: textTheme.bodySmall?.copyWith(
                  color: selected ? palette.primaryForeground.withValues(alpha: 0.85) : ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
