import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/features/dashboard/application/dashboard_calculations.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_common.dart';

/// Approximate category comparison with similar households (web: BenchmarksCard).
/// The numbers are illustrative reference ranges, labelled as such.
class DashboardBenchmarks extends StatelessWidget {
  const DashboardBenchmarks({super.key, required this.categoryTotals});

  final List<TransactionCategoryTotal> categoryTotals;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final rows = dashboardBenchmarkRows(categoryTotals);
    if (rows.isEmpty) return const SizedBox.shrink();

    return LedgerSheet(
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
                    const DashboardEyebrow('Benzer ailelere göre'),
                    const SizedBox(height: 6),
                    Text('Karşılaştırmalı kategori bandı', style: textTheme.titleLarge),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              DashboardPill(
                label: 'Yaklaşık değer',
                icon: Icons.info_outline,
                background: palette.muted.withValues(alpha: 0.55),
                foreground: palette.mutedForeground,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Aşağıdaki rakamlar gerçek tüketici paneli verisi değildir; benzer büyüklükteki Türk aileleri için yaklaşık referans aralıklarıdır.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          for (final row in rows) ...<Widget>[
            _BenchmarkRow(row: row),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _BenchmarkRow extends StatelessWidget {
  const _BenchmarkRow({required this.row});

  final DashboardBenchmarkRow row;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final above = row.deltaKurus > 0;
    final exact = row.deltaKurus == 0;
    final icon = exact ? null : (above ? Icons.trending_up : Icons.trending_down);
    final highest = math.max(math.max(row.actualKurus, row.benchmarkKurus), 1);
    final actualFraction = math.max(0.02, math.min(1.0, row.actualKurus / highest));
    final benchmarkFraction = math.max(0.02, math.min(1.0, row.benchmarkKurus / highest));
    final deltaLabel = exact
        ? 'Eşit'
        : '${above ? '+' : '-'}${(row.deltaPercent.abs() + 0.5).floor()}% (${Money.formatKurus(row.deltaKurus.abs())})';
    final deltaColor = exact
        ? palette.mutedForeground
        : (above ? palette.destructive : palette.primary);
    final iconData = icon;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.muted.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(palette.radius),
        border: Border.all(color: palette.border.withValues(alpha: 0.7)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    row.categoryName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: 8),
                if (iconData != null) ...<Widget>[
                  Icon(iconData, size: 14, color: deltaColor),
                  const SizedBox(width: 4),
                ],
                Text(
                  deltaLabel,
                  style: textTheme.labelMedium?.copyWith(color: deltaColor),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _BarLine(
              label: 'Sen',
              value: Money.formatKurus(row.actualKurus),
              fraction: actualFraction,
              color: palette.primary,
            ),
            const SizedBox(height: 8),
            _BarLine(
              label: 'Benzer aile ortalaması',
              value: Money.formatKurus(row.benchmarkKurus),
              fraction: benchmarkFraction,
              color: palette.accent,
            ),
          ],
        ),
      ),
    );
  }
}

class _BarLine extends StatelessWidget {
  const _BarLine({
    required this.label,
    required this.value,
    required this.fraction,
    required this.color,
  });

  final String label;
  final String value;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                upperTr(label),
                style: textTheme.labelSmall?.copyWith(color: context.palette.mutedForeground),
              ),
            ),
            Text(value, style: textTheme.labelSmall),
          ],
        ),
        const SizedBox(height: 4),
        DashboardTrack(fraction: fraction, color: color),
      ],
    );
  }
}
