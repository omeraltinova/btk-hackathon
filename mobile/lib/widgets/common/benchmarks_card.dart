import 'package:flutter/material.dart';

import '../../core/format/money.dart';
import '../../core/models/models.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';

// Illustrative reference averages for a hypothetical Turkish household (TL).
// Mirrors `HOUSEHOLD_BENCHMARKS` in `frontend/components/BenchmarksCard.tsx`.
const Map<String, int> _householdBenchmarksTL = <String, int>{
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

int? _matchBenchmark(String categoryName) {
  final key = categoryName.toLowerCase().trim();
  if (_householdBenchmarksTL.containsKey(key)) {
    return _householdBenchmarksTL[key];
  }
  for (final entry in _householdBenchmarksTL.entries) {
    if (key.contains(entry.key)) return entry.value;
  }
  return null;
}

class BenchmarksCard extends StatelessWidget {
  const BenchmarksCard({
    super.key,
    required this.categoryTotals,
  });

  final List<TransactionCategoryTotal> categoryTotals;

  @override
  Widget build(BuildContext context) {
    final rows = <({
      String categoryName,
      int actualKurus,
      int benchmarkKurus,
      int deltaKurus,
      double deltaPercent,
    })>[];

    for (final entry in categoryTotals) {
      final benchmark = _matchBenchmark(entry.categoryName);
      if (benchmark == null) continue;
      final benchmarkKurus = benchmark * 100;
      final actualKurus = amountToKurus(entry.amount);
      if (actualKurus <= 0) continue;
      final deltaKurus = actualKurus - benchmarkKurus;
      final deltaPercent = benchmarkKurus > 0 ? (deltaKurus / benchmarkKurus) * 100 : 0.0;
      rows.add((
        categoryName: entry.categoryName,
        actualKurus: actualKurus,
        benchmarkKurus: benchmarkKurus,
        deltaKurus: deltaKurus,
        deltaPercent: deltaPercent,
      ));
    }

    rows.sort((a, b) => b.deltaKurus.abs().compareTo(a.deltaKurus.abs()));
    final visible = rows.take(4).toList();
    if (visible.isEmpty) return const SizedBox.shrink();

    final palette = context.ledger;

    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Eyebrow('Benzer ailelere göre'),
                    const SizedBox(height: 4),
                    Text('Karşılaştırmalı kategori bandı', style: context.displayStyle(size: 20)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: palette.muted.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.info_outline_rounded, size: 13, color: palette.mutedForeground),
                    const SizedBox(width: 4),
                    Text(
                      'Yaklaşık değer',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: palette.mutedForeground,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Aşağıdaki rakamlar gerçek tüketici paneli verisi değildir; benzer büyüklükteki Türk aileleri için örnek referans bandıdır.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
          ),
          const SizedBox(height: 12),
          for (final row in visible) ...[
            Builder(
              builder: (context) {
                final above = row.deltaKurus > 0;
                final maxScale = (row.actualKurus > row.benchmarkKurus ? row.actualKurus : row.benchmarkKurus)
                    .clamp(1, 1 << 50);
                final actualFraction = (row.actualKurus / maxScale).clamp(0.0, 1.0);
                final benchFraction = (row.benchmarkKurus / maxScale).clamp(0.0, 1.0);
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.background.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: palette.border.withValues(alpha: 0.6)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              row.categoryName,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          Icon(
                            above ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                            size: 16,
                            color: above ? palette.destructive : palette.primary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${above ? '+' : ''}%${row.deltaPercent.abs().round()} ${above ? 'üstü' : 'altı'}',
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: above ? palette.destructive : palette.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Sen: ${formatKurus(row.actualKurus)}',
                            style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'Referans: ${formatKurus(row.benchmarkKurus)}',
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Stack(
                        children: [
                          Container(
                            height: 8,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: palette.muted.withValues(alpha: 0.4),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          FractionallySizedBox(
                            widthFactor: benchFraction,
                            child: Container(
                              height: 8,
                              decoration: BoxDecoration(
                                color: palette.mutedForeground.withValues(alpha: 0.25),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                          FractionallySizedBox(
                            widthFactor: actualFraction,
                            child: Container(
                              height: 8,
                              decoration: BoxDecoration(
                                color: above ? palette.accent : palette.primary,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
