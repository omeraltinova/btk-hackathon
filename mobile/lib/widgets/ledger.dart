import 'package:flutter/material.dart';

import '../core/theme.dart';

class LedgerSheet extends StatelessWidget {
  const LedgerSheet({super.key, required this.child, this.padding = const EdgeInsets.all(18)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final kid = KidThemeMarker.of(context);
    final scheme = Theme.of(context).colorScheme;
    final radius = kid ? 36.0 : 32.0;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: scheme.outline),
        boxShadow: kid ? [hardShadowAccent(context, kid: true)] : [hardShadowPrimary(context)],
      ),
      padding: padding,
      child: kid
          ? child
          : Stack(
              children: [
                Positioned.fill(child: CustomPaint(painter: _LedgerLinesPainter(scheme))),
                Padding(padding: const EdgeInsets.only(left: 28), child: child),
              ],
            ),
    );
  }
}

class _LedgerLinesPainter extends CustomPainter {
  _LedgerLinesPainter(this.scheme);
  final ColorScheme scheme;
  @override
  void paint(Canvas canvas, Size size) {
    final rulePaint = Paint()..color = scheme.outline.withValues(alpha: 0.6);
    final marginPaint = Paint()..color = scheme.error.withValues(alpha: 0.28);
    final gap = 34.0;
    for (double y = gap; y < size.height; y += gap) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), rulePaint);
    }
    canvas.drawLine(const Offset(26, 0), Offset(26, size.height), marginPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => oldDelegate != _LedgerLinesPainter(scheme);
}

class ExtensionOverride extends InheritedWidget {
  const ExtensionOverride({super.key, required super.child, required this.isKid});
  final bool isKid;
  static bool of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<ExtensionOverride>()?.isKid ?? false;
  }

  @override
  bool updateShouldNotify(ExtensionOverride oldWidget) => isKid != oldWidget.isKid;
}

class KidThemeMarker extends ThemeExtension<KidThemeMarker> {
  const KidThemeMarker({required this.isKid});
  final bool isKid;
  static bool of(BuildContext context) {
    return Theme.of(context).extension<KidThemeMarker>()?.isKid ?? false;
  }

  @override
  KidThemeMarker copyWith({bool? isKid}) => KidThemeMarker(isKid: isKid ?? this.isKid);
  @override
  KidThemeMarker lerp(ThemeExtension<KidThemeMarker>? other, double t) => this;
}

class ReceiptTape extends StatelessWidget {
  const ReceiptTape({super.key, required this.child, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final kid = KidThemeMarker.of(context);
    final scheme = Theme.of(context).colorScheme;
    if (kid) {
      return Container(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: scheme.primary.withValues(alpha: 0.4)),
        ),
        padding: padding,
        child: child,
      );
    }
    return ClipPath(
      clipper: _ZigZagClipper(teeth: 14, depth: 11),
      child: Container(
        color: scheme.surface,
        padding: padding,
        child: child,
      ),
    );
  }
}

class _ZigZagClipper extends CustomClipper<Path> {
  _ZigZagClipper({required this.teeth, required this.depth});
  final int teeth;
  final double depth;
  @override
  Path getClip(Size size) {
    final path = Path();
    final w = size.width / teeth;
    path.moveTo(0, depth);
    for (int i = 0; i < teeth; i++) {
      path.lineTo(w * (i + 0.5), 0);
      path.lineTo(w * (i + 1), depth);
    }
    path.lineTo(size.width, size.height - depth);
    for (int i = teeth - 1; i >= 0; i--) {
      path.lineTo(w * (i + 0.5), size.height);
      path.lineTo(w * i, size.height - depth);
    }
    path.close();
    return path;
  }

  @override
  bool shouldReclip(_ZigZagClipper oldClipper) => oldClipper.teeth != teeth;
}

class EnvelopeCard extends StatelessWidget {
  const EnvelopeCard({super.key, required this.title, required this.spent, required this.budget, required this.progress});
  final String title;
  final String spent;
  final String budget;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final kid = KidThemeMarker.of(context);
    return Container(
      decoration: BoxDecoration(
        color: scheme.secondary.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(kid ? 30 : 28),
        border: Border.all(color: scheme.outline),
      ),
      padding: const EdgeInsets.all(16),
      child: CustomPaint(
        painter: kid ? null : _EnvelopeX(scheme.outline),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text('$spent / $budget', style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 10),
            LinearProgressIndicator(value: progress.clamp(0, 1), minHeight: 8, borderRadius: BorderRadius.circular(99)),
          ],
        ),
      ),
    );
  }
}

class _EnvelopeX extends CustomPainter {
  _EnvelopeX(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color.withValues(alpha: 0.45)..strokeWidth = 1.2;
    canvas.drawLine(Offset.zero, Offset(size.width, size.height), paint);
    canvas.drawLine(Offset(size.width, 0), Offset(0, size.height), paint);
  }

  @override
  bool shouldRepaint(_EnvelopeX old) => old.color != color;
}

class StampChip extends StatelessWidget {
  const StampChip({super.key, required this.label, this.foreground, this.background});
  final String label;
  final Color? foreground;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = foreground ?? scheme.primary;
    final bg = background ?? scheme.surface;
    return Transform.rotate(
      angle: KidThemeMarker.of(context) ? 0 : -0.026,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color, style: KidThemeMarker.of(context) ? BorderStyle.solid : BorderStyle.solid),
        ),
        child: Text(
          label.toUpperCase(),
          style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 1.9),
        ),
      ),
    );
  }
}

class ActiveBadge extends StatelessWidget {
  const ActiveBadge({super.key, required this.label});
  final String label;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.tertiary.withValues(alpha: 0.32),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: scheme.tertiary.withValues(alpha: 0.55)),
      ),
      child: Text(label.toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }
}
