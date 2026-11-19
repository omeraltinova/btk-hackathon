import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'ledger_tokens.dart';

/// Tactile household ledger sheet: ruled lines, optional red margin line,
/// optional binder punch holes, and folded bottom-right dog-ear.
/// In Kid Mode (`palette.isKid`), shifts to rounded, playful kumbara card style.
class LedgerSheet extends StatelessWidget {
  const LedgerSheet({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.showMarginRule = true,
    this.showBinderHoles = false,
    this.accentShadow = false,
    this.tintColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool showMarginRule;
  final bool showBinderHoles;
  final bool accentShadow;
  final Color? tintColor;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final borderRadius = BorderRadius.circular(p.isKid ? 24 : 20);
    final baseColor = tintColor ?? p.card;
    final horizontalRule = p.border.withValues(alpha: p.isDark ? 0.25 : 0.34);
    final marginRule = p.destructive.withValues(alpha: p.isKid ? 0.14 : 0.24);

    return Container(
      decoration: BoxDecoration(
        color: baseColor,
        borderRadius: borderRadius,
        border: Border.all(
          color: p.isKid ? p.primary.withValues(alpha: 0.28) : p.border,
          width: p.isKid ? 1.5 : 1.0,
        ),
        boxShadow: accentShadow
            ? [
                BoxShadow(
                  color: p.accent,
                  offset: const Offset(4, 4),
                  blurRadius: 0,
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: p.isDark ? 0.28 : 0.08),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: p.isDark ? 0.24 : 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: CustomPaint(
          painter: _LedgerSheetPainter(
            ruleColor: horizontalRule,
            marginColor: marginRule,
            showMarginRule: showMarginRule && !p.isKid,
            showBinderHoles: showBinderHoles && !p.isKid,
            holeColor: p.muted,
            holeBorderColor: p.border,
            foldColor: p.muted.withValues(alpha: 0.9),
            isKid: p.isKid,
          ),
          child: Padding(
            padding: padding,
            child: child,
          ),
        ),
      ),
    );
  }
}

class _LedgerSheetPainter extends CustomPainter {
  _LedgerSheetPainter({
    required this.ruleColor,
    required this.marginColor,
    required this.showMarginRule,
    required this.showBinderHoles,
    required this.holeColor,
    required this.holeBorderColor,
    required this.foldColor,
    required this.isKid,
  });

  final Color ruleColor;
  final Color marginColor;
  final bool showMarginRule;
  final bool showBinderHoles;
  final Color holeColor;
  final Color holeBorderColor;
  final Color foldColor;
  final bool isKid;

  @override
  void paint(Canvas canvas, Size size) {
    if (!isKid) {
      final linePaint = Paint()
        ..color = ruleColor
        ..strokeWidth = 1.0;

      const step = 30.0;
      for (double y = step; y < size.height; y += step) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
      }

      if (showMarginRule) {
        final marginPaint = Paint()
          ..color = marginColor
          ..strokeWidth = 1.4;
        const x = 32.0;
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), marginPaint);
      }

      if (showBinderHoles) {
        final holeFill = Paint()..color = holeColor;
        final holeStroke = Paint()
          ..color = holeBorderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2;
        const holeX = 14.0;
        final ys = size.height < 140
            ? [size.height * 0.5]
            : [28.0, size.height / 2, size.height - 28.0];
        for (final y in ys) {
          canvas.drawCircle(Offset(holeX, y), 4.5, holeFill);
          canvas.drawCircle(Offset(holeX, y), 4.5, holeStroke);
        }
      }

      // Bottom-right dog-ear fold crease
      const foldSize = 20.0;
      final foldPath = Path()
        ..moveTo(size.width - foldSize, size.height)
        ..lineTo(size.width, size.height - foldSize)
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(foldPath, Paint()..color = foldColor);
    }
  }

  @override
  bool shouldRepaint(covariant _LedgerSheetPainter oldDelegate) {
    return ruleColor != oldDelegate.ruleColor ||
        marginColor != oldDelegate.marginColor ||
        showMarginRule != oldDelegate.showMarginRule ||
        showBinderHoles != oldDelegate.showBinderHoles ||
        isKid != oldDelegate.isKid;
  }
}

/// Receipt tape container with serrated zigzag top & bottom edge and subtle ruled lines.
class ReceiptTape extends StatelessWidget {
  const ReceiptTape({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(18, 22, 18, 22),
    this.tiltDegrees = 0,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double tiltDegrees;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final body = Container(
      decoration: BoxDecoration(
        color: p.card,
        border: Border.symmetric(
          vertical: BorderSide(color: p.border),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: p.isDark ? 0.25 : 0.06),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _ReceiptPainter(
          toothColor: p.card,
          toothBorder: p.border,
          lineColor: p.border.withValues(alpha: p.isDark ? 0.16 : 0.22),
          bgToothCutout: p.background,
          isKid: p.isKid,
        ),
        child: Padding(
          padding: padding,
          child: child,
        ),
      ),
    );

    if (tiltDegrees == 0) return body;
    return Transform.rotate(
      angle: tiltDegrees * math.pi / 180,
      child: body,
    );
  }
}

class _ReceiptPainter extends CustomPainter {
  _ReceiptPainter({
    required this.toothColor,
    required this.toothBorder,
    required this.lineColor,
    required this.bgToothCutout,
    required this.isKid,
  });

  final Color toothColor;
  final Color toothBorder;
  final Color lineColor;
  final Color bgToothCutout;
  final bool isKid;

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 1.0;

    if (!isKid) {
      for (double y = 26; y < size.height - 14; y += 26) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
      }
    }

    const toothWidth = 12.0;
    const toothHeight = 6.0;
    final cutoutPaint = Paint()..color = bgToothCutout;
    final edgePaint = Paint()
      ..color = toothBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Top zigzag cutout
    final topCut = Path()..moveTo(0, 0);
    for (double x = 0; x < size.width; x += toothWidth) {
      topCut
        ..lineTo(x + toothWidth / 2, toothHeight)
        ..lineTo(math.min(x + toothWidth, size.width), 0);
    }
    topCut
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(topCut, cutoutPaint);

    final topEdge = Path()..moveTo(0, 0);
    for (double x = 0; x < size.width; x += toothWidth) {
      topEdge
        ..lineTo(x + toothWidth / 2, toothHeight)
        ..lineTo(math.min(x + toothWidth, size.width), 0);
    }
    canvas.drawPath(topEdge, edgePaint);

    // Bottom zigzag cutout
    final bottomCut = Path()..moveTo(0, size.height);
    for (double x = 0; x < size.width; x += toothWidth) {
      bottomCut
        ..lineTo(x + toothWidth / 2, size.height - toothHeight)
        ..lineTo(math.min(x + toothWidth, size.width), size.height);
    }
    bottomCut
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(bottomCut, cutoutPaint);

    final bottomEdge = Path()..moveTo(0, size.height);
    for (double x = 0; x < size.width; x += toothWidth) {
      bottomEdge
        ..lineTo(x + toothWidth / 2, size.height - toothHeight)
        ..lineTo(math.min(x + toothWidth, size.width), size.height);
    }
    canvas.drawPath(bottomEdge, edgePaint);
  }

  @override
  bool shouldRepaint(covariant _ReceiptPainter oldDelegate) {
    return toothColor != oldDelegate.toothColor ||
        bgToothCutout != oldDelegate.bgToothCutout ||
        isKid != oldDelegate.isKid;
  }
}

/// Cash envelope card with subtle sage background gradient and diagonal flap crease.
class CashEnvelope extends StatelessWidget {
  const CashEnvelope({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.highlight = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final radius = BorderRadius.circular(p.isKid ? 24 : 20);
    final bgTop = highlight
        ? p.accent.withValues(alpha: p.isDark ? 0.2 : 0.24)
        : p.secondary.withValues(alpha: p.isDark ? 0.85 : 0.65);
    final bgBottom = p.card;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [bgTop, bgBottom],
        ),
        borderRadius: radius,
        border: Border.all(
          color: highlight ? p.accent.withValues(alpha: 0.65) : p.border,
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: p.isDark ? 0.2 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: CustomPaint(
          painter: _EnvelopeFlapPainter(
            creaseColor: p.primary.withValues(alpha: p.isDark ? 0.14 : 0.09),
          ),
          child: Padding(
            padding: padding,
            child: child,
          ),
        ),
      ),
    );
  }
}

class _EnvelopeFlapPainter extends CustomPainter {
  _EnvelopeFlapPainter({required this.creaseColor});
  final Color creaseColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = creaseColor
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, math.min(34.0, size.height * 0.26))
      ..lineTo(size.width, 0);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _EnvelopeFlapPainter oldDelegate) =>
      creaseColor != oldDelegate.creaseColor;
}

/// Dashed uppercase ink stamp badge matching `.stamp-label` / `.kid-chip`.
class StampLabel extends StatelessWidget {
  const StampLabel({
    super.key,
    required this.text,
    this.icon,
    this.color,
    this.tiltDegrees = -1.5,
  });

  final String text;
  final IconData? icon;
  final Color? color;
  final double tiltDegrees;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final foreground = color ?? p.primary;

    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: p.isKid
            ? p.accent.withValues(alpha: 0.22)
            : p.background.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: foreground.withValues(alpha: 0.45),
          width: 1.2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: foreground),
            const SizedBox(width: 5),
          ],
          Text(
            text.toUpperCase(),
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4,
              color: foreground,
            ),
          ),
        ],
      ),
    );

    if (tiltDegrees == 0 || p.isKid) return pill;
    return Transform.rotate(
      angle: tiltDegrees * math.pi / 180,
      child: pill,
    );
  }
}

/// `.eyebrow` section label above card headings.
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.8,
        color: color ?? p.mutedForeground,
      ),
    );
  }
}

/// Active badge (e.g. active child profile) matching `.badge-active`.
class BadgeActive extends StatelessWidget {
  const BadgeActive({super.key, required this.label, this.icon});
  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: p.primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.primary.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: p.primary),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: p.primary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Friendly Turkish error container matching web `<ErrorNote>`.
class ErrorBanner extends StatelessWidget {
  const ErrorBanner({super.key, required this.message, this.onDismiss});
  final String message;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: p.destructive.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.destructive.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, size: 18, color: p.destructive),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: p.foreground,
              ),
            ),
          ),
          if (onDismiss != null)
            IconButton(
              icon: const Icon(Icons.close, size: 16),
              onPressed: onDismiss,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
        ],
      ),
    );
  }
}

/// Cüzdan Koçu squircle wallet mark matching `frontend/public/logo.svg` vibe.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 38});
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: p.primary,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(size * 0.38),
          topRight: Radius.circular(size * 0.38),
          bottomLeft: Radius.circular(size * 0.38),
          bottomRight: Radius.circular(size * 0.18),
        ),
        boxShadow: [
          BoxShadow(
            color: p.accent,
            offset: const Offset(2.5, 2.5),
          ),
        ],
      ),
      child: Center(
        child: Icon(
          Icons.account_balance_wallet_rounded,
          color: p.onPrimary,
          size: size * 0.54,
        ),
      ),
    );
  }
}
