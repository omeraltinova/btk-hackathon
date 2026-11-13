import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/format/tl_format.dart';
import '../core/theme/app_palette.dart';

/// Warm graph-paper background used behind every screen.
class LedgerBackground extends StatelessWidget {
  const LedgerBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.background,
            Color.alphaBlend(
              palette.accent.withValues(alpha: palette.isDark ? 0.05 : 0.08),
              palette.background,
            ),
          ],
        ),
      ),
      child: CustomPaint(
        painter: _GridPainter(color: palette.rule),
        child: child,
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..strokeWidth = 0.7;
    const step = 44.0;
    for (var x = 0.0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Ruled notebook sheet with a hard offset shadow — the primary surface.
class LedgerSheet extends StatelessWidget {
  const LedgerSheet({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin,
    this.radius,
    this.color,
    this.showRules = true,
    this.shadow = true,
    this.onTap,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double? radius;
  final Color? color;
  final bool showRules;
  final bool shadow;
  final VoidCallback? onTap;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final effectiveRadius = radius ?? (palette.isKid ? 24 : 18);
    final borderRadius = BorderRadius.circular(effectiveRadius);
    final content = Container(
      decoration: BoxDecoration(
        color: color ?? palette.card,
        borderRadius: borderRadius,
        border: Border.all(color: borderColor ?? palette.border),
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: palette.paperShadow,
                  offset: const Offset(5, 6),
                  blurRadius: 0,
                ),
              ]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: showRules
          ? CustomPaint(
              painter: _RuledPaperPainter(
                color: palette.rule,
                marginColor: palette.destructive.withValues(alpha: 0.16),
                isKid: palette.isKid,
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Padding(padding: padding, child: child),
              ),
            )
          : Material(
              type: MaterialType.transparency,
              child: Padding(padding: padding, child: child),
            ),
    );

    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: onTap == null
          ? content
          : Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: borderRadius,
                onTap: onTap,
                child: content,
              ),
            ),
    );
  }
}

class _RuledPaperPainter extends CustomPainter {
  _RuledPaperPainter({
    required this.color,
    required this.marginColor,
    required this.isKid,
  });

  final Color color;
  final Color marginColor;
  final bool isKid;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..strokeWidth = 0.8;
    const step = 34.0;
    for (var y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    if (!isKid) {
      final margin = Paint()
        ..color = marginColor
        ..strokeWidth = 1.1;
      canvas.drawLine(const Offset(26, 0), Offset(26, size.height), margin);
    }
  }

  @override
  bool shouldRepaint(covariant _RuledPaperPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.isKid != isKid;
}

/// Receipt-tape surface with torn (zigzag) top and bottom edges.
class ReceiptTape extends StatelessWidget {
  const ReceiptTape({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 22, 16, 22),
    this.color,
    this.radius = 4,
    this.shadow = true,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final double radius;
  final bool shadow;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final clipper = _ReceiptClipper(tooth: palette.isKid ? 7 : 8, depth: 6);
    final content = ClipPath(
      clipper: clipper,
      child: Container(
        color: color ?? palette.card,
        padding: padding,
        child: CustomPaint(
          painter: _ReceiptLinesPainter(color: palette.rule),
          child: child,
        ),
      ),
    );
    final wrapped = shadow
        ? CustomPaint(
            painter: _ReceiptShadowPainter(
              clipper: clipper,
              color: palette.paperShadow,
            ),
            child: content,
          )
        : content;
    if (onTap == null) return wrapped;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: wrapped,
    );
  }
}

class _ReceiptClipper extends CustomClipper<Path> {
  _ReceiptClipper({required this.tooth, required this.depth});

  final double tooth;
  final double depth;

  @override
  Path getClip(Size size) {
    final path = Path();
    path.moveTo(0, depth);
    var x = 0.0;
    while (x < size.width) {
      path.lineTo(math.min(x + tooth, size.width), 0);
      path.lineTo(math.min(x + tooth * 2, size.width), depth);
      x += tooth * 2;
    }
    path.lineTo(size.width, size.height - depth);
    x = size.width;
    while (x > 0) {
      path.lineTo(math.max(x - tooth, 0), size.height);
      path.lineTo(math.max(x - tooth * 2, 0), size.height - depth);
      x -= tooth * 2;
    }
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant _ReceiptClipper oldClipper) =>
      oldClipper.tooth != tooth || oldClipper.depth != depth;
}

class _ReceiptShadowPainter extends CustomPainter {
  _ReceiptShadowPainter({required this.clipper, required this.color});

  final _ReceiptClipper clipper;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = clipper.getClip(size);
    canvas.save();
    canvas.translate(4, 5);
    canvas.drawPath(path, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ReceiptShadowPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _ReceiptLinesPainter extends CustomPainter {
  _ReceiptLinesPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..strokeWidth = 0.7;
    const step = 30.0;
    for (var y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ReceiptLinesPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Rotated dashed stamp used for labels like `Gerçek veri defteri`.
class StampLabel extends StatelessWidget {
  const StampLabel(
    this.text, {
    super.key,
    this.color,
    this.background,
    this.rotate = true,
    this.icon,
  });

  final String text;
  final Color? color;
  final Color? background;
  final bool rotate;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final foreground = color ?? palette.primary;
    final content = CustomPaint(
      painter: _DashedBorderPainter(color: foreground.withValues(alpha: 0.7)),
      child: Container(
        color: background ?? Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 12, color: foreground),
              const SizedBox(width: 4),
            ],
            Text(
              TlFormat.trUpper(text),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
    if (!rotate) return content;
    return Transform.rotate(angle: -0.026, child: content);
  }
}

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    const dash = 5.0;
    const gap = 3.0;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4)),
      );
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(
          metric.extractPath(
            distance,
            math.min(distance + dash, metric.length),
          ),
          paint,
        );
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Cash-envelope summary tile with a folded flap motif.
class EnvelopeCard extends StatelessWidget {
  const EnvelopeCard({
    super.key,
    required this.label,
    required this.value,
    this.detail,
    this.icon,
    this.tone = EnvelopeTone.neutral,
    this.onTap,
  });

  final String label;
  final String value;
  final String? detail;
  final IconData? icon;
  final EnvelopeTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final (background, foreground, accent) = switch (tone) {
      EnvelopeTone.primary => (
        palette.primary,
        palette.primaryForeground,
        palette.primaryForeground.withValues(alpha: 0.7),
      ),
      EnvelopeTone.accent => (
        palette.accent,
        palette.accentForeground,
        palette.accentForeground.withValues(alpha: 0.7),
      ),
      EnvelopeTone.savings => (
        palette.savingsSoft,
        palette.savings,
        palette.savings.withValues(alpha: 0.7),
      ),
      EnvelopeTone.neutral => (
        palette.card,
        palette.foreground,
        palette.mutedForeground,
      ),
    };
    final card = Container(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(palette.isKid ? 22 : 16),
        border: Border.all(
          color: tone == EnvelopeTone.neutral
              ? palette.border
              : Colors.transparent,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: _EnvelopeFoldPainter(
          color: foreground.withValues(alpha: 0.09),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 15, color: accent),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: accent, letterSpacing: 0.4),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(color: foreground, fontSize: 20),
                ),
              ),
              if (detail != null) ...[
                const SizedBox(height: 4),
                Text(
                  detail!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: accent, fontSize: 11),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (onTap == null) return card;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: card,
    );
  }
}

enum EnvelopeTone { neutral, primary, accent, savings }

class _EnvelopeFoldPainter extends CustomPainter {
  _EnvelopeFoldPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path()
      ..moveTo(0, size.height * 0.72)
      ..lineTo(size.width * 0.5, size.height)
      ..lineTo(size.width, size.height * 0.72);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _EnvelopeFoldPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Eyebrow + title + optional trailing action.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.trailing,
    this.subtitle,
  });

  final String title;
  final String? eyebrow;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow != null) ...[
                Text(
                  eyebrow!.toUpperCase(),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: palette.mutedForeground,
                    letterSpacing: 1.4,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 3),
              ],
              Text(title, style: Theme.of(context).textTheme.headlineSmall),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}

class MoneyText extends StatelessWidget {
  const MoneyText(
    this.text, {
    super.key,
    this.color,
    this.size,
    this.weight,
    this.align = TextAlign.left,
  });

  final String text;
  final Color? color;
  final double? size;
  final FontWeight? weight;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Text(
      text,
      textAlign: align,
      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
        color: color ?? palette.foreground,
        fontSize: size,
        fontWeight: weight,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    this.color,
    this.background,
    this.icon,
  });

  final String label;
  final Color? color;
  final Color? background;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final foreground = color ?? palette.mutedForeground;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background ?? foreground.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
              fontSize: 10.5,
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    this.message,
    this.icon = Icons.receipt_long_outlined,
    this.action,
  });

  final String title;
  final String? message;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: palette.secondary,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: palette.secondaryForeground, size: 27),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

class LoadingBlock extends StatelessWidget {
  const LoadingBlock({super.key, this.label = 'Yükleniyor...'});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 26),
      child: Column(
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: palette.primary,
            ),
          ),
          const SizedBox(height: 10),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class ErrorNote extends StatelessWidget {
  const ErrorNote(this.message, {super.key, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.destructive.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.destructive.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, size: 18, color: palette.destructive),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: palette.destructive),
            ),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Tekrar dene')),
        ],
      ),
    );
  }
}

class SoftDivider extends StatelessWidget {
  const SoftDivider({super.key, this.height = 18});

  final double height;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: height / 2),
      child: Row(
        children: List.generate(
          40,
          (index) => Expanded(
            child: Container(
              height: 1,
              color: index.isEven
                  ? palette.border.withValues(alpha: 0.8)
                  : Colors.transparent,
            ),
          ),
        ),
      ),
    );
  }
}

void showAppSnack(
  BuildContext context,
  String message, {
  SnackBarAction? action,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), action: action));
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Onayla',
  String cancelLabel = 'Vazgeç',
  bool destructive = false,
}) async {
  final palette = AppPalette.of(context);
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(cancelLabel),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: palette.destructive)
              : null,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}
