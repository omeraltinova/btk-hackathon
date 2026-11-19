import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../theme/ledger_tokens.dart';

/// Interactive inline financial chart for AI Coach responses (`bar`, `pie`, `monthly`).
/// Mirrors `frontend/components/ChatChart.tsx`.
class ChatChartWidget extends StatefulWidget {
  const ChatChartWidget({
    super.key,
    required this.spec,
  });

  final ChatChartSpec spec;

  @override
  State<ChatChartWidget> createState() => _ChatChartWidgetState();
}

class _ChatChartWidgetState extends State<ChatChartWidget> {
  int? _selectedIndex;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    if (widget.spec.data.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border.withValues(alpha: 0.75)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.spec.title.isNotEmpty)
            Text(
              widget.spec.title,
              style: context.displayStyle(size: 16),
            ),
          if (widget.spec.subtitle.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              widget.spec.subtitle,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
            ),
          ],
          const SizedBox(height: 12),
          if (widget.spec.type == 'pie')
            _buildPieChart(context, palette)
          else if (widget.spec.type == 'monthly')
            _buildMonthlyChart(context, palette)
          else
            _buildBarChart(context, palette),
        ],
      ),
    );
  }

  Widget _buildBarChart(BuildContext context, LedgerPalette palette) {
    final points = widget.spec.data;
    final maxVal = points.fold<double>(1.0, (m, p) => math.max(m, p.value));

    return Column(
      children: [
        for (var i = 0; i < points.length; i++) ...[
          InkWell(
            onTap: () => setState(() => _selectedIndex = _selectedIndex == i ? null : i),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
              decoration: BoxDecoration(
                color: _selectedIndex == i ? palette.primary.withValues(alpha: 0.08) : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          points[i].label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        points[i].valueFormatted,
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Container(
                    height: 9,
                    decoration: BoxDecoration(
                      color: palette.muted.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: (points[i].value / maxVal).clamp(0.0, 1.0),
                        child: Container(
                          decoration: BoxDecoration(
                            color: palette.chartColorAt(i),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (i < points.length - 1) const SizedBox(height: 6),
        ],
      ],
    );
  }

  Widget _buildMonthlyChart(BuildContext context, LedgerPalette palette) {
    final labels = <String>[];
    final byLabel = <String, ({ChatChartPoint? income, ChatChartPoint? expense, ChatChartPoint? single})>{};

    for (final point in widget.spec.data) {
      if (!byLabel.containsKey(point.label)) {
        labels.add(point.label);
        byLabel[point.label] = (income: null, expense: null, single: null);
      }
      final prev = byLabel[point.label]!;
      final s = point.series?.toLowerCase() ?? '';
      if (s == 'income' || s == 'gelir') {
        byLabel[point.label] = (income: point, expense: prev.expense, single: prev.single);
      } else if (s == 'expense' || s == 'gider') {
        byLabel[point.label] = (income: prev.income, expense: point, single: prev.single);
      } else {
        byLabel[point.label] = (income: prev.income, expense: prev.expense, single: point);
      }
    }

    final maxVal = widget.spec.data.fold<double>(1.0, (m, p) => math.max(m, p.value));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            _SeriesPill(color: palette.primary, label: 'Gelir'),
            _SeriesPill(color: palette.accent, label: 'Gider'),
          ],
        ),
        const SizedBox(height: 10),
        for (final label in labels) ...[
          Builder(
            builder: (context) {
              final bucket = byLabel[label]!;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.card.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.border.withValues(alpha: 0.6)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    if (bucket.income != null) ...[
                      const SizedBox(height: 6),
                      _MonthlySeriesBar(
                        seriesLabel: 'Gelir',
                        point: bucket.income!,
                        maxVal: maxVal,
                        color: palette.primary,
                      ),
                    ],
                    if (bucket.expense != null) ...[
                      const SizedBox(height: 6),
                      _MonthlySeriesBar(
                        seriesLabel: 'Gider',
                        point: bucket.expense!,
                        maxVal: maxVal,
                        color: palette.accent,
                      ),
                    ],
                    if (bucket.income == null && bucket.expense == null && bucket.single != null) ...[
                      const SizedBox(height: 6),
                      _MonthlySeriesBar(
                        seriesLabel: '',
                        point: bucket.single!,
                        maxVal: maxVal,
                        color: palette.primary,
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _buildPieChart(BuildContext context, LedgerPalette palette) {
    final points = widget.spec.data.where((p) => p.value > 0).toList();
    if (points.isEmpty) {
      return Text(
        'Grafik verisi bulunmuyor.',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
      );
    }

    final total = points.fold<double>(0, (sum, p) => sum + p.value);
    final selected = _selectedIndex != null && _selectedIndex! < points.length
        ? points[_selectedIndex!]
        : null;

    return Column(
      children: [
        SizedBox(
          width: 170,
          height: 170,
          child: CustomPaint(
            painter: _ChatPiePainter(
              points: points,
              colors: List<Color>.generate(points.length, (i) => palette.chartColorAt(i)),
              selectedIndex: _selectedIndex,
              gapColor: palette.card,
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      selected?.label ?? 'Dağılım',
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      selected?.valueFormatted ?? '${points.length} kalem',
                      textAlign: TextAlign.center,
                      style: context.displayStyle(size: 14),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < points.length; i++)
          InkWell(
            onTap: () => setState(() => _selectedIndex = _selectedIndex == i ? null : i),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: palette.chartColorAt(i), shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      points[i].label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    points[i].valueFormatted,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '%${((points[i].value / (total > 0 ? total : 1)) * 100).round()}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _SeriesPill extends StatelessWidget {
  const _SeriesPill({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class _MonthlySeriesBar extends StatelessWidget {
  const _MonthlySeriesBar({
    required this.seriesLabel,
    required this.point,
    required this.maxVal,
    required this.color,
  });

  final String seriesLabel;
  final ChatChartPoint point;
  final double maxVal;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    return Row(
      children: [
        if (seriesLabel.isNotEmpty)
          SizedBox(
            width: 44,
            child: Text(
              seriesLabel,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
            ),
          ),
        Expanded(
          child: Container(
            height: 8,
            decoration: BoxDecoration(
              color: palette.muted.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(999),
            ),
            clipBehavior: Clip.antiAlias,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: (point.value / maxVal).clamp(0.0, 1.0),
                child: Container(color: color),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          point.valueFormatted,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _ChatPiePainter extends CustomPainter {
  const _ChatPiePainter({
    required this.points,
    required this.colors,
    required this.selectedIndex,
    required this.gapColor,
  });

  final List<ChatChartPoint> points;
  final List<Color> colors;
  final int? selectedIndex;
  final Color gapColor;

  @override
  void paint(Canvas canvas, Size size) {
    final total = points.fold<double>(0, (s, p) => s + p.value);
    if (total <= 0) return;

    final center = Offset(size.width / 2, size.height / 2);
    final stroke = size.width * 0.16;
    final radius = size.width * 0.36;

    var start = -math.pi / 2;
    for (var i = 0; i < points.length; i++) {
      final sweep = (points[i].value / total) * math.pi * 2;
      final isSelected = selectedIndex == i;
      final paint = Paint()
        ..color = selectedIndex != null && !isSelected ? colors[i].withValues(alpha: 0.35) : colors[i]
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? stroke + 4 : stroke;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: isSelected ? radius + 2 : radius),
        start,
        sweep,
        false,
        paint,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _ChatPiePainter oldDelegate) {
    return oldDelegate.selectedIndex != selectedIndex || oldDelegate.points.length != points.length;
  }
}
