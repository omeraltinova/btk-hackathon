import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// Vector wallet-ledger emblem matching `frontend/app/icon.svg`.
class WalletLogo extends StatelessWidget {
  const WalletLogo({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.primary,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(size * 0.34),
          topRight: Radius.circular(size * 0.34),
          bottomRight: Radius.circular(size * 0.2),
          bottomLeft: Radius.circular(size * 0.34),
        ),
        border: Border.all(color: c.primary.withValues(alpha: 0.35)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: c.accent.withValues(alpha: 0.38),
            offset: const Offset(3, 4),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _WalletIconPainter(
          pageColor: c.primaryForeground,
          claspColor: c.accent,
          dotColor: c.primary,
        ),
      ),
    );
  }
}

class _WalletIconPainter extends CustomPainter {
  const _WalletIconPainter({
    required this.pageColor,
    required this.claspColor,
    required this.dotColor,
  });

  final Color pageColor;
  final Color claspColor;
  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 64.0;
    final pagePaint = Paint()..color = pageColor;
    final pageRect = RRect.fromLTRBAndCorners(
      14 * s,
      16 * s,
      50 * s,
      48 * s,
      topLeft: Radius.circular(5 * s),
      topRight: Radius.circular(6 * s),
      bottomLeft: Radius.circular(8 * s),
      bottomRight: Radius.circular(6 * s),
    );
    canvas.drawRRect(pageRect, pagePaint);

    final linePaint = Paint()
      ..color = claspColor
      ..strokeWidth = 3.2 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(20 * s, 26 * s), Offset(37 * s, 26 * s), linePaint);
    canvas.drawLine(Offset(20 * s, 33 * s), Offset(33 * s, 33 * s), linePaint);
    canvas.drawLine(Offset(20 * s, 40 * s), Offset(38 * s, 40 * s), linePaint);

    final claspPaint = Paint()..color = claspColor;
    final claspRect = RRect.fromLTRBAndCorners(
      40 * s,
      23 * s,
      54 * s,
      43 * s,
      topLeft: Radius.circular(8 * s),
      bottomLeft: Radius.circular(8 * s),
      topRight: Radius.circular(3 * s),
      bottomRight: Radius.circular(3 * s),
    );
    canvas.drawRRect(claspRect, claspPaint);

    canvas.drawCircle(
      Offset(46 * s, 33 * s),
      3.1 * s,
      Paint()..color = dotColor,
    );
  }

  @override
  bool shouldRepaint(_WalletIconPainter oldDelegate) =>
      oldDelegate.pageColor != pageColor ||
      oldDelegate.claspColor != claspColor ||
      oldDelegate.dotColor != dotColor;
}
