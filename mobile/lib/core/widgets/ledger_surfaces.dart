import 'dart:math' as math;

import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:flutter/material.dart';

/// Subtle graph-paper household ledger background (adult) or playful pastel
/// radial wash (kid), faithful to `frontend/app/globals.css`.
class LedgerScaffoldBackground extends StatelessWidget {
  const LedgerScaffoldBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            c.background,
            Color.lerp(c.background, c.muted, 0.55)!,
          ],
        ),
      ),
      child: CustomPaint(
        painter: c.isKid
            ? _KidBackgroundPainter(c)
            : _GraphPaperBackgroundPainter(c),
        child: child,
      ),
    );
  }
}

class _GraphPaperBackgroundPainter extends CustomPainter {
  const _GraphPaperBackgroundPainter(this.c);
  final CuzdanColors c;

  @override
  void paint(Canvas canvas, Size size) {
    const step = 32.0;
    final linePaint = Paint()
      ..color = c.border.withValues(alpha: c.isDark ? 0.16 : 0.22)
      ..strokeWidth = 1;

    for (var x = 0.0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }
    for (var y = 0.0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }

    final cornerWash = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.85, -0.85),
        radius: 0.9,
        colors: <Color>[
          (c.isDark ? c.primary : c.accent).withValues(alpha: 0.11),
          Colors.transparent,
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, cornerWash);
  }

  @override
  bool shouldRepaint(_GraphPaperBackgroundPainter old) => old.c != c;
}

class _KidBackgroundPainter extends CustomPainter {
  const _KidBackgroundPainter(this.c);
  final CuzdanColors c;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final alpha = c.isDark ? 0.22 : 0.30;

    void glow(Alignment center, Color color) {
      final paint = Paint()
        ..shader = RadialGradient(
          center: center,
          radius: 0.72,
          colors: <Color>[
            color.withValues(alpha: alpha),
            Colors.transparent,
          ],
        ).createShader(rect);
      canvas.drawRect(rect, paint);
    }

    glow(const Alignment(-0.85, -0.8), c.accent);
    glow(const Alignment(0.88, -0.65), c.primary);
    glow(const Alignment(0.0, 0.95), c.secondary);
  }

  @override
  bool shouldRepaint(_KidBackgroundPainter old) => old.c != c;
}

/// Ruled notebook ledger sheet with left binder holes, vertical margin rule,
/// horizontal notebook rules, and bottom-right folded corner (adult) or
/// playful bordered bubble (kid).
class LedgerSheet extends StatelessWidget {
  const LedgerSheet({
    super.key,
    required this.child,
    this.padding,
    this.showBinderHoles = true,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final bool showBinderHoles;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = c.isKid
        ? BorderRadius.circular(28)
        : const BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
            bottomRight: Radius.circular(14),
            bottomLeft: Radius.circular(24),
          );

    final effectivePadding =
        padding ??
        EdgeInsets.fromLTRB(c.isKid || !showBinderHoles ? 20 : 34, 20, 20, 20);

    return Container(
      decoration: BoxDecoration(
        color: c.ledgerFill,
        borderRadius: radius,
        border: Border.all(
          color: c.isKid
              ? c.primary.withValues(alpha: 0.35)
              : c.border.withValues(alpha: 0.9),
          width: c.isKid ? 1.8 : 1,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: c.isKid
                ? c.primary.withValues(alpha: 0.14)
                : c.foreground.withValues(alpha: 0.06),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: c.isKid
                ? c.accent.withValues(alpha: 0.16)
                : c.primary.withValues(alpha: 0.10),
            offset: c.isKid ? const Offset(0, 4) : const Offset(6, 7),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: CustomPaint(
          painter: c.isKid
              ? _KidSheetPainter(c)
              : _LedgerSheetPainter(c, showBinderHoles: showBinderHoles),
          child: Padding(padding: effectivePadding, child: child),
        ),
      ),
    );
  }
}

class _LedgerSheetPainter extends CustomPainter {
  const _LedgerSheetPainter(this.c, {required this.showBinderHoles});
  final CuzdanColors c;
  final bool showBinderHoles;

  @override
  void paint(Canvas canvas, Size size) {
    final rulePaint = Paint()
      ..color = c.border.withValues(alpha: c.isDark ? 0.32 : 0.50)
      ..strokeWidth = 1;
    for (var y = 34.0; y < size.height; y += 34.0) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), rulePaint);
    }

    if (showBinderHoles) {
      final marginPaint = Paint()
        ..color = c.marginRule
        ..strokeWidth = 1.2;
      canvas.drawLine(
        const Offset(24, 0),
        Offset(24, size.height),
        marginPaint,
      );

      final holePaint = Paint()
        ..color = c.foreground.withValues(alpha: c.isDark ? 0.25 : 0.16);
      for (var y = 26.0; y < size.height - 14; y += 54.0) {
        canvas.drawCircle(Offset(12, y), 3.0, holePaint);
      }
    }

    // Folded dog-ear corner on bottom-right
    const fold = 40.0;
    if (size.width > fold && size.height > fold) {
      final path = Path()
        ..moveTo(size.width, size.height - fold)
        ..lineTo(size.width, size.height)
        ..lineTo(size.width - fold, size.height)
        ..close();
      canvas.drawPath(
        path,
        Paint()..color = c.accent.withValues(alpha: c.isDark ? 0.16 : 0.22),
      );
      canvas.drawLine(
        Offset(size.width - fold, size.height),
        Offset(size.width, size.height - fold),
        Paint()
          ..color = c.border.withValues(alpha: 0.65)
          ..strokeWidth = 1,
      );
    }
  }

  @override
  bool shouldRepaint(_LedgerSheetPainter old) =>
      old.c != c || old.showBinderHoles != showBinderHoles;
}

class _KidSheetPainter extends CustomPainter {
  const _KidSheetPainter(this.c);
  final CuzdanColors c;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.85, -0.8),
          radius: 0.8,
          colors: <Color>[c.accent.withValues(alpha: 0.25), Colors.transparent],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.85, 0.9),
          radius: 0.85,
          colors: <Color>[
            c.secondary.withValues(alpha: 0.34),
            Colors.transparent,
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_KidSheetPainter old) => old.c != c;
}

/// Serrated thermal-receipt tape card (adult) or dashed rounded playful card (kid).
class ReceiptTapeCard extends StatelessWidget {
  const ReceiptTapeCard({
    super.key,
    required this.child,
    this.padding,
    this.serrated = true,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final bool serrated;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (c.isKid || !serrated) {
      return Container(
        decoration: BoxDecoration(
          color: c.receiptFill,
          borderRadius: BorderRadius.circular(c.isKid ? 24 : 20),
          border: Border.all(
            color: c.isKid
                ? c.primary.withValues(alpha: 0.35)
                : c.border.withValues(alpha: 0.85),
            width: c.isKid ? 1.6 : 1,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: (c.isKid ? c.primary : c.foreground).withValues(
                alpha: c.isDark ? 0.24 : 0.08,
              ),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        padding: padding ?? const EdgeInsets.all(18),
        child: child,
      );
    }

    return PhysicalShape(
      clipper: const _ReceiptTapeClipper(toothHeight: 8, teethCount: 16),
      color: c.receiptFill,
      elevation: c.isDark ? 6 : 3,
      shadowColor: c.foreground.withValues(alpha: 0.14),
      child: CustomPaint(
        painter: _ReceiptLinesPainter(c),
        child: Padding(
          padding: padding ?? const EdgeInsets.fromLTRB(18, 22, 18, 22),
          child: child,
        ),
      ),
    );
  }
}

class _ReceiptTapeClipper extends CustomClipper<Path> {
  const _ReceiptTapeClipper({this.toothHeight = 8, this.teethCount = 16});

  final double toothHeight;
  final int teethCount;

  @override
  Path getClip(Size size) {
    final path = Path();
    final step = size.width / teethCount;
    path.moveTo(0, toothHeight);
    for (var i = 0; i < teethCount; i++) {
      final midX = (i + 0.5) * step;
      final endX = (i + 1) * step;
      path.lineTo(midX, 0);
      path.lineTo(endX, toothHeight);
    }
    path.lineTo(size.width, size.height - toothHeight);
    for (var i = teethCount - 1; i >= 0; i--) {
      final midX = (i + 0.5) * step;
      final startX = i * step;
      path.lineTo(midX, size.height);
      path.lineTo(startX, size.height - toothHeight);
    }
    path.close();
    return path;
  }

  @override
  bool shouldReclip(_ReceiptTapeClipper old) =>
      old.toothHeight != toothHeight || old.teethCount != teethCount;
}

class _ReceiptLinesPainter extends CustomPainter {
  const _ReceiptLinesPainter(this.c);
  final CuzdanColors c;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = c.border.withValues(alpha: c.isDark ? 0.25 : 0.38)
      ..strokeWidth = 0.8;
    for (var y = 28.0; y < size.height - 12; y += 28.0) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_ReceiptLinesPainter old) => old.c != c;
}

/// Cash-envelope summary card with subtle diagonal flap creases (adult)
/// or soft pastel glow (kid).
class CashEnvelopeCard extends StatelessWidget {
  const CashEnvelopeCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = c.isKid
        ? BorderRadius.circular(24)
        : const BorderRadius.only(
            topLeft: Radius.circular(22),
            topRight: Radius.circular(22),
            bottomRight: Radius.circular(12),
            bottomLeft: Radius.circular(22),
          );

    final box = Container(
      decoration: BoxDecoration(
        color: c.envelopeFill,
        borderRadius: radius,
        border: Border.all(color: c.border.withValues(alpha: 0.78)),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: CustomPaint(
          painter: _EnvelopeFlapPainter(c),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );

    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      child: InkWell(borderRadius: radius, onTap: onTap, child: box),
    );
  }
}

class _EnvelopeFlapPainter extends CustomPainter {
  const _EnvelopeFlapPainter(this.c);
  final CuzdanColors c;

  @override
  void paint(Canvas canvas, Size size) {
    if (c.isKid) {
      final rect = Offset.zero & size;
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0.7, 0.9),
            radius: 0.9,
            colors: <Color>[
              c.primary.withValues(alpha: 0.16),
              Colors.transparent,
            ],
          ).createShader(rect),
      );
      return;
    }

    final crease = Paint()
      ..color = c.border.withValues(alpha: c.isDark ? 0.28 : 0.42)
      ..strokeWidth = 1;
    // Envelope flap V-crease
    final mid = Offset(size.width * 0.5, size.height * 0.52);
    canvas.drawLine(Offset.zero, mid, crease);
    canvas.drawLine(Offset(size.width, 0), mid, crease);

    // Subtle vertical weave
    final weave = Paint()
      ..color = c.border.withValues(alpha: 0.12)
      ..strokeWidth = 1;
    for (var x = 28.0; x < size.width; x += 34.0) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), weave);
    }
  }

  @override
  bool shouldRepaint(_EnvelopeFlapPainter old) => old.c != c;
}

/// Dashed rotated pill stamp (`GERÇEK VERİ DEFTERİ`, `GİRİŞ FİŞİ`, `DEMO`)
/// in adult mode; solid playful pill chip in kid mode.
class StampLabel extends StatelessWidget {
  const StampLabel({
    super.key,
    required this.text,
    this.icon,
    this.color,
    this.backgroundColor,
    this.rotate = true,
  });

  final String text;
  final IconData? icon;
  final Color? color;
  final Color? backgroundColor;
  final bool rotate;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = color ?? (c.isKid ? c.accentForeground : c.primary);
    final bg =
        backgroundColor ??
        (c.isKid
            ? c.accent.withValues(alpha: 0.30)
            : c.card.withValues(alpha: 0.72));

    final pill = CustomPaint(
      painter: c.isKid ? null : _DashedPillPainter(color: fg),
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: c.isKid
              ? Border.all(color: c.accent.withValues(alpha: 0.55))
              : null,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 13, color: fg),
              const SizedBox(width: 5),
            ],
            Text(
              turkishUpper(text),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: fg,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: c.isKid ? 0.8 : 1.3,
              ),
            ),
          ],
        ),
      ),
    );

    if (c.isKid || !rotate) return pill;
    return Transform.rotate(angle: -1.5 * math.pi / 180, child: pill);
  }
}

class _DashedPillPainter extends CustomPainter {
  const _DashedPillPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;

    const dashWidth = 4.0;
    const dashSpace = 3.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + dashWidth, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPillPainter old) => old.color != color;
}

/// Solid non-rotated badge for inline active indicators (matching `.badge-active`).
class ActiveBadge extends StatelessWidget {
  const ActiveBadge({
    super.key,
    required this.text,
    this.icon,
    this.backgroundColor,
    this.foregroundColor,
    this.borderColor,
  });

  final String text;
  final IconData? icon;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bg = backgroundColor ?? c.accent.withValues(alpha: 0.30);
    final fg =
        foregroundColor ?? (c.isDark ? c.foreground : c.accentForeground);
    final bd = borderColor ?? c.accent.withValues(alpha: 0.55);

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: bd),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: fg,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// Clean warm paper surface card for structured rows and forms.
class LedgerCard extends StatelessWidget {
  const LedgerCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.backgroundColor,
    this.borderColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(c.isKid ? 22 : 18);
    final box = Container(
      decoration: BoxDecoration(
        color: backgroundColor ?? c.card,
        borderRadius: radius,
        border: Border.all(
          color: borderColor ?? c.border.withValues(alpha: 0.8),
        ),
      ),
      padding: padding,
      child: child,
    );

    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      child: InkWell(borderRadius: radius, onTap: onTap, child: box),
    );
  }
}

/// Tabular-numeral text widget for all `₺` monetary figures.
class MoneyText extends StatelessWidget {
  const MoneyText(
    this.value, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines = 1,
  });

  final String value;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final effective = (style ?? Theme.of(context).textTheme.titleMedium)
        ?.copyWith(
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        );
    return Text(
      value,
      style: effective,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// Inline Turkish error callout matching `ErrorNote` on web.
class ErrorCallout extends StatelessWidget {
  const ErrorCallout({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: c.destructive.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.destructive.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.error_outline_rounded, size: 18, color: c.destructive),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: c.destructive, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
