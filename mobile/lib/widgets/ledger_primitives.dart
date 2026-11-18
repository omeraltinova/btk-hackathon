// Core visual primitives translating Cüzdan Koçu's warm Turkish household-ledger
// ("Ev Defteri") aesthetic and automatic KidLite ("Mini Cüzdan") mode to mobile.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/formatters.dart';
import '../core/theme.dart';

/// Graph-paper background with warm wash in adult mode; playful soft radial
/// pastel bubbles in KidLite mode.
class GridPaperBackground extends StatelessWidget {
  const GridPaperBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    return ColoredBox(
      color: tokens.background,
      child: CustomPaint(
        painter: _GridPaperPainter(tokens: tokens),
        child: child,
      ),
    );
  }
}

class _GridPaperPainter extends CustomPainter {
  const _GridPaperPainter({required this.tokens});

  final LedgerTokens tokens;

  @override
  void paint(Canvas canvas, Size size) {
    if (tokens.isKid) {
      final bubblePaint1 = Paint()
        ..shader =
            RadialGradient(
              colors: <Color>[
                tokens.primary.withValues(alpha: tokens.isDark ? 0.16 : 0.12),
                tokens.primary.withValues(alpha: 0),
              ],
            ).createShader(
              Rect.fromCircle(
                center: Offset(size.width * 0.15, size.height * 0.08),
                radius: size.width * 0.55,
              ),
            );
      canvas.drawRect(Offset.zero & size, bubblePaint1);

      final bubblePaint2 = Paint()
        ..shader =
            RadialGradient(
              colors: <Color>[
                tokens.accent.withValues(alpha: tokens.isDark ? 0.14 : 0.16),
                tokens.accent.withValues(alpha: 0),
              ],
            ).createShader(
              Rect.fromCircle(
                center: Offset(size.width * 0.88, size.height * 0.22),
                radius: size.width * 0.5,
              ),
            );
      canvas.drawRect(Offset.zero & size, bubblePaint2);

      // Playful dotted notebook grid.
      final dotPaint = Paint()
        ..color = tokens.border.withValues(alpha: tokens.isDark ? 0.35 : 0.45);
      const step = 26.0;
      for (double y = 14; y < size.height; y += step) {
        for (double x = 14; x < size.width; x += step) {
          canvas.drawCircle(Offset(x, y), 1.15, dotPaint);
        }
      }
      return;
    }

    // Warm paper top wash.
    final washPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.7, -0.9),
        radius: 1.35,
        colors: <Color>[
          tokens.accent.withValues(alpha: tokens.isDark ? 0.08 : 0.13),
          tokens.background.withValues(alpha: 0),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, washPaint);

    final gridPaint = Paint()
      ..color = tokens.border.withValues(alpha: tokens.isDark ? 0.26 : 0.38)
      ..strokeWidth = 0.75;

    const spacing = 24.0;
    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPaperPainter oldDelegate) {
    return oldDelegate.tokens != tokens;
  }
}

/// Signature ruled household-ledger sheet (`ledger-sheet` on web).
class LedgerSheet extends StatelessWidget {
  const LedgerSheet({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.showMarginRule = true,
    this.showBinderHoles = false,
    this.hardShadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool showMarginRule;
  final bool showBinderHoles;
  final bool hardShadow;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final radius = tokens.isKid ? 24.0 : 22.0;

    return Container(
      decoration: BoxDecoration(
        color: tokens.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: tokens.isKid
              ? tokens.primary.withValues(alpha: 0.35)
              : tokens.border,
          width: tokens.isKid ? 1.6 : 1.1,
        ),
        boxShadow: hardShadow
            ? <BoxShadow>[
                if (tokens.isKid)
                  BoxShadow(
                    color: tokens.primary.withValues(
                      alpha: tokens.isDark ? 0.22 : 0.12,
                    ),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  )
                else
                  BoxShadow(
                    color: tokens.foreground.withValues(
                      alpha: tokens.isDark ? 0.35 : 0.08,
                    ),
                    blurRadius: 0,
                    offset: const Offset(0, 4),
                  ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius - 1),
        child: CustomPaint(
          painter: _LedgerSheetPainter(
            tokens: tokens,
            showMarginRule: showMarginRule,
            showBinderHoles: showBinderHoles,
          ),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class _LedgerSheetPainter extends CustomPainter {
  const _LedgerSheetPainter({
    required this.tokens,
    required this.showMarginRule,
    required this.showBinderHoles,
  });

  final LedgerTokens tokens;
  final bool showMarginRule;
  final bool showBinderHoles;

  @override
  void paint(Canvas canvas, Size size) {
    if (tokens.isKid) {
      // Soft top accent ribbon in KidLite.
      final ribbonPaint = Paint()
        ..shader = LinearGradient(
          colors: <Color>[
            tokens.primary.withValues(alpha: 0.14),
            tokens.accent.withValues(alpha: 0.14),
            tokens.secondary.withValues(alpha: 0.18),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, 6));
      canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 5), ribbonPaint);
      return;
    }

    // Subtle horizontal ruled lines.
    final rulePaint = Paint()
      ..color = tokens.border.withValues(alpha: tokens.isDark ? 0.22 : 0.32)
      ..strokeWidth = 0.8;
    for (double y = 32; y < size.height; y += 28) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), rulePaint);
    }

    // Crimson vertical margin line on the left.
    if (showMarginRule) {
      final marginPaint = Paint()
        ..color = tokens.destructive.withValues(
          alpha: tokens.isDark ? 0.22 : 0.18,
        )
        ..strokeWidth = 1.1;
      canvas.drawLine(
        const Offset(12, 0),
        Offset(12, size.height),
        marginPaint,
      );
    }

    // Optional binder holes.
    if (showBinderHoles && size.height >= 90) {
      final holePaint = Paint()
        ..color = tokens.background
        ..style = PaintingStyle.fill;
      final holeStroke = Paint()
        ..color = tokens.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      for (final frac in <double>[0.24, 0.5, 0.76]) {
        final center = Offset(7, size.height * frac);
        canvas.drawCircle(center, 3.2, holePaint);
        canvas.drawCircle(center, 3.2, holeStroke);
      }
    }

    // Dog-ear folded corner in top-right.
    const fold = 18.0;
    if (size.width > fold * 2 && size.height > fold * 2) {
      final earPath = Path()
        ..moveTo(size.width - fold, 0)
        ..lineTo(size.width, fold)
        ..lineTo(size.width - fold, fold)
        ..close();
      final earPaint = Paint()
        ..color = tokens.muted.withValues(alpha: tokens.isDark ? 0.75 : 0.9);
      canvas.drawPath(earPath, earPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _LedgerSheetPainter oldDelegate) {
    return oldDelegate.tokens != tokens ||
        oldDelegate.showMarginRule != showMarginRule ||
        oldDelegate.showBinderHoles != showBinderHoles;
  }
}

/// Serrated receipt-tape card (`receipt-tape` on web) with zig-zag top/bottom
/// edges in adult mode and playful dashed card styling in KidLite.
class ReceiptTapeCard extends StatelessWidget {
  const ReceiptTapeCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.serratedTop = true,
    this.serratedBottom = true,
    this.backgroundColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool serratedTop;
  final bool serratedBottom;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final bg = backgroundColor ?? tokens.card;

    if (tokens.isKid) {
      return Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: tokens.accent.withValues(alpha: 0.55),
            width: 1.6,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: tokens.accent.withValues(
                alpha: tokens.isDark ? 0.16 : 0.12,
              ),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: padding,
        child: child,
      );
    }

    final extraTop = serratedTop ? 6.0 : 0.0;
    final extraBottom = serratedBottom ? 6.0 : 0.0;

    return PhysicalShape(
      clipper: _SerratedReceiptClipper(
        serratedTop: serratedTop,
        serratedBottom: serratedBottom,
      ),
      color: bg,
      elevation: tokens.isDark ? 2 : 1,
      shadowColor: Colors.black.withValues(alpha: 0.22),
      child: CustomPaint(
        painter: _ReceiptOutlinePainter(
          tokens: tokens,
          serratedTop: serratedTop,
          serratedBottom: serratedBottom,
        ),
        child: Padding(
          padding: padding.add(
            EdgeInsets.only(top: extraTop, bottom: extraBottom),
          ),
          child: child,
        ),
      ),
    );
  }
}

Path _buildSerratedPath(
  Size size, {
  required bool serratedTop,
  required bool serratedBottom,
}) {
  const toothWidth = 11.0;
  const toothDepth = 5.0;
  const cornerRadius = 14.0;
  final path = Path();

  if (serratedTop) {
    path.moveTo(0, toothDepth);
    var x = 0.0;
    while (x < size.width) {
      final mid = math.min(x + toothWidth / 2, size.width);
      final next = math.min(x + toothWidth, size.width);
      path.lineTo(mid, 0);
      path.lineTo(next, toothDepth);
      x += toothWidth;
    }
  } else {
    path.moveTo(0, cornerRadius);
    path.quadraticBezierTo(0, 0, cornerRadius, 0);
    path.lineTo(size.width - cornerRadius, 0);
    path.quadraticBezierTo(size.width, 0, size.width, cornerRadius);
  }

  if (serratedBottom) {
    path.lineTo(size.width, size.height - toothDepth);
    var x = size.width;
    while (x > 0) {
      final mid = math.max(x - toothWidth / 2, 0.0);
      final prev = math.max(x - toothWidth, 0.0);
      path.lineTo(mid, size.height);
      path.lineTo(prev, size.height - toothDepth);
      x -= toothWidth;
    }
  } else {
    path.lineTo(size.width, size.height - cornerRadius);
    path.quadraticBezierTo(
      size.width,
      size.height,
      size.width - cornerRadius,
      size.height,
    );
    path.lineTo(cornerRadius, size.height);
    path.quadraticBezierTo(0, size.height, 0, size.height - cornerRadius);
  }

  path.close();
  return path;
}

class _SerratedReceiptClipper extends CustomClipper<Path> {
  const _SerratedReceiptClipper({
    required this.serratedTop,
    required this.serratedBottom,
  });

  final bool serratedTop;
  final bool serratedBottom;

  @override
  Path getClip(Size size) => _buildSerratedPath(
    size,
    serratedTop: serratedTop,
    serratedBottom: serratedBottom,
  );

  @override
  bool shouldReclip(covariant _SerratedReceiptClipper oldClipper) {
    return oldClipper.serratedTop != serratedTop ||
        oldClipper.serratedBottom != serratedBottom;
  }
}

class _ReceiptOutlinePainter extends CustomPainter {
  const _ReceiptOutlinePainter({
    required this.tokens,
    required this.serratedTop,
    required this.serratedBottom,
  });

  final LedgerTokens tokens;
  final bool serratedTop;
  final bool serratedBottom;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _buildSerratedPath(
      size,
      serratedTop: serratedTop,
      serratedBottom: serratedBottom,
    );
    final borderPaint = Paint()
      ..color = tokens.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _ReceiptOutlinePainter oldDelegate) {
    return oldDelegate.tokens != tokens;
  }
}

/// Asymmetric Turkish cash-envelope KPI card (`cash-envelope` on web).
class CashEnvelopeCard extends StatelessWidget {
  const CashEnvelopeCard({
    super.key,
    required this.eyebrow,
    required this.value,
    this.subtitle,
    this.trailing,
    this.valueColor,
    this.accentTint,
    this.onTap,
  });

  final String eyebrow;
  final String value;
  final String? subtitle;
  final Widget? trailing;
  final Color? valueColor;
  final Color? accentTint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final borderRadius = tokens.isKid
        ? BorderRadius.circular(22)
        : const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(22),
            bottomLeft: Radius.circular(22),
            bottomRight: Radius.circular(14),
          );

    final cardContent = Container(
      decoration: BoxDecoration(
        color: accentTint ?? tokens.card,
        borderRadius: borderRadius,
        border: Border.all(
          color: tokens.isKid
              ? tokens.primary.withValues(alpha: 0.32)
              : tokens.border,
          width: tokens.isKid ? 1.4 : 1.0,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: tokens.foreground.withValues(
              alpha: tokens.isDark ? 0.25 : 0.05,
            ),
            blurRadius: tokens.isKid ? 12 : 0,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: CustomPaint(
          painter: _EnvelopeCreasePainter(tokens: tokens),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        eyebrow.toUpperCase(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.eyebrowStyle(),
                      ),
                    ),
                    if (trailing != null) ...<Widget>[
                      const SizedBox(width: 8),
                      trailing!,
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  value,
                  style: context.displayStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: valueColor ?? tokens.foreground,
                    tabular: true,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: tokens.mutedForeground,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    if (onTap == null) return cardContent;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: borderRadius,
        onTap: onTap,
        child: cardContent,
      ),
    );
  }
}

class _EnvelopeCreasePainter extends CustomPainter {
  const _EnvelopeCreasePainter({required this.tokens});

  final LedgerTokens tokens;

  @override
  void paint(Canvas canvas, Size size) {
    if (tokens.isKid) return;
    final flapPaint = Paint()
      ..color = tokens.border.withValues(alpha: tokens.isDark ? 0.25 : 0.42)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    final flapPath = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.5, math.min(26, size.height * 0.28))
      ..lineTo(size.width, 0);
    canvas.drawPath(flapPath, flapPaint);
  }

  @override
  bool shouldRepaint(covariant _EnvelopeCreasePainter oldDelegate) {
    return oldDelegate.tokens != tokens;
  }
}

/// Tilted `-1.5°` ink-stamp badge (`stamp-label` on web); upright sunny pill
/// in KidLite mode.
class StampBadge extends StatelessWidget {
  const StampBadge({
    super.key,
    required this.label,
    this.icon,
    this.color,
    this.backgroundColor,
    this.tilted = true,
  });

  final String label;
  final IconData? icon;
  final Color? color;
  final Color? backgroundColor;
  final bool tilted;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final fg = color ?? tokens.primary;
    final bg = backgroundColor ?? fg.withValues(alpha: 0.12);
    final angle = (!tokens.isKid && tilted) ? -0.026 : 0.0;

    return Transform.rotate(
      angle: angle,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: fg.withValues(alpha: tokens.isKid ? 0.5 : 0.4),
            width: 1.1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 13.5, color: fg),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: Text(
                label.toUpperCase(),
                overflow: TextOverflow.ellipsis,
                style: context.displayStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: fg,
                  letterSpacing: 1.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Signed period-delta pill (`+12,5%`, `-8%`, `'Karşılaştırma yok'`).
class TrendBadge extends StatelessWidget {
  const TrendBadge({
    super.key,
    required this.percentValue,
    this.invertGoodDirection = false,
  });

  final String? percentValue;
  final bool invertGoodDirection;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final formatted = formatSignedPercentTR(percentValue);
    final numeric = percentValue == null
        ? null
        : double.tryParse(percentValue!.replaceAll(',', '.'));

    Color fg = tokens.mutedForeground;
    Color bg = tokens.muted.withValues(alpha: 0.7);
    IconData? icon;

    if (numeric != null && numeric != 0) {
      final isPositive = numeric > 0;
      final isGood = invertGoodDirection ? !isPositive : isPositive;
      fg = isGood ? tokens.primary : tokens.destructive;
      bg = fg.withValues(alpha: 0.12);
      icon = isPositive
          ? Icons.trending_up_rounded
          : Icons.trending_down_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 3),
          ],
          Text(
            formatted,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class ErrorBanner extends StatelessWidget {
  const ErrorBanner({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tokens.destructive.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: tokens.destructive.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Icon(
            Icons.error_outline_rounded,
            color: tokens.destructive,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: tokens.foreground,
              ),
            ),
          ),
          if (onRetry != null) ...<Widget>[
            const SizedBox(width: 8),
            TextButton(onPressed: onRetry, child: const Text('Yenile')),
          ],
        ],
      ),
    );
  }
}

class EmptyStateCard extends StatelessWidget {
  const EmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: tokens.card,
        borderRadius: BorderRadius.circular(tokens.isKid ? 22 : 18),
        border: Border.all(color: tokens.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: tokens.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: tokens.primary, size: 24),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.displayStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              color: tokens.mutedForeground,
              height: 1.45,
            ),
          ),
          if (actionLabel != null && onAction != null) ...<Widget>[
            const SizedBox(height: 14),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

/// Bottom sheet allowing the user to configure and test the FastAPI backend URL
/// (handy when switching between iOS Simulator `localhost:8000`, Android
/// Emulator `10.0.2.2:8000`, and physical phones on LAN).
Future<void> showServerConfigSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (BuildContext ctx) => const _ServerConfigSheet(),
  );
}

class _ServerConfigSheet extends StatefulWidget {
  const _ServerConfigSheet();

  @override
  State<_ServerConfigSheet> createState() => _ServerConfigSheetState();
}

class _ServerConfigSheetState extends State<_ServerConfigSheet> {
  late final TextEditingController _controller;
  bool _probing = false;
  String? _probeResult;
  bool _probeOk = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppStateScope.of(context);
    if (_controller.text.isEmpty && state.api.customBaseUrl != null) {
      _controller.text = state.api.customBaseUrl!;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _saveAndTest(String? value) async {
    final state = AppStateScope.of(context);
    await state.setCustomApiUrl(value);
    setState(() {
      _probing = true;
      _probeResult = null;
    });
    try {
      final health = await state.api.checkHealth();
      if (!mounted) return;
      final status = health['status']?.toString() ?? 'ok';
      setState(() {
        _probeOk = true;
        _probeResult =
            'Bağlantı başarılı (${state.api.baseUrl} · durum: $status).';
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _probeOk = false;
        _probeResult = 'Sunucuya ulaşılamadı (${state.api.baseUrl}): $err';
      });
    } finally {
      if (mounted) setState(() => _probing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final state = AppStateScope.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Sunucu bağlantısı',
                  style: context.displayStyle(fontSize: 22),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
                tooltip: 'Kapat',
              ),
            ],
          ),
          Text(
            'Aktif adres: ${state.api.baseUrl}',
            style: TextStyle(fontSize: 13, color: tokens.mutedForeground),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              ActionChip(
                label: const Text('Otomatik varsayılan'),
                onPressed: () {
                  _controller.clear();
                  _saveAndTest(null);
                },
              ),
              ActionChip(
                label: const Text('localhost:8000 (iOS/macOS)'),
                onPressed: () {
                  _controller.text = 'http://localhost:8000';
                  _saveAndTest(_controller.text);
                },
              ),
              ActionChip(
                label: const Text('10.0.2.2:8000 (Android)'),
                onPressed: () {
                  _controller.text = 'http://10.0.2.2:8000';
                  _saveAndTest(_controller.text);
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Özel sunucu adresi (isteğe bağlı)',
              hintText: 'Örn. http://192.168.1.42:8000',
            ),
          ),
          if (_probeResult != null) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (_probeOk ? tokens.primary : tokens.destructive)
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                _probeResult!,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: tokens.foreground,
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: FilledButton.icon(
                  onPressed: _probing
                      ? null
                      : () => _saveAndTest(_controller.text.trim()),
                  icon: _probing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.wifi_tethering_rounded, size: 18),
                  label: const Text('Kaydet ve bağlantıyı test et'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
