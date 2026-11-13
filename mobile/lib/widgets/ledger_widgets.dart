import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/theme.dart';

/// Defter sayfası (LedgerSheet): warm paper surface with ruled horizontal lines,
/// vertical red margin line, optional binder punch holes, and offset shadow.
class LedgerSheet extends StatelessWidget {
  const LedgerSheet({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.showBinderHoles = false,
    this.borderRadius = 24,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool showBinderHoles;
  final double borderRadius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    final effectivePadding = showBinderHoles
        ? padding.add(const EdgeInsets.only(left: 18))
        : padding;

    final content = Container(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: palette.border, width: 1.2),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: palette.shadowColor,
            offset: const Offset(0, 5),
            blurRadius: 12,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: CustomPaint(
          painter: _LedgerSheetPainter(
            ruleColor: palette.ruleLine,
            marginColor: palette.marginLine,
            holeColor: palette.background,
            holeBorderColor: palette.border,
            showBinderHoles: showBinderHoles,
          ),
          child: Padding(
            padding: effectivePadding,
            child: child,
          ),
        ),
      ),
    );

    if (onTap == null) return content;
    return InkWell(
      borderRadius: BorderRadius.circular(borderRadius),
      onTap: onTap,
      child: content,
    );
  }
}

class _LedgerSheetPainter extends CustomPainter {
  const _LedgerSheetPainter({
    required this.ruleColor,
    required this.marginColor,
    required this.holeColor,
    required this.holeBorderColor,
    required this.showBinderHoles,
  });

  final Color ruleColor;
  final Color marginColor;
  final Color holeColor;
  final Color holeBorderColor;
  final bool showBinderHoles;

  @override
  void paint(Canvas canvas, Size size) {
    final rulePaint = Paint()
      ..color = ruleColor
      ..strokeWidth = 1;

    for (double y = 32; y < size.height; y += 28) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), rulePaint);
    }

    final marginX = showBinderHoles ? 34.0 : 18.0;
    final marginPaint = Paint()
      ..color = marginColor
      ..strokeWidth = 1.2;
    canvas.drawLine(
      Offset(marginX, 0),
      Offset(marginX, size.height),
      marginPaint,
    );

    if (showBinderHoles) {
      final holePaint = Paint()..color = holeColor;
      final holeStroke = Paint()
        ..color = holeBorderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3;
      const holeX = 16.0;
      for (double y = 28; y < size.height - 20; y += 44) {
        canvas.drawCircle(Offset(holeX, y), 5.5, holePaint);
        canvas.drawCircle(Offset(holeX, y), 5.5, holeStroke);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LedgerSheetPainter oldDelegate) {
    return oldDelegate.ruleColor != ruleColor ||
        oldDelegate.marginColor != marginColor ||
        oldDelegate.showBinderHoles != showBinderHoles;
  }
}

/// Fiş şeridi (ReceiptTape): receipt paper card with serrated zig-zag top & bottom accents.
class ReceiptTape extends StatelessWidget {
  const ReceiptTape({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 22,
    this.onTap,
    this.highlighted = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final VoidCallback? onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    final borderColor = highlighted ? palette.primary : palette.border;

    final box = Container(
      decoration: BoxDecoration(
        color: highlighted
            ? palette.primary.withValues(alpha: 0.06)
            : palette.card,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: borderColor, width: highlighted ? 1.6 : 1.1),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: palette.shadowColor,
            offset: const Offset(0, 3),
            blurRadius: 8,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: CustomPaint(
          painter: _ReceiptSerratedPainter(
            toothColor: palette.muted.withValues(alpha: 0.8),
            lineColor: palette.border.withValues(alpha: 0.7),
          ),
          child: Padding(
            padding: padding,
            child: child,
          ),
        ),
      ),
    );

    if (onTap == null) return box;
    return InkWell(
      borderRadius: BorderRadius.circular(borderRadius),
      onTap: onTap,
      child: box,
    );
  }
}

class _ReceiptSerratedPainter extends CustomPainter {
  const _ReceiptSerratedPainter({
    required this.toothColor,
    required this.lineColor,
  });

  final Color toothColor;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    const toothWidth = 10.0;
    const toothHeight = 4.5;
    final topPath = Path()..moveTo(0, 0);
    for (double x = 0; x < size.width; x += toothWidth) {
      topPath.lineTo(x + toothWidth / 2, toothHeight);
      topPath.lineTo(x + toothWidth, 0);
    }
    topPath.close();

    final bottomPath = Path()..moveTo(0, size.height);
    for (double x = 0; x < size.width; x += toothWidth) {
      bottomPath.lineTo(x + toothWidth / 2, size.height - toothHeight);
      bottomPath.lineTo(x + toothWidth, size.height);
    }
    bottomPath.close();

    final fillPaint = Paint()..color = toothColor;
    final strokePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    canvas.drawPath(topPath, fillPaint);
    canvas.drawPath(topPath, strokePaint);
    canvas.drawPath(bottomPath, fillPaint);
    canvas.drawPath(bottomPath, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _ReceiptSerratedPainter oldDelegate) =>
      oldDelegate.toothColor != toothColor ||
      oldDelegate.lineColor != lineColor;
}

/// Zarf kartı (CashEnvelope): warm envelope card with subtle diagonal flap lines.
class CashEnvelope extends StatelessWidget {
  const CashEnvelope({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 22,
    this.onTap,
    this.selected = false,
    this.tintColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final VoidCallback? onTap;
  final bool selected;
  final Color? tintColor;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    final baseBg = tintColor ??
        Color.lerp(palette.card, palette.secondary, palette.isDark ? 0.28 : 0.35)!;

    final card = Container(
      decoration: BoxDecoration(
        color: baseBg,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: selected ? palette.primary : palette.border,
          width: selected ? 1.8 : 1.1,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: palette.shadowColor,
            offset: const Offset(0, 3),
            blurRadius: 8,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: CustomPaint(
          painter: _EnvelopeFlapPainter(
            flapColor: palette.primary.withValues(alpha: 0.08),
          ),
          child: Padding(
            padding: padding,
            child: child,
          ),
        ),
      ),
    );

    if (onTap == null) return card;
    return InkWell(
      borderRadius: BorderRadius.circular(borderRadius),
      onTap: onTap,
      child: card,
    );
  }
}

class _EnvelopeFlapPainter extends CustomPainter {
  const _EnvelopeFlapPainter({required this.flapColor});
  final Color flapColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = flapColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final flapDepth = math.min(size.height * 0.38, 42.0);
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, flapDepth)
      ..lineTo(size.width, 0);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _EnvelopeFlapPainter oldDelegate) =>
      oldDelegate.flapColor != flapColor;
}

/// Kaşe etiketi (StampLabel): pill with dashed outline and slight stamp tilt.
class StampLabel extends StatelessWidget {
  const StampLabel({
    super.key,
    required this.text,
    this.icon,
    this.color,
    this.backgroundColor,
    this.tilted = true,
  });

  final String text;
  final IconData? icon;
  final Color? color;
  final Color? backgroundColor;
  final bool tilted;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    final fg = color ?? palette.primary;
    final bg = backgroundColor ?? fg.withValues(alpha: 0.1);

    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: fg.withValues(alpha: 0.45),
          width: 1.1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              text.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.1,
              ),
            ),
          ),
        ],
      ),
    );

    if (!tilted) return badge;
    return Transform.rotate(
      angle: -0.02,
      child: badge,
    );
  }
}

class SectionEyebrow extends StatelessWidget {
  const SectionEyebrow(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        color: color ?? palette.mutedForeground,
        fontSize: 10.5,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.4,
      ),
    );
  }
}

class ErrorBanner extends StatelessWidget {
  const ErrorBanner({
    super.key,
    required this.message,
    this.onDismiss,
  });

  final String message;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: palette.destructive.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.destructive.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.error_outline, size: 18, color: palette.destructive),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: palette.foreground,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (onDismiss != null)
            IconButton(
              onPressed: onDismiss,
              icon: const Icon(Icons.close, size: 16),
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }
}

class LedgerProgressBar extends StatelessWidget {
  const LedgerProgressBar({
    super.key,
    required this.percent,
    this.color,
    this.height = 9,
  });

  final int percent;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    final clamped = percent.clamp(0, 100) / 100.0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: height,
        child: LinearProgressIndicator(
          value: clamped,
          backgroundColor: palette.muted,
          valueColor: AlwaysStoppedAnimation<Color>(color ?? palette.primary),
        ),
      ),
    );
  }
}

class DonutChartSlice {
  const DonutChartSlice({
    required this.label,
    required this.value,
    required this.formattedValue,
    required this.color,
  });

  final String label;
  final double value;
  final String formattedValue;
  final Color color;
}

/// Interactive Donut Chart for Dashboard, Income/Expense, Family, and Chat.
class InteractiveDonutChart extends StatefulWidget {
  const InteractiveDonutChart({
    super.key,
    required this.slices,
    required this.centerTitle,
    required this.centerValue,
    this.size = 180,
  });

  final List<DonutChartSlice> slices;
  final String centerTitle;
  final String centerValue;
  final double size;

  @override
  State<InteractiveDonutChart> createState() => _InteractiveDonutChartState();
}

class _InteractiveDonutChartState extends State<InteractiveDonutChart> {
  int? _selectedIndex;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    final positiveSlices =
        widget.slices.where((slice) => slice.value > 0).toList();
    final total =
        positiveSlices.fold<double>(0, (sum, item) => sum + item.value);

    if (positiveSlices.isEmpty || total <= 0) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: palette.muted.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: palette.border),
        ),
        child: Text(
          'Grafik için yeterli veri yok.',
          style: TextStyle(color: palette.mutedForeground, fontSize: 13),
        ),
      );
    }

    final activeSlice = _selectedIndex != null &&
            _selectedIndex! >= 0 &&
            _selectedIndex! < positiveSlices.length
        ? positiveSlices[_selectedIndex!]
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Center(
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                CustomPaint(
                  size: Size.square(widget.size),
                  painter: _DonutChartPainter(
                    slices: positiveSlices,
                    total: total,
                    selectedIndex: _selectedIndex,
                    strokeBackground: palette.card,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        activeSlice?.label ?? widget.centerTitle,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.mutedForeground,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        activeSlice?.formattedValue ?? widget.centerValue,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.foreground,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if (activeSlice != null)
                        Text(
                          '%${((activeSlice.value / total) * 100).round()}',
                          style: TextStyle(
                            color: palette.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...List<Widget>.generate(positiveSlices.length, (index) {
          final slice = positiveSlices[index];
          final percent = ((slice.value / total) * 100).round();
          final isSelected = _selectedIndex == index;
          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              setState(() {
                _selectedIndex = isSelected ? null : index;
              });
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: isSelected
                    ? palette.primary.withValues(alpha: 0.1)
                    : palette.background.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? palette.primary : palette.border,
                ),
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: slice.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      slice.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${slice.formattedValue} · %$percent',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _DonutChartPainter extends CustomPainter {
  const _DonutChartPainter({
    required this.slices,
    required this.total,
    required this.selectedIndex,
    required this.strokeBackground,
  });

  final List<DonutChartSlice> slices;
  final double total;
  final int? selectedIndex;
  final Color strokeBackground;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 16;
    var startAngle = -math.pi / 2;

    for (var i = 0; i < slices.length; i++) {
      final slice = slices[i];
      final sweepAngle = (slice.value / total) * 2 * math.pi;
      final isSelected = selectedIndex == i;
      final paint = Paint()
        ..color = slice.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 26 : 21
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle + 0.02,
        math.max(0.02, sweepAngle - 0.04),
        false,
        paint,
      );
      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) =>
      oldDelegate.slices != slices ||
      oldDelegate.total != total ||
      oldDelegate.selectedIndex != selectedIndex;
}
