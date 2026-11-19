import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/format/money.dart';
import '../../core/models/models.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';

/// Interactive donut chart for category expense breakdown.
/// Mirrors `frontend/components/SpendingChart.tsx` with touch slice selection.
class SpendingDonutChart extends StatefulWidget {
  const SpendingDonutChart({
    super.key,
    required this.totals,
    this.title = 'Kategori dağılımı',
    this.eyebrow = 'Harcama kırılımı',
    this.emptyTitle = 'Henüz gider dağılımı yok',
    this.emptyDescription = 'İlk gideri eklediğinde kategorilerin payları burada daire grafikte görünür.',
    this.embedded = false,
  });

  final List<TransactionCategoryTotal> totals;
  final String title;
  final String eyebrow;
  final String emptyTitle;
  final String emptyDescription;
  final bool embedded;

  @override
  State<SpendingDonutChart> createState() => _SpendingDonutChartState();
}

class _SpendingDonutChartState extends State<SpendingDonutChart> {
  int? _selectedIndex;

  List<TransactionCategoryTotal> get _positiveTotals {
    return widget.totals.where((t) => amountToKurus(t.amount) > 0).toList();
  }

  @override
  void didUpdateWidget(covariant SpendingDonutChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedIndex != null && _selectedIndex! >= _positiveTotals.length) {
      _selectedIndex = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    final items = _positiveTotals;

    final body = items.isEmpty
        ? _EmptyChartState(
            title: widget.emptyTitle,
            description: widget.emptyDescription,
          )
        : _buildDonutContent(context, palette, items);

    if (widget.embedded) return body;

    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(widget.eyebrow),
          const SizedBox(height: 6),
          Text(
            widget.title,
            style: context.displayStyle(size: 22),
          ),
          const SizedBox(height: 16),
          body,
        ],
      ),
    );
  }

  Widget _buildDonutContent(
    BuildContext context,
    LedgerPalette palette,
    List<TransactionCategoryTotal> items,
  ) {
    final totalKurus = items.fold<int>(0, (acc, item) => acc + amountToKurus(item.amount));
    final selected =
        _selectedIndex != null && _selectedIndex! < items.length ? items[_selectedIndex!] : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 560;
        final donutWidget = SizedBox(
          width: 210,
          height: 210,
          child: GestureDetector(
            onTapDown: (details) => _handleTap(details.localPosition, const Size(210, 210), items, totalKurus),
            child: CustomPaint(
              painter: _DonutPainter(
                values: items.map((i) => amountToKurus(i.amount).toDouble()).toList(),
                colors: List<Color>.generate(items.length, (i) => palette.chartColorAt(i)),
                selectedIndex: _selectedIndex,
                trackColor: palette.muted.withValues(alpha: 0.45),
                gapColor: palette.card,
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 26),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        selected?.categoryName ?? 'Toplam gider',
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: palette.mutedForeground,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          formatKurus(selected != null ? amountToKurus(selected.amount) : totalKurus),
                          style: context.displayStyle(size: 19).copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      if (selected != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          formatPercentTR(selected.percentage),
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: palette.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        final legendWidget = Column(
          children: [
            for (var i = 0; i < items.length; i++)
              _DonutLegendRow(
                color: palette.chartColorAt(i),
                label: items[i].categoryName,
                amountLabel: formatKurus(amountToKurus(items[i].amount)),
                percentLabel: formatPercentTR(items[i].percentage),
                selected: _selectedIndex == i,
                onTap: () {
                  setState(() {
                    _selectedIndex = _selectedIndex == i ? null : i;
                  });
                },
              ),
          ],
        );

        if (isWide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              donutWidget,
              const SizedBox(width: 24),
              Expanded(child: legendWidget),
            ],
          );
        }

        return Column(
          children: [
            Center(child: donutWidget),
            const SizedBox(height: 18),
            legendWidget,
          ],
        );
      },
    );
  }

  void _handleTap(
    Offset localPosition,
    Size size,
    List<TransactionCategoryTotal> items,
    int totalKurus,
  ) {
    if (totalKurus <= 0) return;
    final center = Offset(size.width / 2, size.height / 2);
    final dx = localPosition.dx - center.dx;
    final dy = localPosition.dy - center.dy;
    final radius = math.sqrt(dx * dx + dy * dy);
    final outer = size.width * 0.46;
    final inner = size.width * 0.25;
    if (radius < inner || radius > outer) {
      setState(() => _selectedIndex = null);
      return;
    }

    var angle = math.atan2(dy, dx) + math.pi / 2;
    if (angle < 0) angle += math.pi * 2;

    var cursor = 0.0;
    for (var i = 0; i < items.length; i++) {
      final sweep = (amountToKurus(items[i].amount) / totalKurus) * math.pi * 2;
      if (angle >= cursor && angle <= cursor + sweep) {
        setState(() => _selectedIndex = _selectedIndex == i ? null : i);
        return;
      }
      cursor += sweep;
    }
  }
}

class _DonutLegendRow extends StatelessWidget {
  const _DonutLegendRow({
    required this.color,
    required this.label,
    required this.amountLabel,
    required this.percentLabel,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final String label;
  final String amountLabel;
  final String percentLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? palette.primary.withValues(alpha: 0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? palette.primary.withValues(alpha: 0.45) : palette.border.withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              amountLabel,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: palette.muted.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                percentLabel,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: palette.mutedForeground,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({
    required this.values,
    required this.colors,
    required this.selectedIndex,
    required this.trackColor,
    required this.gapColor,
  });

  final List<double> values;
  final List<Color> colors;
  final int? selectedIndex;
  final Color trackColor;
  final Color gapColor;

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<double>(0, (sum, v) => sum + math.max(0, v));
    final center = Offset(size.width / 2, size.height / 2);
    final stroke = size.width * 0.16;
    final radius = size.width * 0.36;

    if (total <= 0) {
      final trackPaint = Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke;
      canvas.drawCircle(center, radius, trackPaint);
      return;
    }

    var startAngle = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final value = math.max(0.0, values[i]);
      if (value <= 0) continue;
      final sweep = (value / total) * math.pi * 2;
      final isSelected = selectedIndex == i;
      final dimmed = selectedIndex != null && !isSelected;

      final paint = Paint()
        ..color = dimmed ? colors[i].withValues(alpha: 0.35) : colors[i]
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.butt
        ..strokeWidth = isSelected ? stroke + 5 : stroke;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: isSelected ? radius + 2 : radius),
        startAngle,
        sweep,
        false,
        paint,
      );

      if (values.length > 1) {
        final gapPaint = Paint()
          ..color = gapColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
        final gx = center.dx + math.cos(startAngle) * (radius + stroke * 0.65);
        final gy = center.dy + math.sin(startAngle) * (radius + stroke * 0.65);
        final ix = center.dx + math.cos(startAngle) * (radius - stroke * 0.65);
        final iy = center.dy + math.sin(startAngle) * (radius - stroke * 0.65);
        canvas.drawLine(Offset(ix, iy), Offset(gx, gy), gapPaint);
      }

      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) {
    return oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.values.length != values.length ||
        oldDelegate.gapColor != gapColor;
  }
}

class _EmptyChartState extends StatelessWidget {
  const _EmptyChartState({required this.title, required this.description});

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.primary.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: context.displayStyle(size: 18)),
          const SizedBox(height: 6),
          Text(
            description,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
          ),
        ],
      ),
    );
  }
}
