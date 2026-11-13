import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';

/// Cash-envelope card used for zarf (budget envelope) summaries. The diagonal
/// flap lines are drawn in the painter so the card stays a plain widget.
class CashEnvelope extends StatelessWidget {
  const CashEnvelope({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final borderRadius = palette.isKid
        ? BorderRadius.circular(30)
        : const BorderRadius.only(
            topLeft: Radius.circular(28),
            topRight: Radius.circular(28),
            bottomLeft: Radius.circular(28),
            bottomRight: Radius.circular(16),
          );

    final content = Material(
      type: MaterialType.transparency,
      child: Stack(
        children: <Widget>[
          Positioned.fill(child: CustomPaint(painter: _FlapPainter(palette))),
          Padding(padding: padding, child: child),
        ],
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.envelopeSurface,
        borderRadius: borderRadius,
        border: Border.all(color: palette.border.withValues(alpha: 0.78)),
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: onTap == null ? content : InkWell(onTap: onTap, child: content),
      ),
    );
  }
}

class _FlapPainter extends CustomPainter {
  const _FlapPainter(this.palette);

  final AppPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final flap = Paint()
      ..color = palette.border.withValues(alpha: 0.42)
      ..strokeWidth = 1.2;
    final center = Offset(size.width / 2, size.height * 0.46);
    canvas.drawLine(Offset.zero, center, flap);
    canvas.drawLine(Offset(size.width, 0), center, flap);
  }

  @override
  bool shouldRepaint(_FlapPainter oldDelegate) => oldDelegate.palette != palette;
}
