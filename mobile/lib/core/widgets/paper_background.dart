import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';

/// Graph-paper backdrop from the web body: a fine grid with a warm accent wash.
/// Kid mode swaps the grid for soft colour blooms.
class PaperBackground extends StatelessWidget {
  const PaperBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(color: palette.background),
      child: CustomPaint(painter: _PaperPainter(palette), child: child),
    );
  }
}

class _PaperPainter extends CustomPainter {
  const _PaperPainter(this.palette);

  final AppPalette palette;

  static const double _step = 32;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    if (palette.isKid) {
      final primaryBloom = Paint()
        ..shader = RadialGradient(
          colors: <Color>[palette.primary.withValues(alpha: 0.18), palette.primary.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: Offset(size.width * 0.9, size.height * 0.08), radius: size.width * 0.6));
      final accentBloom = Paint()
        ..shader = RadialGradient(
          colors: <Color>[palette.accent.withValues(alpha: 0.2), palette.accent.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: Offset(size.width * 0.08, size.height * 0.12), radius: size.width * 0.6));
      canvas.drawRect(bounds, primaryBloom);
      canvas.drawRect(bounds, accentBloom);
      return;
    }

    final line = Paint()
      ..color = palette.border.withValues(alpha: 0.16)
      ..strokeWidth = 1;
    for (var x = 0.0; x <= size.width; x += _step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
    }
    for (var y = 0.0; y <= size.height; y += _step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    final wash = Paint()
      ..shader = RadialGradient(
        colors: <Color>[palette.accent.withValues(alpha: 0.12), palette.accent.withValues(alpha: 0)],
      ).createShader(Rect.fromCircle(center: Offset(size.width, 0), radius: size.width * 0.9));
    canvas.drawRect(bounds, wash);
  }

  @override
  bool shouldRepaint(_PaperPainter oldDelegate) => oldDelegate.palette != palette;
}
