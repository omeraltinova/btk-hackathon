/// In-chat chart card — Flutter port of the web's `ChatChart`
/// (frontend/components/ChatChart.tsx) using fl_chart.
///
/// - Values are filtered to finite; pie/bar additionally drop `value <= 0`.
/// - Empty/invalid specs render a dashed "no data" box.
/// - bar: label + horizontal bar + formatted value rows, plus a legend;
/// - pie: donut chart with a `label · value · %` legend;
/// - monthly: grouped vertical bars per month with a per-series legend.
library;

import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app_theme.dart';
import '../../data/models.dart';
import '../../shared/widgets.dart';

class ChatChartCard extends StatelessWidget {
  final ChatChartSpec spec;

  const ChatChartCard({super.key, required this.spec});

  static final NumberFormat _tryFormat = NumberFormat('#,##0.00', 'tr_TR');

  static String _formatTry(double value) => '${_tryFormat.format(value)} ₺';

  static Color _colorFor(int index) =>
      AppPalette.chartPalette[index % AppPalette.chartPalette.length];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final finite =
        spec.data.where((point) => point.value.isFinite).toList();
    final drawable = spec.type == 'monthly'
        ? finite
        : finite.where((point) => point.value > 0).toList();
    final hasPositiveValue = drawable.any((point) => point.value > 0);

    if (drawable.isEmpty || !hasPositiveValue) {
      return _DashedBox(
        color: scheme.outline.withValues(alpha: 0.8),
        radius: 14,
        child: Text(
          'Grafik için yeterli veri yok.',
          style: TextStyle(
            fontSize: 13,
            color: scheme.onSurface.withValues(alpha: 0.55),
          ),
        ),
      );
    }

    final icon = switch (spec.type) {
      'pie' => Icons.pie_chart_rounded,
      'monthly' => Icons.trending_up_rounded,
      _ => Icons.bar_chart_rounded,
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      spec.title,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    if (spec.subtitle != null && spec.subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        spec.subtitle!,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: scheme.onSurface.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 16, color: scheme.primary),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (spec.type == 'pie')
            _PieView(data: drawable, colorFor: _colorFor)
          else if (spec.type == 'monthly')
            _MonthlyView(data: drawable, colorFor: _colorFor)
          else
            _BarView(data: drawable, colorFor: _colorFor),
        ],
      ),
    );
  }
}

/// Horizontal bar rows: label + usage bar + formatted value (web parity for
/// the horizontal layout, adapted to simple rows for narrow screens).
class _BarView extends StatelessWidget {
  final List<ChatChartPoint> data;
  final Color Function(int index) colorFor;

  const _BarView({required this.data, required this.colorFor});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final maxValue =
        data.fold<double>(0, (max, point) => math.max(max, point.value));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < data.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == data.length - 1 ? 0 : 8),
            child: Row(
              children: [
                SizedBox(
                  width: 104,
                  child: Text(
                    data[i].label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface.withValues(alpha: 0.8),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: UsageBar(
                    percent: maxValue <= 0 ? 0 : data[i].value / maxValue,
                    color: colorFor(i),
                    height: 9,
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 88,
                  child: Text(
                    data[i].valueFormatted,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        _ChartLegend(data: data, colorFor: colorFor),
      ],
    );
  }
}

/// Donut pie chart + `label · value · %` legend.
class _PieView extends StatelessWidget {
  final List<ChatChartPoint> data;
  final Color Function(int index) colorFor;

  const _PieView({required this.data, required this.colorFor});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total =
        data.fold<double>(0, (sum, point) => sum + point.value) <= 0
            ? 1.0
            : data.fold<double>(0, (sum, point) => sum + point.value);

    final chart = SizedBox(
      width: 176,
      height: 176,
      child: PieChart(
        PieChartData(
          centerSpaceRadius: 38,
          sectionsSpace: 2,
          sections: [
            for (var i = 0; i < data.length; i++)
              PieChartSectionData(
                value: data[i].value,
                color: colorFor(i),
                radius: 70,
                showTitle: false,
              ),
          ],
        ),
      ),
    );

    final legend = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < data.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == data.length - 1 ? 0 : 6),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration:
                      BoxDecoration(color: colorFor(i), shape: BoxShape.circle),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    '${data[i].label} · ${data[i].valueFormatted} · '
                    '%${(data[i].value / total * 100).round()}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // On narrow screens stack the donut above the legend.
        if (constraints.maxWidth < 340) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: chart),
              const SizedBox(height: 12),
              legend,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            chart,
            const SizedBox(width: 18),
            Expanded(child: legend),
          ],
        );
      },
    );
  }
}

/// Grouped vertical bars per month label; one bar per series.
class _MonthlyView extends StatelessWidget {
  final List<ChatChartPoint> data;
  final Color Function(int index) colorFor;

  const _MonthlyView({required this.data, required this.colorFor});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    // Distinct series (null → "Tutar") with totals, positive totals only.
    final seriesNames = <String>[];
    for (final point in data) {
      final name = point.series ?? 'Tutar';
      if (!seriesNames.contains(name)) seriesNames.add(name);
    }
    final seriesTotals = <String, double>{};
    for (final point in data) {
      final name = point.series ?? 'Tutar';
      seriesTotals[name] = (seriesTotals[name] ?? 0) + point.value;
    }
    final series = seriesNames
        .where((name) => (seriesTotals[name] ?? 0) > 0)
        .toList(growable: false);

    // Distinct month labels in order.
    final labels = <String>[];
    for (final point in data) {
      if (!labels.contains(point.label)) labels.add(point.label);
    }

    double totalFor(String label, String seriesName) {
      var sum = 0.0;
      for (final point in data) {
        if (point.label == label && (point.series ?? 'Tutar') == seriesName) {
          sum += point.value;
        }
      }
      return sum;
    }

    final maxY = labels.fold<double>(0, (max, label) {
          var groupMax = 0.0;
          for (final name in series) {
            groupMax = math.max(groupMax, totalFor(label, name));
          }
          return math.max(max, groupMax);
        }) *
        1.15;

    final rodWidth = series.length >= 3 ? 8.0 : 12.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 210,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              maxY: maxY <= 0 ? 1 : maxY,
              gridData: const FlGridData(
                show: true,
                drawVerticalLine: false,
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                leftTitles:
                    const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles:
                    const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles:
                    const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 26,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();
                      if (index < 0 || index >= labels.length) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          labels[index],
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              barGroups: [
                for (var m = 0; m < labels.length; m++)
                  BarChartGroupData(
                    x: m,
                    barsSpace: 3,
                    barRods: [
                      for (var s = 0; s < series.length; s++)
                        BarChartRodData(
                          toY: totalFor(labels[m], series[s]),
                          color: colorFor(s),
                          width: rodWidth,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(6),
                            topRight: const Radius.circular(6),
                          ),
                        ),
                    ],
                  ),
              ],
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                      BarTooltipItem(
                    ChatChartCard._formatTry(rod.toY),
                    const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var s = 0; s < series.length; s++)
              Padding(
                padding: EdgeInsets.only(bottom: s == series.length - 1 ? 0 : 6),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                          color: colorFor(s), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        series[s],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface.withValues(alpha: 0.85),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      ChatChartCard._formatTry(seriesTotals[series[s]] ?? 0),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Shared value legend for the plain bar view.
class _ChartLegend extends StatelessWidget {
  final List<ChatChartPoint> data;
  final Color Function(int index) colorFor;

  const _ChartLegend({required this.data, required this.colorFor});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < data.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == data.length - 1 ? 0 : 6),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration:
                      BoxDecoration(color: colorFor(i), shape: BoxShape.circle),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    data[i].label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface.withValues(alpha: 0.85),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  data[i].valueFormatted,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Dashed rounded box for the "no data" placeholder (keeps the receipt-tape
/// dashed-border look without ShapeBorder subclass churn).
class _DashedBox extends StatelessWidget {
  final Color color;
  final double radius;
  final Widget child;

  const _DashedBox({
    required this.color,
    required this.radius,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _DashedRRectPainter(color: color, radius: radius),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  final Color color;
  final double radius;

  const _DashedRRectPainter({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset(0.6, 0.6) & Size(size.width - 1.2, size.height - 1.2);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    for (final metric in path.computeMetrics()) {
      for (double start = 0; start < metric.length; start += 8) {
        canvas.drawPath(metric.extractPath(start, start + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
