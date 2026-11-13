import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/chat_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';

// Series colors follow the web palette (OKLCH converted to sRGB). The first two
// come from the theme, as on the web (primary, accent).
const List<Color> _extraSeriesColors = <Color>[
  Color(0xFF9B73B8),
  Color(0xFF299F9C),
  Color(0xFFB56124),
  Color(0xFFD87972),
];

const String _insufficientData = 'Grafik için yeterli veri yok.';

/// A chart from a tool result or a stored chart attachment: horizontal bars, a
/// donut for shares, or monthly grouped bars (web `ChatChart`).
class ChatChartView extends StatelessWidget {
  const ChatChartView({super.key, required this.spec});

  final ChatChartSpec spec;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final finite = spec.data.where((point) => point.value.isFinite).toList(growable: false);
    final drawable = spec.type == 'monthly'
        ? finite
        : finite.where((point) => point.value > 0).toList(growable: false);
    if (drawable.isEmpty || !drawable.any((point) => point.value > 0)) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: palette.background,
          borderRadius: BorderRadius.circular(palette.radius),
          border: Border.all(color: palette.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Text(
            _insufficientData,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
          ),
        ),
      );
    }
    final Widget body = switch (spec.type) {
      'pie' => _PieBody(data: drawable),
      'monthly' => _MonthlyBody(data: drawable),
      _ => _BarBody(data: drawable),
    };
    final IconData icon = switch (spec.type) {
      'pie' => Icons.pie_chart_outline,
      'monthly' => Icons.trending_up,
      _ => Icons.bar_chart,
    };
    return _ChartCard(title: spec.title, subtitle: spec.subtitle, icon: icon, child: body);
  }
}

Color _seriesColor(int index, AppPalette palette) {
  final List<Color> colors = <Color>[palette.primary, palette.accent, ..._extraSeriesColors];
  return colors[index % colors.length];
}

/// Tooltip and totals use kuruş so money never goes through floating sums.
int _kurus(double value) => (value * 100).round();

double _barHeight(int count) {
  final height = count * 40.0;
  if (height < 120) return 120;
  return height > 320 ? 320 : height;
}

TextStyle _axisStyle(BuildContext context, AppPalette palette) =>
    (Theme.of(context).textTheme.labelMedium ?? const TextStyle()).copyWith(
      color: palette.mutedForeground,
    );

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.child,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final subtitleText = subtitle;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(palette.radius),
        border: Border.all(color: palette.border.withValues(alpha: 0.7)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(title, style: textTheme.titleMedium),
                      if (subtitleText != null) Text(subtitleText, style: textTheme.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: palette.primary.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 16, color: palette.primary),
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

/// Horizontal bars: the chart is turned a quarter turn, so the category labels sit
/// on the left and each bar grows to the right.
class _BarBody extends StatelessWidget {
  const _BarBody({required this.data});

  final List<ChatChartPoint> data;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final labelStyle = _axisStyle(context, palette);
    var peak = 0.0;
    for (final point in data) {
      if (point.value > peak) peak = point.value;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          height: _barHeight(data.length),
          child: BarChart(
            BarChartData(
              rotationQuarterTurns: 1,
              minY: 0,
              maxY: peak * 1.12,
              alignment: BarChartAlignment.spaceAround,
              groupsSpace: 8,
              barGroups: <BarChartGroupData>[
                for (var index = 0; index < data.length; index++)
                  BarChartGroupData(
                    x: index,
                    barRods: <BarChartRodData>[
                      BarChartRodData(
                        toY: data[index].value,
                        color: _seriesColor(index, palette),
                        width: 16,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ],
                  ),
              ],
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              barTouchData: BarTouchData(enabled: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: const AxisTitles(),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 96,
                    getTitlesWidget: (value, meta) {
                      final index = value.round();
                      if (index < 0 || index >= data.length) return const SizedBox.shrink();
                      return SideTitleWidget(
                        meta: meta,
                        space: 8,
                        child: SizedBox(
                          width: 84,
                          child: Text(
                            data[index].label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: labelStyle,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _ChartLegend(
          entries: <_LegendEntry>[
            for (var index = 0; index < data.length; index++)
              _LegendEntry(
                color: _seriesColor(index, palette),
                label: data[index].label,
                value: data[index].valueFormatted,
              ),
          ],
        ),
      ],
    );
  }
}

class _PieBody extends StatelessWidget {
  const _PieBody({required this.data});

  final List<ChatChartPoint> data;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    var total = 0.0;
    for (final point in data) {
      total += point.value;
    }
    final safeTotal = total > 0 ? total : 1.0;
    return Row(
      children: <Widget>[
        SizedBox(
          width: 152,
          height: 152,
          child: PieChart(
            PieChartData(
              centerSpaceRadius: 36,
              sectionsSpace: 2,
              sections: <PieChartSectionData>[
                for (var index = 0; index < data.length; index++)
                  PieChartSectionData(
                    value: data[index].value,
                    color: _seriesColor(index, palette),
                    radius: 38,
                    showTitle: false,
                    borderSide: BorderSide(color: palette.card, width: 2),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: _ChartLegend(
            entries: <_LegendEntry>[
              for (var index = 0; index < data.length; index++)
                _LegendEntry(
                  color: _seriesColor(index, palette),
                  label: data[index].label,
                  value:
                      '${data[index].valueFormatted} · %${(data[index].value / safeTotal * 100).round()}',
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Monthly bars: one group per period label, one bar per series (web `MonthlyView`).
class _MonthlyBody extends StatelessWidget {
  const _MonthlyBody({required this.data});

  final List<ChatChartPoint> data;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final grid = _buildMonthlyGrid(data);
    var peak = 0.0;
    for (final row in grid.values) {
      for (final value in row) {
        if (value > peak) peak = value;
      }
    }
    final labelStyle = _axisStyle(context, palette);
    final tooltipStyle = TextStyle(color: palette.background, fontSize: 12);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          height: 220,
          child: BarChart(
            BarChartData(
              minY: 0,
              maxY: peak > 0 ? peak * 1.15 : 1,
              alignment: BarChartAlignment.spaceAround,
              groupsSpace: 14,
              barGroups: <BarChartGroupData>[
                for (var row = 0; row < grid.labels.length; row++)
                  BarChartGroupData(
                    x: row,
                    barRods: <BarChartRodData>[
                      for (var series = 0; series < grid.seriesNames.length; series++)
                        BarChartRodData(
                          toY: grid.values[row][series],
                          color: _seriesColor(series, palette),
                          width: 10,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                        ),
                    ],
                  ),
              ],
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (value) =>
                    FlLine(color: palette.border.withValues(alpha: 0.6), strokeWidth: 1),
              ),
              borderData: FlBorderData(show: false),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (group) => palette.foreground,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
                    '${grid.seriesNames[rodIndex]}\n${Money.formatKurus(_kurus(rod.toY))}',
                    tooltipStyle,
                  ),
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: const AxisTitles(),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    getTitlesWidget: (value, meta) {
                      final row = value.round();
                      if (row < 0 || row >= grid.labels.length) return const SizedBox.shrink();
                      return SideTitleWidget(
                        meta: meta,
                        space: 6,
                        child: Text(
                          grid.labels[row],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: labelStyle,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _ChartLegend(
          entries: <_LegendEntry>[
            for (var index = 0; index < grid.seriesNames.length; index++)
              _LegendEntry(
                color: _seriesColor(index, palette),
                label: grid.seriesNames[index],
                value: Money.formatKurus(grid.totalsKurus[index]),
              ),
          ],
        ),
      ],
    );
  }
}

class _MonthlyGrid {
  const _MonthlyGrid({
    required this.seriesNames,
    required this.labels,
    required this.values,
    required this.totalsKurus,
  });

  /// Series with a positive total, in first-seen order.
  final List<String> seriesNames;

  /// Period labels, in first-seen order.
  final List<String> labels;

  /// `values[row][series]`, in TL, aligned with [labels] and [seriesNames].
  final List<List<double>> values;

  /// Per-series totals in kuruş, aligned with [seriesNames].
  final List<int> totalsKurus;
}

_MonthlyGrid _buildMonthlyGrid(List<ChatChartPoint> data) {
  final names = <String>[];
  final labels = <String>[];
  final cells = <String, Map<String, double>>{};
  final kurusByName = <String, int>{};
  for (final point in data) {
    final name = point.series ?? 'Tutar';
    if (!names.contains(name)) names.add(name);
    if (!labels.contains(point.label)) labels.add(point.label);
    final row = cells.putIfAbsent(point.label, () => <String, double>{});
    row[name] = (row[name] ?? 0.0) + point.value;
    kurusByName[name] = (kurusByName[name] ?? 0) + _kurus(point.value);
  }
  final active = names.where((name) => (kurusByName[name] ?? 0) > 0).toList(growable: false);
  return _MonthlyGrid(
    seriesNames: active,
    labels: labels,
    values: <List<double>>[
      for (final label in labels) <double>[for (final name in active) cells[label]?[name] ?? 0.0],
    ],
    totalsKurus: <int>[for (final name in active) kurusByName[name] ?? 0],
  );
}

class _LegendEntry {
  const _LegendEntry({required this.color, required this.label, required this.value});

  final Color color;
  final String label;
  final String value;
}

/// Color dot, label and value per row; two columns when the card is wide enough.
class _ChartLegend extends StatelessWidget {
  const _ChartLegend({required this.entries});

  final List<_LegendEntry> entries;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final labelStyle = (textTheme.bodySmall ?? const TextStyle()).copyWith(
      color: palette.foreground,
    );
    final valueStyle = (textTheme.labelMedium ?? const TextStyle()).copyWith(
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 340 ? 2 : 1;
        final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 8,
          children: <Widget>[
            for (final entry in entries)
              SizedBox(
                width: width,
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: entry.color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        entry.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: labelStyle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(entry.value, style: valueStyle),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
