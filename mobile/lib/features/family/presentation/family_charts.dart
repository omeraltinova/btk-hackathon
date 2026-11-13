import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/models/family_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/core/widgets/money_text.dart';
import 'package:cuzdan_kocu/features/family/application/family_calculations.dart';
import 'package:cuzdan_kocu/features/family/presentation/family_format.dart';

/// Income and expense per member for this month. Bars are vertical because fl_chart has
/// no horizontal bar chart; member names sit under each group.
class FamilyBarComparisonCard extends StatelessWidget {
  const FamilyBarComparisonCard({super.key, required this.points});

  final List<FamilyBarPoint> points;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return const _ChartEmpty(
        title: 'Gelir/gider grafiği',
        detail: 'Bu ay grafik için kayıt yok.',
      );
    }
    final palette = context.palette;
    return _ChartCard(
      title: 'Gelir/gider karşılaştırması',
      subtitle: 'Her profil için bu ayın hareketi.',
      icon: Icons.bar_chart,
      footer: Row(
        children: <Widget>[
          _LegendDot(color: palette.primary, label: 'Gelir'),
          const SizedBox(width: 16),
          _LegendDot(color: palette.accent, label: 'Gider'),
        ],
      ),
      child: SizedBox(
        height: 240,
        width: double.infinity,
        child: _BarComparisonChart(points: points),
      ),
    );
  }
}

/// Share of the family expense per member. Centre hole and ring width match the web (42/82).
class FamilyExpensePieCard extends StatelessWidget {
  const FamilyExpensePieCard({super.key, required this.slices});

  final List<FamilyExpenseSlice> slices;

  @override
  Widget build(BuildContext context) {
    final total = slices.fold<int>(0, (sum, slice) => sum + slice.amount);
    if (total <= 0) {
      return const _ChartEmpty(
        title: 'Gider dağılımı',
        detail: 'Bu ay dağılım çıkaracak gider yok.',
      );
    }
    final palette = context.palette;
    return _ChartCard(
      title: 'Gider dağılımı',
      subtitle: 'Aile giderinin kişi bazlı payı.',
      icon: Icons.pie_chart_outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: SizedBox(
              width: 168,
              height: 168,
              child: PieChart(
                PieChartData(
                  centerSpaceRadius: 42,
                  sectionsSpace: 2,
                  pieTouchData: PieTouchData(enabled: false),
                  sections: <PieChartSectionData>[
                    for (var index = 0; index < slices.length; index++)
                      PieChartSectionData(
                        value: slices[index].amount / 100,
                        color: familyChartColor(palette, index),
                        radius: 40,
                        showTitle: false,
                        borderSide: BorderSide(color: palette.card, width: 2),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          for (var index = 0; index < slices.length; index++)
            Padding(
              padding: EdgeInsets.only(bottom: index == slices.length - 1 ? 0 : 10),
              child: _PieLegendRow(
                label: slices[index].name,
                value:
                    '${Money.formatKurus(slices[index].amount)} · %${_percent(slices[index].amount, total)}',
                color: familyChartColor(palette, index),
              ),
            ),
        ],
      ),
    );
  }
}

/// Top spending categories per member, each with its share as a bar.
class FamilyCategoryBreakdownCard extends StatelessWidget {
  const FamilyCategoryBreakdownCard({super.key, required this.members});

  final List<FamilyMemberFinance> members;

  @override
  Widget build(BuildContext context) {
    final withSpending = members
        .where((member) => member.categoryBreakdown.isNotEmpty)
        .toList(growable: false);
    if (withSpending.isEmpty) {
      return const _ChartEmpty(
        title: 'Aile kategori dağılımı',
        detail: 'Bu ay aileye ait gider olmadığı için kategori dağılımı henüz oluşmadı.',
      );
    }
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return LedgerSheet(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.bar_chart, color: palette.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  upperTr('Üye bazında en yüksek kategoriler'),
                  style: textTheme.labelSmall?.copyWith(
                    color: palette.mutedForeground,
                    letterSpacing: 1.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Bu ay her üye için en yüksek dört gider kategorisi ve diğerleri.',
            style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
          ),
          const SizedBox(height: 16),
          for (final member in withSpending) ...<Widget>[
            _MemberCategoryTile(member: member),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.child,
    this.footer,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final footerWidget = footer;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(palette.radiusLarge),
        border: Border.all(color: palette.border.withValues(alpha: 0.7)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(title, style: textTheme.titleLarge),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
                      ),
                    ],
                  ),
                ),
                Icon(icon, color: palette.primary),
              ],
            ),
            const SizedBox(height: 16),
            child,
            if (footerWidget != null) ...<Widget>[const SizedBox(height: 12), footerWidget],
          ],
        ),
      ),
    );
  }
}

class _BarComparisonChart extends StatelessWidget {
  const _BarComparisonChart({required this.points});

  final List<FamilyBarPoint> points;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final labelStyle = textTheme.labelSmall?.copyWith(color: palette.mutedForeground);
    final tooltipStyle = (textTheme.labelMedium ?? const TextStyle()).copyWith(
      color: palette.foreground,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final slotWidth = constraints.maxWidth / points.length;
        return BarChart(
          BarChartData(
            minY: 0,
            maxY: _axisTop(points),
            gridData: FlGridData(
              drawVerticalLine: false,
              getDrawingHorizontalLine: (value) =>
                  FlLine(color: palette.border.withValues(alpha: 0.55), strokeWidth: 1),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              leftTitles: const AxisTitles(),
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 30,
                  interval: 1,
                  getTitlesWidget: (value, meta) {
                    final index = value.round();
                    if (index < 0 || index >= points.length) return const SizedBox.shrink();
                    return SideTitleWidget(
                      meta: meta,
                      space: 8,
                      child: SizedBox(
                        width: slotWidth - 4,
                        child: Text(
                          points[index].name,
                          style: labelStyle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (group) => palette.card,
                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                  final point = points[groupIndex];
                  final isIncome = rodIndex == 0;
                  final label = isIncome ? 'Gelir' : 'Gider';
                  final amount = isIncome ? point.income : point.expense;
                  return BarTooltipItem('$label\n${Money.formatKurus(amount)}', tooltipStyle);
                },
              ),
            ),
            barGroups: <BarChartGroupData>[
              for (var index = 0; index < points.length; index++)
                BarChartGroupData(
                  x: index,
                  barsSpace: 4,
                  barRods: <BarChartRodData>[
                    _bar(points[index].income, palette.primary),
                    _bar(points[index].expense, palette.accent),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Top of the value axis, the largest bar in TL. An empty month uses 1 so the axis never
/// collapses (fl_chart would divide by zero).
double _axisTop(List<FamilyBarPoint> points) {
  var top = 0;
  for (final point in points) {
    if (point.income > top) top = point.income;
    if (point.expense > top) top = point.expense;
  }
  return top == 0 ? 1 : top / 100;
}

/// Chart geometry only: fl_chart takes a double height. Every label is formatted from kuruş.
BarChartRodData _bar(int kurus, Color color) => BarChartRodData(
  toY: kurus / 100,
  color: color,
  width: 12,
  borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
);

class _MemberCategoryTile extends StatelessWidget {
  const _MemberCategoryTile({required this.member});

  final FamilyMemberFinance member;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.muted.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(palette.radius),
        border: Border.all(color: palette.border.withValues(alpha: 0.7)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Expanded(
                  child: Text(
                    member.name,
                    style: textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text('${Money.formatApi(member.expense)} bu ay', style: textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: 12),
            for (var index = 0; index < member.categoryBreakdown.length; index++)
              _CategorySliceRow(
                slice: member.categoryBreakdown[index],
                color: familyChartColor(palette, index),
              ),
          ],
        ),
      ),
    );
  }
}

class _CategorySliceRow extends StatelessWidget {
  const _CategorySliceRow({required this.slice, required this.color});

  final FamilyMemberCategoryBreakdown slice;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  slice.categoryName,
                  style: textTheme.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              MoneyText.api(slice.amount, style: textTheme.labelLarge),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: _shareFraction(slice.sharePercent),
            minHeight: 6,
            borderRadius: BorderRadius.circular(999),
            color: color,
            backgroundColor: palette.background,
          ),
        ],
      ),
    );
  }
}

class _PieLegendRow extends StatelessWidget {
  const _PieLegendRow({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: const SizedBox(width: 12, height: 12),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: textTheme.bodyMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: textTheme.labelLarge?.copyWith(
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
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
    final palette = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: const SizedBox(width: 10, height: 10),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(color: palette.mutedForeground),
        ),
      ],
    );
  }
}

class _ChartEmpty extends StatelessWidget {
  const _ChartEmpty({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.card.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(palette.radiusLarge),
        border: Border.all(color: palette.border.withValues(alpha: 0.75)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(detail, style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground)),
          ],
        ),
      ),
    );
  }
}

double _shareFraction(String raw) {
  final share = double.tryParse(raw.trim()) ?? 0;
  if (share <= 0) return 0;
  if (share >= 100) return 1;
  return share / 100;
}

int _percent(int part, int total) => ((part / total) * 100).round();
