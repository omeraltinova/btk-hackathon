import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_format.dart';

/// Colours for one goal kind, mirroring the web's `goalTone`. Birikim reads mint
/// (primary) and tasarruf reads gold (accent), per the palette getters.
class GoalTone {
  const GoalTone._({
    required this.ink,
    required this.badgeFill,
    required this.badgeBorder,
    required this.panelFill,
    required this.panelBorder,
    required this.bar,
  });

  factory GoalTone.of(AppPalette palette, GoalMode mode) {
    if (mode == GoalMode.accumulation) {
      return GoalTone._(
        ink: palette.accumulation,
        badgeFill: palette.accumulation.withValues(alpha: 0.10),
        badgeBorder: palette.accumulation.withValues(alpha: 0.40),
        panelFill: palette.accumulation.withValues(alpha: 0.10),
        panelBorder: palette.accumulation.withValues(alpha: 0.30),
        bar: palette.accumulation,
      );
    }
    final dark = palette.brightness == Brightness.dark;
    return GoalTone._(
      ink: dark ? palette.reduction : palette.accentForeground,
      badgeFill: palette.reduction.withValues(alpha: dark ? 0.18 : 0.25),
      badgeBorder: palette.reduction.withValues(alpha: 0.60),
      panelFill: palette.reduction.withValues(alpha: 0.20),
      panelBorder: palette.reduction.withValues(alpha: 0.50),
      bar: palette.reduction,
    );
  }

  /// Text and icon colour on the badge.
  final Color ink;
  final Color badgeFill;
  final Color badgeBorder;

  /// Tinted panels: detail header, actions and tile borders.
  final Color panelFill;
  final Color panelBorder;

  /// Progress bar fill.
  final Color bar;
}
