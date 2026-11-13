import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/features/income_expense/application/income_expense_view.dart';

const List<String> _shortMonthNames = <String>[
  'Oca',
  'Şub',
  'Mar',
  'Nis',
  'May',
  'Haz',
  'Tem',
  'Ağu',
  'Eyl',
  'Eki',
  'Kas',
  'Ara',
];

const BorderRadius _topRadius = BorderRadius.vertical(top: Radius.circular(6));

/// Slice and legend colors in web order: primary, accent, then four fixed hues
/// (the web's OKLCH values converted to sRGB).
Color chartColorFor(AppPalette palette, int index) {
  final colors = <Color>[
    palette.primary,
    palette.accent,
    const Color(0xFF299F9C),
    const Color(0xFFD87972),
    const Color(0xFF9A73B8),
    const Color(0xFFB56124),
  ];
  return colors[index % colors.length];
}

/// Monthly income against expense, oldest month on the left.
class MonthlyBarChart extends StatelessWidget {
  const MonthlyBarChart({super.key, required this.months});

  /// Newest first, as the section lists them.
  final List<MonthlyTotals> months;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final ordered = months.reversed.toList(growable: false);
    final tooltipStyle = textTheme.labelMedium?.copyWith(color: palette.foreground);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          height: 180,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              barGroups: <BarChartGroupData>[
                for (var index = 0; index < ordered.length; index++)
                  BarChartGroupData(
                    x: index,
                    barsSpace: 4,
                    barRods: <BarChartRodData>[
                      BarChartRodData(
                        toY: ordered[index].income.toDouble(),
                        color: palette.income,
                        width: 10,
                        borderRadius: _topRadius,
                      ),
                      BarChartRodData(
                        toY: ordered[index].expense.toDouble(),
                        color: palette.expense,
                        width: 10,
                        borderRadius: _topRadius,
                      ),
                    ],
                  ),
              ],
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (value) =>
                    FlLine(color: palette.border.withValues(alpha: 0.55), strokeWidth: 1),
              ),
              borderData: FlBorderData(show: false),
              titlesData: _bottomTitles(<String>[
                for (final month in ordered) _shortMonthNames[month.month - 1],
              ], textTheme.labelSmall?.copyWith(color: palette.mutedForeground)),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => palette.card,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    final month = ordered[groupIndex];
                    final isIncome = rodIndex == 0;
                    final kurus = isIncome ? month.income : month.expense;
                    return BarTooltipItem(
                      '${isIncome ? 'Gelir' : 'Gider'}\n${Money.formatKurus(kurus)}',
                      tooltipStyle ?? const TextStyle(),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            _LegendDot(color: palette.income, label: 'Gelir'),
            const SizedBox(width: 16),
            _LegendDot(color: palette.expense, label: 'Gider'),
          ],
        ),
      ],
    );
  }
}

/// Donut of category shares. Taps report the slice index, or -1 for empty space.
class CategoryPieChart extends StatelessWidget {
  const CategoryPieChart({
    super.key,
    required this.shares,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<CategoryShare> shares;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return PieChart(
      PieChartData(
        centerSpaceRadius: 58,
        sectionsSpace: 2,
        sections: <PieChartSectionData>[
          for (var index = 0; index < shares.length; index++)
            PieChartSectionData(
              value: shares[index].kurus.toDouble(),
              color: chartColorFor(palette, index),
              radius: index == selectedIndex ? 46 : 40,
              showTitle: false,
              borderSide: BorderSide(color: palette.card, width: 2),
            ),
        ],
        pieTouchData: PieTouchData(
          touchCallback: (event, response) {
            if (!event.isInterestedForInteractions) return;
            onSelected(response?.touchedSection?.touchedSectionIndex ?? -1);
          },
        ),
      ),
    );
  }
}

/// Past matched payments of one subscription, oldest on the left.
class RecurringHistoryChart extends StatelessWidget {
  const RecurringHistoryChart({super.key, required this.history});

  /// Newest first, as the matcher returns them.
  final List<Transaction> history;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final ordered = history.reversed.toList(growable: false);
    final tooltipStyle = textTheme.labelMedium?.copyWith(color: palette.foreground);
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        barGroups: <BarChartGroupData>[
          for (var index = 0; index < ordered.length; index++)
            BarChartGroupData(
              x: index,
              barRods: <BarChartRodData>[
                BarChartRodData(
                  toY: Money.fromApi(ordered[index].amount).toDouble(),
                  color: palette.primary,
                  width: 14,
                  borderRadius: _topRadius,
                ),
              ],
            ),
        ],
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (value) =>
              FlLine(color: palette.border.withValues(alpha: 0.55), strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: _bottomTitles(<String>[
          for (final transaction in ordered) _shortDay(istanbulDayKey(transaction.occurredAt)),
        ], textTheme.labelSmall?.copyWith(color: palette.mutedForeground)),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => palette.card,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final transaction = ordered[groupIndex];
              final amount = Money.formatKurus(Money.fromApi(transaction.amount));
              return BarTooltipItem(
                '${formatDate(transaction.occurredAt)}\n$amount\nGeçmiş kayıt tutarı',
                tooltipStyle ?? const TextStyle(),
              );
            },
          ),
        ),
      ),
    );
  }
}

FlTitlesData _bottomTitles(List<String> labels, TextStyle? style) {
  final step = labels.length <= 6 ? 1 : (labels.length / 6).ceil();
  return FlTitlesData(
    leftTitles: const AxisTitles(),
    topTitles: const AxisTitles(),
    rightTitles: const AxisTitles(),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 28,
        getTitlesWidget: (value, meta) {
          final index = value.round();
          final shown = index >= 0 && index < labels.length && index % step == 0;
          return SideTitleWidget(
            meta: meta,
            child: Text(shown ? labels[index] : '', style: style),
          );
        },
      ),
    ),
  );
}

/// `yyyy-MM-dd` to `dd.MM`, short enough for a bar axis on a phone.
String _shortDay(String dayKey) => '${dayKey.substring(8, 10)}.${dayKey.substring(5, 7)}';

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: textTheme.labelMedium),
      ],
    );
  }
}
