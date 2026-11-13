import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';

/// Receipt-tape panel: zig-zag torn edges and faint print lines. Used for
/// summaries and statements. Kid mode uses a dashed, rounded card instead.
class ReceiptTape extends StatelessWidget {
  const ReceiptTape({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(18, 22, 18, 22),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    if (palette.isKid) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: palette.tapeSurface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: palette.primary.withValues(alpha: 0.4), width: 2),
        ),
        child: Padding(padding: padding, child: child),
      );
    }
    return PhysicalShape(
      clipper: const _ZigzagClipper(),
      color: palette.tapeSurface,
      shadowColor: palette.foreground.withValues(alpha: 0.3),
      elevation: 6,
      child: Stack(
        children: <Widget>[
          Positioned.fill(child: CustomPaint(painter: _PrintLinesPainter(palette))),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

class _ZigzagClipper extends CustomClipper<Path> {
  const _ZigzagClipper();

  static const double _tooth = 12;

  @override
  Path getClip(Size size) {
    final count = (size.width / _tooth).floor().clamp(4, 400);
    final step = size.width / count;
    final path = Path()..moveTo(0, _tooth);
    for (var index = 0; index < count; index++) {
      path
        ..lineTo(step * index + step / 2, 0)
        ..lineTo(step * (index + 1), _tooth);
    }
    path.lineTo(size.width, size.height - _tooth);
    for (var index = count; index > 0; index--) {
      path
        ..lineTo(step * (index - 1) + step / 2, size.height)
        ..lineTo(step * (index - 1), size.height - _tooth);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_ZigzagClipper oldClipper) => false;
}

class _PrintLinesPainter extends CustomPainter {
  const _PrintLinesPainter(this.palette);

  final AppPalette palette;

  static const double _spacing = 30;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = palette.border.withValues(alpha: 0.5)
      ..strokeWidth = 1;
    for (var y = _spacing; y < size.height; y += _spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
  }

  @override
  bool shouldRepaint(_PrintLinesPainter oldDelegate) => oldDelegate.palette != palette;
}
