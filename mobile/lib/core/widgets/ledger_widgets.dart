import 'package:flutter/material.dart';

import '../format/tl_format.dart';
import '../theme/app_palette.dart';

/// Household-ledger visual primitives — the Flutter counterpart of the CSS
/// utility classes in `frontend/app/globals.css` (.ledger-sheet, .receipt-tape,
/// .cash-envelope, .stamp-label, .binder-holes).
///
/// The web app layers ruled lines, zigzag receipt edges, envelope flaps and
/// rotated stamps to feel like a family finance notebook instead of a generic
/// SaaS dashboard. These widgets recreate that language natively.

/// Ruled notebook paper + border + warm shadow. The workhorse surface.
class LedgerCard extends StatelessWidget {
  const LedgerCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.ledgerLines = true,
    this.binderHoles = false,
    this.color,
    this.onTap,
    this.margin = EdgeInsets.zero,
  });

  final Widget child;
  final EdgeInsets padding;
  final bool ledgerLines;
  final bool binderHoles;
  final Color? color;
  final VoidCallback? onTap;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final effectiveColor = color ?? palette.card;

    Widget content = Container(
      margin: margin,
      decoration: BoxDecoration(
        color: effectiveColor,
        borderRadius: BorderRadius.circular(palette.radius),
        border: Border.all(color: palette.border.withValues(alpha: 0.9)),
        boxShadow: [
          BoxShadow(
            color: palette.isDark
                ? Colors.black.withValues(alpha: 0.35)
                : palette.accent.withValues(alpha: 0.16),
            offset: const Offset(5, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(palette.radius - 1),
        child: CustomPaint(
          painter: ledgerLines && !palette.isKid
              ? _LedgerLinesPainter(palette)
              : null,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );

    if (binderHoles && !palette.isKid) {
      content = Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: CustomPaint(
              size: const Size(18, double.infinity),
              painter: _BinderHolesPainter(palette),
            ),
          ),
          Padding(padding: const EdgeInsets.only(left: 12), child: content),
        ],
      );
    }

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(palette.radius),
        child: content,
      );
    }
    return content;
  }
}

class _LedgerLinesPainter extends CustomPainter {
  const _LedgerLinesPainter(this.palette);

  final AppPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = palette.border.withValues(alpha: 0.22)
      ..strokeWidth = 0.8;
    const spacing = 28.0;
    for (var y = spacing * 2.6; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_LedgerLinesPainter oldDelegate) =>
      oldDelegate.palette != palette;
}

class _BinderHolesPainter extends CustomPainter {
  const _BinderHolesPainter(this.palette);

  final AppPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final ringPaint = Paint()
      ..color = palette.border.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final fillPaint = Paint()..color = palette.background;
    const spacing = 64.0;
    for (var y = 26.0; y < size.height; y += spacing) {
      canvas.drawCircle(Offset(9, y), 4.4, fillPaint);
      canvas.drawCircle(Offset(9, y), 4.4, ringPaint);
    }
  }

  @override
  bool shouldRepaint(_BinderHolesPainter oldDelegate) =>
      oldDelegate.palette != palette;
}

/// Receipt-tape surface with zigzag torn edges on top and bottom.
class ReceiptTape extends StatelessWidget {
  const ReceiptTape({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 22, 16, 22),
    this.color,
    this.margin = EdgeInsets.zero,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    return Container(
      margin: margin,
      child: palette.isKid
          ? Container(
              decoration: BoxDecoration(
                color: color ?? palette.card,
                borderRadius: BorderRadius.circular(palette.radius),
                border: Border.all(
                  color: palette.primary.withValues(alpha: 0.4),
                  width: 1.6,
                  // Flutter has no dashed border; kid mode uses a solid soft line.
                ),
                boxShadow: [
                  BoxShadow(
                    color: palette.primary.withValues(alpha: 0.16),
                    offset: const Offset(0, 10),
                    blurRadius: 30,
                  ),
                ],
              ),
              padding: padding,
              child: child,
            )
          : ClipPath(
              clipper: _ZigzagClipper(),
              child: CustomPaint(
                painter: _ReceiptTexturePainter(palette),
                child: Container(
                  color: color ?? palette.card,
                  padding: padding,
                  child: child,
                ),
              ),
            ),
    );
  }
}

class _ZigzagClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    const tooth = 7.0;
    const height = 6.0;
    final path = Path()..moveTo(0, height);
    var x = 0.0;
    var up = true;
    while (x < size.width) {
      x += tooth;
      path.lineTo(x.clamp(0, size.width), up ? 0 : height);
      up = !up;
    }
    path.lineTo(size.width, size.height - height);
    x = size.width;
    up = true;
    while (x > 0) {
      x -= tooth;
      path.lineTo(
        x.clamp(0, size.width),
        up ? size.height : size.height - height,
      );
      up = !up;
    }
    path.close();
    return path;
  }

  @override
  bool shouldReclip(_ZigzagClipper oldClipper) => false;
}

class _ReceiptTexturePainter extends CustomPainter {
  const _ReceiptTexturePainter(this.palette);

  final AppPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = palette.border.withValues(alpha: 0.14)
      ..strokeWidth = 0.7;
    const spacing = 12.0;
    for (var y = spacing; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_ReceiptTexturePainter oldDelegate) =>
      oldDelegate.palette != palette;
}

/// Rotated rubber-stamp label ("kaşe"). Keeps the no-color-in-body contract
/// from the web: the default accent styling can always be overridden by the
/// caller via [background]/[foreground].
class StampLabel extends StatelessWidget {
  const StampLabel(
    this.text, {
    super.key,
    this.background,
    this.foreground,
    this.rotate = true,
    this.fontSize = 11,
  });

  final String text;
  final Color? background;
  final Color? foreground;
  final bool rotate;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final bg = background ??
        (palette.isKid
            ? palette.accent.withValues(alpha: 0.32)
            : palette.accent.withValues(alpha: 0.38));
    final fg = foreground ?? palette.accentForeground;
    final label = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: fg.withValues(alpha: 0.55), width: 1.2),
        borderRadius: palette.isKid
            ? BorderRadius.circular(999)
            : BorderRadius.circular(4),
      ),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
          color: fg,
          height: 1.1,
        ),
      ),
    );
    if (!rotate || palette.isKid) return label;
    return Transform.rotate(angle: -0.035, child: label);
  }
}

/// Cash-envelope styled block — the "zarf" money metaphor.
class CashEnvelope extends StatelessWidget {
  const CashEnvelope({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.tint,
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color? tint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final base = tint ?? palette.secondary;
    final content = Container(
      decoration: BoxDecoration(
        color: palette.isKid
            ? Color.alphaBlend(base.withValues(alpha: 0.55), palette.card)
            : Color.alphaBlend(base.withValues(alpha: 0.62), palette.card),
        borderRadius: BorderRadius.circular(palette.isKid ? 28 : palette.radius),
        border: Border.all(color: palette.border.withValues(alpha: 0.8)),
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: palette.isKid ? null : _EnvelopeFlapPainter(palette),
        child: Padding(padding: padding, child: child),
      ),
    );
    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(palette.isKid ? 28 : palette.radius),
        child: content,
      );
    }
    return content;
  }
}

class _EnvelopeFlapPainter extends CustomPainter {
  const _EnvelopeFlapPainter(this.palette);

  final AppPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = palette.border.withValues(alpha: 0.45)
      ..strokeWidth = 1.0;
    // Envelope flap diagonals, like the web ::before gradients.
    canvas.drawLine(Offset(0, 0), Offset(size.width / 2, size.height * 0.42), paint);
    canvas.drawLine(
      Offset(size.width, 0),
      Offset(size.width / 2, size.height * 0.42),
      paint,
    );
  }

  @override
  bool shouldRepaint(_EnvelopeFlapPainter oldDelegate) =>
      oldDelegate.palette != palette;
}

/// Section title row: stamp label on the left, optional trailing action.
class LedgerSectionHeader extends StatelessWidget {
  const LedgerSectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.padding = const EdgeInsets.only(bottom: 10),
  });

  final String title;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontFamily: 'Afacad',
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: palette.foreground,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Formatted money text — always Turkish `1.250,50 ₺`.
class MoneyText extends StatelessWidget {
  const MoneyText(
    this.amount, {
    super.key,
    this.type,
    this.style,
    this.signAware = false,
  });

  /// Decimal string from the API ("1250.50").
  final String amount;

  /// 'income'|'expense' — when set, renders signed via
  /// [formatTransactionAmount].
  final String? type;

  final TextStyle? style;

  /// Color income green / expense foreground (only when [type] is set).
  final bool signAware;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final formatted =
        type != null ? formatTransactionAmount(amount, type!) : formatAmount(amount);
    final base = style ?? Theme.of(context).textTheme.titleMedium;
    Color? color;
    if (signAware && type != null) {
      color = type == 'income' ? palette.primary : palette.foreground;
    }
    return Text(formatted, style: base?.copyWith(color: color));
  }
}

/// Turkish empty state with friendly icon + optional action.
class EmptyLedger extends StatelessWidget {
  const EmptyLedger({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.secondary.withValues(alpha: 0.5),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 30, color: palette.secondaryForeground),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: palette.mutedForeground),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 14),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Small severity-colored dot + label used across insights and statuses.
class StatusChip extends StatelessWidget {
  const StatusChip(
    this.label, {
    super.key,
    this.severity = 'info',
    this.icon,
  });

  final String label;
  final String severity;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final color = palette.severityColor(severity);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: palette.isDark ? 0.22 : 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
