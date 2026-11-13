import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/stamp_label.dart';
import 'package:cuzdan_kocu/features/dashboard/application/dashboard_calculations.dart';

/// Stamp tag. The core [StampLabel] uses plain `toUpperCase`, which turns "i" into
/// "I"; passing Turkish-uppercased text keeps "İ" and "ı" correct.
class DashboardStamp extends StatelessWidget {
  const DashboardStamp(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return StampLabel(upperTr(text), color: color);
  }
}

/// Uppercase eyebrow line above a card title (web: `eyebrow`).
class DashboardEyebrow extends StatelessWidget {
  const DashboardEyebrow(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      upperTr(text),
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: context.palette.mutedForeground,
      ),
    );
  }
}

/// Rounded progress track. [fraction] is clamped to 0..1.
class DashboardTrack extends StatelessWidget {
  const DashboardTrack({
    super.key,
    required this.fraction,
    required this.color,
    this.height = 8,
  });

  final double fraction;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final track = context.palette.muted.withValues(alpha: 0.8);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            ColoredBox(color: track),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: clampFraction(fraction),
              child: ColoredBox(color: color),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small status pill: envelope status, trend, goal tone.
class DashboardPill extends StatelessWidget {
  const DashboardPill({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    this.border,
    this.icon,
  });

  final String label;
  final Color background;
  final Color foreground;
  final Color? border;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final borderColor = border;
    final iconData = icon;
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
      color: foreground,
      letterSpacing: 0.2,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: borderColor == null ? null : Border.all(color: borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (iconData != null) ...<Widget>[
              Icon(iconData, size: 14, color: foreground),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(label, style: style, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chart colours of the web spending pie: primary, accent, then fixed OKLCH hues.
const List<(double, double, double)> _pieOklch = <(double, double, double)>[
  (0.58, 0.13, 52),
  (0.64, 0.10, 192),
  (0.62, 0.11, 310),
  (0.68, 0.12, 25),
  (0.55, 0.12, 235),
  (0.66, 0.10, 165),
  (0.60, 0.12, 350),
  (0.72, 0.11, 105),
  (0.50, 0.10, 285),
  (0.70, 0.12, 15),
];

Color dashboardPieColor(int index, AppPalette palette) {
  if (index == 0) return palette.primary;
  if (index == 1) return palette.accent;
  final fixed = index - 2;
  if (fixed < _pieOklch.length) {
    final (lightness, chroma, hue) = _pieOklch[fixed];
    return oklchColor(lightness, chroma, hue);
  }
  final hue = (index * 137.508 + 143) % 360;
  final lightness = 0.54 + (index % 4) * 0.055;
  final chroma = 0.105 + (index % 3) * 0.018;
  return oklchColor(lightness, chroma, hue);
}

/// OKLCH to sRGB, so the chart colours match the web's `oklch(...)` values.
Color oklchColor(double lightness, double chroma, double hueDegrees) {
  final hue = hueDegrees * math.pi / 180;
  final a = chroma * math.cos(hue);
  final b = chroma * math.sin(hue);
  final lCube = _cube(lightness + 0.3963377774 * a + 0.2158037573 * b);
  final mCube = _cube(lightness - 0.1055613458 * a - 0.0638541728 * b);
  final sCube = _cube(lightness - 0.0894841775 * a - 1.2914855480 * b);
  final red = 4.0767416621 * lCube - 3.3077115913 * mCube + 0.2309699292 * sCube;
  final green = -1.2684380046 * lCube + 2.6097574011 * mCube - 0.3413193965 * sCube;
  final blue = -0.0041960863 * lCube - 0.7034186147 * mCube + 1.7076147010 * sCube;
  return Color.fromARGB(255, _srgbByte(red), _srgbByte(green), _srgbByte(blue));
}

double _cube(double value) => value * value * value;

int _srgbByte(double linear) {
  final clamped = clampFraction(linear);
  final encoded = clamped <= 0.0031308
      ? 12.92 * clamped
      : 1.055 * math.pow(clamped, 1 / 2.4).toDouble() - 0.055;
  return (encoded * 255).round().clamp(0, 255);
}
