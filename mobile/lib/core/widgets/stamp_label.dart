import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';

/// Small stamped label (`stamp-label` on the web): uppercase, dashed pill, slight tilt.
/// Pass [color] for the ink colour; kid mode renders a solid accent pill.
class StampLabel extends StatelessWidget {
  const StampLabel(this.text, {super.key, this.color, this.tilt = true});

  final String text;
  final Color? color;
  final bool tilt;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final ink = color ?? palette.primary;
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(color: ink);

    if (palette.isKid) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: palette.accent.withValues(alpha: 0.32),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(upperTr(text), style: style?.copyWith(color: palette.accentForeground)),
        ),
      );
    }

    final label = CustomPaint(
      painter: _DashedPillPainter(ink),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text(upperTr(text), style: style),
      ),
    );
    if (!tilt) return label;
    return Transform.rotate(angle: -1.5 * math.pi / 180, child: label);
  }
}

class _DashedPillPainter extends CustomPainter {
  const _DashedPillPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0.5, 0.5, size.width - 1, size.height - 1);
    final path = Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(size.height / 2)));
    final paint = Paint()
      ..color = color.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + 4), paint);
        distance += 7;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPillPainter oldDelegate) => oldDelegate.color != color;
}
