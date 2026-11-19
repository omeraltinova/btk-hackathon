import 'dart:math' as math;

import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/models/finance_models.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

const Map<String, int> _householdBenchmarksTl = <String, int>{
  'market': 4500,
  'fatura': 2200,
  'ulasim': 1800,
  'ulaşım': 1800,
  'okul': 1500,
  'egitim': 1500,
  'eğitim': 1500,
  'harclik': 900,
  'harçlık': 900,
  'yemek': 1600,
  'akaryakit': 1700,
  'akaryakıt': 1700,
  'telekom': 600,
  'ev': 3000,
  'eğlence': 700,
  'eglence': 700,
};

int? _matchBenchmarkTl(String categoryName) {
  final key = turkishLower(categoryName.trim());
  if (_householdBenchmarksTl.containsKey(key)) {
    return _householdBenchmarksTl[key];
  }
  for (final entry in _householdBenchmarksTl.entries) {
    if (key.contains(entry.key)) return entry.value;
  }
  return null;
}

class _BenchmarkRow {
  const _BenchmarkRow({
    required this.categoryName,
    required this.actualKurus,
    required this.benchmarkKurus,
    required this.deltaKurus,
    required this.deltaPercent,
  });

  final String categoryName;
  final int actualKurus;
  final int benchmarkKurus;
  final int deltaKurus;
  final double deltaPercent;
}

/// Illustrative Turkish household category benchmark card matching `BenchmarksCard.tsx`.
class BenchmarksCard extends StatelessWidget {
  const BenchmarksCard({super.key, required this.categoryTotals});

  final List<TransactionCategoryTotal> categoryTotals;

  @override
  Widget build(BuildContext context) {
    final rows = <_BenchmarkRow>[];
    for (final entry in categoryTotals) {
      final benchTl = _matchBenchmarkTl(entry.categoryName);
      if (benchTl == null) continue;
      final actualKurus = amountToKurus(entry.amount);
      if (actualKurus <= 0) continue;
      final benchKurus = benchTl * 100;
      final deltaKurus = actualKurus - benchKurus;
      final deltaPercent = benchKurus > 0
          ? (deltaKurus / benchKurus) * 100
          : 0.0;
      rows.add(
        _BenchmarkRow(
          categoryName: entry.categoryName,
          actualKurus: actualKurus,
          benchmarkKurus: benchKurus,
          deltaKurus: deltaKurus,
          deltaPercent: deltaPercent,
        ),
      );
    }

    rows.sort((a, b) => b.deltaKurus.abs().compareTo(a.deltaKurus.abs()));
    final top = rows.take(4).toList();
    if (top.isEmpty) return const SizedBox.shrink();

    final c = context.colors;

    return LedgerCard(
      padding: const EdgeInsets.all(18),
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
                      'BENZER AİLELERE GÖRE',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Karşılaştırmalı kategori bandı',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: c.muted.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(LucideIcons.info, size: 12, color: c.mutedForeground),
                    const SizedBox(width: 4),
                    Text(
                      'YAKLAŞIK DEĞER',
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(fontSize: 9.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Aşağıdaki rakamlar gerçek tüketici paneli verisi değildir; benzer büyüklükteki Türk aileleri için yaklaşık referans aralıklarıdır.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < top.length; i++) ...<Widget>[
            _BenchmarkTile(row: top[i]),
            if (i < top.length - 1) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _BenchmarkTile extends StatelessWidget {
  const _BenchmarkTile({required this.row});
  final _BenchmarkRow row;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final above = row.deltaKurus > 0;
    final exact = row.deltaKurus == 0;
    final maxVal = math.max(math.max(row.actualKurus, row.benchmarkKurus), 1);
    final actualFrac = (row.actualKurus / maxVal).clamp(0.02, 1.0);
    final benchFrac = (row.benchmarkKurus / maxVal).clamp(0.02, 1.0);

    final deltaColor = exact
        ? c.mutedForeground
        : (above ? c.destructive : c.primary);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.muted.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  row.categoryName,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (!exact) ...<Widget>[
                    Icon(
                      above ? LucideIcons.trendingUp : LucideIcons.trendingDown,
                      size: 13,
                      color: deltaColor,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    exact
                        ? 'Eşit'
                        : '${above ? '+' : '-'}${row.deltaPercent.abs().round()}% (${formatKurus(row.deltaKurus.abs())})',
                    style: Theme.of(context).textTheme.labelMedium
                        ?.copyWith(color: deltaColor, fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          _ComparisonBar(
            label: 'Sen',
            amountText: formatKurus(row.actualKurus),
            fraction: actualFrac,
            color: c.primary,
          ),
          const SizedBox(height: 6),
          _ComparisonBar(
            label: 'Benzer aile ortalaması',
            amountText: formatKurus(row.benchmarkKurus),
            fraction: benchFrac,
            color: c.accent,
          ),
        ],
      ),
    );
  }
}

class _ComparisonBar extends StatelessWidget {
  const _ComparisonBar({
    required this.label,
    required this.amountText,
    required this.fraction,
    required this.color,
  });

  final String label;
  final String amountText;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              label.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(fontSize: 10),
            ),
            MoneyText(
              amountText,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 7,
            backgroundColor: c.background,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
