import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';

/// Panel with a dashed edge (the web's `border-dashed` boxes). Flutter has no dashed
/// border, so the edge is painted over the child.
class EnvelopeDashedBox extends StatelessWidget {
  const EnvelopeDashedBox({
    super.key,
    required this.child,
    required this.color,
    this.padding = const EdgeInsets.all(12),
  });

  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return CustomPaint(
      foregroundPainter: _DashedBorderPainter(color: palette.border, radius: palette.radius),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(palette.radius),
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0.5, 0.5, size.width - 1, size.height - 1);
    final path = Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + 6), paint);
        distance += 10;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
