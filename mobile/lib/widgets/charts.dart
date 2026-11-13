import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/format/tr_format.dart';
import '../../core/theme/app_colors.dart';
import 'common.dart';

/// Chart spec input shared by the chat widgets and dashboard.
class ChartPoint {
  const ChartPoint(this.label, this.valueKurus, {this.seriesKurus});

  final String label;
  final int valueKurus;
  final int? seriesKurus;
}

/// Pie (category share) chart.
class LedgerPieChart extends StatelessWidget {
  const LedgerPieChart({super.key, required this.points, this.maxSlices = 6});

  final List<ChartPoint> points;
  final int maxSlices;

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    if (points.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Text(
          'Bu dönemde veri yok',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: p.mutedForeground),
        ),
      );
    }

    final List<ChartPoint> top = points.take(maxSlices).toList();
    final int rest = points.skip(maxSlices).fold(0, (int sum, ChartPoint e) => sum + e.valueKurus);
    final List<ChartPoint> slices = [
      ...top,
      if (rest > 0) ChartPoint('Diğer', rest),
    ];
    final int total = slices.fold(0, (int sum, ChartPoint e) => sum + e.valueKurus);

    return Column(
      children: [
        SizedBox(
          height: 190,
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 44,
              sections: [
                for (int i = 0; i < slices.length; i++)
                  PieChartSectionData(
                    value: slices[i].valueKurus.toDouble(),
                    color: p.chartSeries[i % p.chartSeries.length],
                    radius: 42,
                    showTitle: false,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Column(
          children: [
            for (int i = 0; i < slices.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: p.chartSeries[i % p.chartSeries.length],
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        slices[i].label,
                        style: TextStyle(fontSize: 12.5, color: p.foreground),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      total > 0
                          ? '%${(slices[i].valueKurus * 100 / total).toStringAsFixed(0)}'
                          : '',
                      style: TextStyle(fontSize: 11.5, color: p.mutedForeground),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      TrFormat.formatKurus(slices[i].valueKurus),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: p.foreground,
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

/// Vertical bar chart (monthly trend / category comparison).
class LedgerBarChart extends StatelessWidget {
  const LedgerBarChart({
    super.key,
    required this.points,
    this.incomePoints,
    this.showIncome = false,
  });

  final List<ChartPoint> points;
  final List<ChartPoint>? incomePoints;

  /// When true, [incomePoints] are drawn as a second (income) series.
  final bool showIncome;

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    if (points.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Text(
          'Bu dönemde veri yok',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: p.mutedForeground),
        ),
      );
    }

    final int maxKurus = [
      ...points.map((ChartPoint e) => e.valueKurus),
      if (showIncome && incomePoints != null)
        ...incomePoints!.map((ChartPoint e) => e.valueKurus),
    ].fold(1, (int a, int b) => a > b ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 190,
          child: BarChart(
            BarChartData(
              maxY: maxKurus * 1.15,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: maxKurus / 3,
                getDrawingHorizontalLine: (double v) => FlLine(
                  color: p.border.withValues(alpha: 0.5),
                  strokeWidth: 1,
                ),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 26,
                    getTitlesWidget: (double value, TitleMeta meta) {
                      final int idx = value.toInt();
                      if (idx < 0 || idx >= points.length) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          points[idx].label,
                          style: TextStyle(fontSize: 10, color: p.mutedForeground),
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    },
                  ),
                ),
              ),
              barGroups: [
                for (int i = 0; i < points.length; i++) ...[
                  if (showIncome && incomePoints != null && i < incomePoints!.length)
                    BarChartGroupData(
                      x: i,
                      barsSpace: 3,
                      barRods: [
                        BarChartRodData(
                          toY: incomePoints![i].valueKurus.toDouble(),
                          color: p.income,
                          width: 11,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                        ),
                        BarChartRodData(
                          toY: points[i].valueKurus.toDouble(),
                          color: p.expense,
                          width: 11,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                        ),
                      ],
                    )
                  else
                    BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: points[i].valueKurus.toDouble(),
                          color: p.primary,
                          width: 18,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                        ),
                      ],
                    ),
                ],
              ],
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipItem: (BarChartGroupData group, int groupIndex,
                      BarChartRodData rod, int rodIndex) {
                    final String label = points[group.x].label;
                    return BarTooltipItem(
                      TrFormat.formatKurus(rod.toY.toInt()),
                      TextStyle(
                        color: p.onPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5,
                      ),
                      children: [
                        TextSpan(
                          text: '\n$label',
                          style: TextStyle(color: p.onPrimary.withValues(alpha: 0.8), fontSize: 10),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        if (showIncome && incomePoints != null) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _LegendDot(color: p.income, label: 'Gelir'),
              const SizedBox(width: 14),
              _LegendDot(color: p.expense, label: 'Gider'),
            ],
          ),
        ],
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(fontSize: 11.5, color: p.mutedForeground)),
      ],
    );
  }
}
