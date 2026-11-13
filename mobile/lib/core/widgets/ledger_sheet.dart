import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';

/// A ruled notebook sheet with a red margin, the main surface of the household
/// ledger look. Kid mode drops the rules for a rounder, softer card.
class LedgerSheet extends StatelessWidget {
  const LedgerSheet({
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
        ? BorderRadius.circular(32)
        : const BorderRadius.only(
            topLeft: Radius.circular(28),
            topRight: Radius.circular(28),
            bottomLeft: Radius.circular(16),
            bottomRight: Radius.circular(28),
          );

    // A transparent Material lets ListTile and InkWell rows inside the sheet paint their
    // splashes; the decorated background above it would otherwise hide them.
    final content = Material(
      type: MaterialType.transparency,
      child: Stack(
        children: <Widget>[
          if (!palette.isKid)
            Positioned.fill(child: CustomPaint(painter: _RuledPainter(palette))),
          Padding(padding: padding, child: child),
        ],
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.ledgerSurface,
        borderRadius: borderRadius,
        border: Border.all(
          color: palette.isKid ? palette.primary.withValues(alpha: 0.35) : palette.border,
          width: palette.isKid ? 2 : 1,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: palette.foreground.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: onTap == null
            ? content
            : InkWell(onTap: onTap, child: content),
      ),
    );
  }
}

class _RuledPainter extends CustomPainter {
  const _RuledPainter(this.palette);

  final AppPalette palette;

  static const double _lineSpacing = 34;
  static const double _marginX = 52;

  @override
  void paint(Canvas canvas, Size size) {
    final rule = Paint()
      ..color = palette.ruledLine
      ..strokeWidth = 1;
    for (var y = _lineSpacing; y < size.height; y += _lineSpacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), rule);
    }
    final margin = Paint()
      ..color = palette.marginLine
      ..strokeWidth = 1.2;
    canvas.drawLine(const Offset(_marginX, 0), Offset(_marginX, size.height), margin);
  }

  @override
  bool shouldRepaint(_RuledPainter oldDelegate) => oldDelegate.palette != palette;
}
