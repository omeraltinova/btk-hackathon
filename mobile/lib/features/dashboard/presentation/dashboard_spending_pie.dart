import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/money_text.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/features/dashboard/application/dashboard_calculations.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_common.dart';

/// This month's expense categories as a pie (web: SpendingChart). Tap a slice or a
/// legend row to see its details; nothing depends on hover.
class DashboardSpendingPie extends StatefulWidget {
  const DashboardSpendingPie({super.key, required this.summary});

  final TransactionSummary summary;

  @override
  State<DashboardSpendingPie> createState() => _DashboardSpendingPieState();
}

class _DashboardSpendingPieState extends State<DashboardSpendingPie> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final slices = _slicesFor(widget.summary.categoryTotals, palette);
    final total = slices.fold<int>(0, (sum, slice) => sum + slice.kurus);
    final selectedValue = _selected;
    final selected = selectedValue != null && selectedValue < slices.length
        ? selectedValue
        : null;

    return ReceiptTape(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const DashboardEyebrow('Kategori dağılımı'),
                    const SizedBox(height: 6),
                    Text('Bu ayki gider pastası', style: textTheme.headlineSmall),
                  ],
                ),
              ),
              Icon(Icons.pie_chart_outline, color: palette.primary),
            ],
          ),
          const SizedBox(height: 18),
          if (total == 0)
            const _EmptyPie()
          else ...<Widget>[
            Center(child: _PieChart(slices: slices, total: total, selected: selected, onTouch: _handleTouch)),
            const SizedBox(height: 16),
            for (var index = 0; index < slices.length; index++) ...<Widget>[
              _LegendRow(
                slice: slices[index],
                selected: index == selected,
                onTap: () => _select(index),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ],
      ),
    );
  }

  void _select(int index) {
    setState(() => _selected = _selected == index ? null : index);
  }

  void _handleTouch(FlTouchEvent event, PieTouchResponse? response) {
    if (event is! FlTapUpEvent) return;
    final index = response?.touchedSection?.touchedSectionIndex ?? -1;
    if (index < 0) return;
    _select(index);
  }
}

class _Slice {
  const _Slice({
    required this.name,
    required this.kurus,
    required this.percentage,
    required this.color,
    required this.amount,
  });

  final String name;
  final int kurus;
  final String percentage;
  final Color color;
  final String amount;
}

List<_Slice> _slicesFor(List<TransactionCategoryTotal> totals, AppPalette palette) {
  return <_Slice>[
    for (var index = 0; index < totals.length; index++)
      _Slice(
        name: totals[index].categoryName,
        kurus: Money.fromApi(totals[index].amount),
        percentage: dashboardPlainPercent(totals[index].percentage),
        color: dashboardPieColor(index, palette),
        amount: totals[index].amount,
      ),
  ];
}

class _EmptyPie extends StatelessWidget {
  const _EmptyPie();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(palette.radiusLarge),
        border: Border.all(color: palette.primary.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Pasta için gider bekleniyor', style: textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Kategorili ilk giderini eklediğinde dağılım burada gerçek veriden çizilecek.',
              style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
            ),
          ],
        ),
      ),
    );
  }
}

class _PieChart extends StatelessWidget {
  const _PieChart({
    required this.slices,
    required this.total,
    required this.selected,
    required this.onTouch,
  });

  final List<_Slice> slices;
  final int total;
  final int? selected;
  final void Function(FlTouchEvent event, PieTouchResponse? response) onTouch;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final selectedIndex = selected;
    final selectedSlice = selectedIndex == null ? null : slices[selectedIndex];
    return SizedBox(
      width: 220,
      height: 220,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          PieChart(
            PieChartData(
              startDegreeOffset: -90,
              sectionsSpace: 2,
              centerSpaceRadius: 62,
              pieTouchData: PieTouchData(touchCallback: onTouch),
              sections: <PieChartSectionData>[
                for (var index = 0; index < slices.length; index++)
                  PieChartSectionData(
                    value: slices[index].kurus.toDouble(),
                    color: slices[index].color,
                    radius: index == selected ? 38 : 30,
                    showTitle: false,
                  ),
              ],
            ),
          ),
          SizedBox(
            width: 112,
            child: selectedSlice == null
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text('Toplam', style: textTheme.labelSmall),
                      const SizedBox(height: 4),
                      MoneyText.kurus(total, style: textTheme.titleSmall, maxLines: 1),
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: selectedSlice.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        selectedSlice.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: textTheme.labelMedium?.copyWith(color: palette.foreground),
                      ),
                      Text(
                        '${selectedSlice.percentage} · ${Money.formatKurus(selectedSlice.kurus)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({required this.slice, required this.selected, required this.onTap});

  final _Slice slice;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: selected ? palette.accent.withValues(alpha: 0.2) : palette.background.withValues(alpha: 0.7),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: <Widget>[
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(color: slice.color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      slice.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall,
                    ),
                    Text(
                      slice.percentage,
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              MoneyText.api(slice.amount, style: textTheme.titleSmall, maxLines: 1),
            ],
          ),
        ),
      ),
    );
  }
}
