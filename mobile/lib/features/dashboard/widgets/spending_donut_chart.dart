import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/models/finance_models.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Interactive category spending donut chart matching `SpendingChart.tsx`.
class SpendingDonutChart extends StatefulWidget {
  const SpendingDonutChart({super.key, required this.summary});

  final TransactionSummary? summary;

  @override
  State<SpendingDonutChart> createState() => _SpendingDonutChartState();
}

class _SpendingDonutChartState extends State<SpendingDonutChart> {
  int? _touchedIndex;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final totals =
        widget.summary?.categoryTotals ?? const <TransactionCategoryTotal>[];
    final totalKurus = totals.fold<int>(
      0,
      (sum, item) => sum + amountToKurus(item.amount),
    );

    final activeItem =
        (_touchedIndex != null &&
            _touchedIndex! >= 0 &&
            _touchedIndex! < totals.length)
        ? totals[_touchedIndex!]
        : null;

    return ReceiptTapeCard(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'KATEGORİ DAĞILIMI',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Bu ayki gider pastası',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ],
                ),
              ),
              Icon(LucideIcons.chartPie, size: 22, color: c.primary),
            ],
          ),
          const SizedBox(height: 16),
          if (totalKurus == 0)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: c.background.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: c.primary.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Pasta için gider bekleniyor',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Kategorili ilk giderini eklediğinde dağılım burada gerçek veriden çizilecek.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            )
          else ...<Widget>[
            Center(
              child: SizedBox(
                width: 210,
                height: 210,
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 58,
                        pieTouchData: PieTouchData(
                          touchCallback: (event, response) {
                            if (!event.isInterestedForInteractions ||
                                response == null ||
                                response.touchedSection == null) {
                              return;
                            }
                            final idx =
                                response.touchedSection!.touchedSectionIndex;
                            setState(() {
                              _touchedIndex = idx >= 0 ? idx : null;
                            });
                          },
                        ),
                        sections: List<PieChartSectionData>.generate(
                          totals.length,
                          (index) {
                            final item = totals[index];
                            final isTouched = _touchedIndex == index;
                            return PieChartSectionData(
                              value: amountToKurus(item.amount).toDouble(),
                              color: c.pieColorAt(index),
                              radius: isTouched ? 42 : 34,
                              showTitle: false,
                            );
                          },
                        ),
                      ),
                    ),
                    if (activeItem != null)
                      Container(
                        width: 108,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: c.background.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: c.border),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: c.pieColorAt(_touchedIndex!),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              activeItem.categoryName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(fontSize: 11.5),
                            ),
                            Text(
                              '${formatPlainPercentTR(activeItem.percentage)} · ${formatKurus(amountToKurus(activeItem.amount))}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(fontSize: 10.5),
                            ),
                          ],
                        ),
                      )
                    else
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            'TOPLAM',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(fontSize: 9.5),
                          ),
                          MoneyText(
                            formatKurus(totalKurus),
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < totals.length; i++) ...<Widget>[
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(
                  () => _touchedIndex = _touchedIndex == i ? null : i,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: _touchedIndex == i
                        ? c.primary.withValues(alpha: 0.08)
                        : c.background.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(14),
                    border: _touchedIndex == i
                        ? Border.all(color: c.primary.withValues(alpha: 0.4))
                        : null,
                  ),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          color: c.pieColorAt(i),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              totals[i].categoryName,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            Text(
                              formatPlainPercentTR(totals[i].percentage),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      MoneyText(
                        formatKurus(amountToKurus(totals[i].amount)),
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                ),
              ),
              if (i < totals.length - 1) const SizedBox(height: 8),
            ],
          ],
        ],
      ),
    );
  }
}
