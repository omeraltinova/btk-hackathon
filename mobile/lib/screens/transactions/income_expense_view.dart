// Detailed Income/Expense analytics screen mirroring `IncomeExpenseClient.tsx`:
// - Stream toggle (`Giderler` / `Gelirler`)
// - Period presets (`Bu ay`, `Geçen ay`, `Son 3 ay`, `Tüm kayıtlar`, `Özel aralık`)
//   evaluated strictly in `Europe/Istanbul`
// - 4 CashEnvelope KPIs, 6-month grouped bar chart, interactive category donut,
//   editable transaction list, and recurring payment history + increase analyzer.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/ledger_charts.dart';
import '../../widgets/ledger_primitives.dart';
import '../../widgets/transaction_edit_sheet.dart';

class IncomeExpenseView extends StatefulWidget {
  const IncomeExpenseView({
    super.key,
    required this.categories,
    required this.transactions,
    required this.subscriptions,
    required this.onRefresh,
  });

  final List<Category> categories;
  final List<TransactionItem> transactions;
  final List<SubscriptionItem> subscriptions;
  final Future<void> Function() onRefresh;

  @override
  State<IncomeExpenseView> createState() => _IncomeExpenseViewState();
}

class _IncomeExpenseViewState extends State<IncomeExpenseView> {
  TransactionType _stream = TransactionType.expense;
  String _preset =
      'this_month'; // 'this_month' | 'last_month' | '3m' | 'all' | 'custom'
  DateTime? _customStart;
  DateTime? _customEnd;

  String _categoryName(String? id) {
    if (id == null || id.isEmpty) return 'Kategorisiz';
    for (final c in widget.categories) {
      if (c.id == id) return c.name;
    }
    return 'Kategorisiz';
  }

  ({String startKey, String endKey}) _activeRangeKeys() {
    final now = nowInIstanbul();
    final todayKey = toApiDateString(now);

    switch (_preset) {
      case 'last_month':
        final prevMonthEnd = DateTime.utc(now.year, now.month, 0);
        final prevMonthStart = DateTime.utc(
          prevMonthEnd.year,
          prevMonthEnd.month,
          1,
        );
        return (
          startKey: toApiDateString(prevMonthStart),
          endKey: toApiDateString(prevMonthEnd),
        );
      case '3m':
        final threeMonthsStart = DateTime.utc(now.year, now.month - 2, 1);
        return (startKey: toApiDateString(threeMonthsStart), endKey: todayKey);
      case 'custom':
        final s = _customStart ?? DateTime.utc(now.year, now.month, 1);
        final e = _customEnd ?? now;
        return (startKey: toApiDateString(s), endKey: toApiDateString(e));
      case 'all':
        return (startKey: '0000-01-01', endKey: '9999-12-31');
      case 'this_month':
      default:
        final monthStart = DateTime.utc(now.year, now.month, 1);
        final monthEnd = DateTime.utc(now.year, now.month + 1, 0);
        return (
          startKey: toApiDateString(monthStart),
          endKey: toApiDateString(monthEnd),
        );
    }
  }

  List<LedgerGroupedMonthPoint> _buildSixMonthSeries() {
    final now = nowInIstanbul();
    final months = <String>[];
    final incomeByMonth = <String, int>{};
    final expenseByMonth = <String, int>{};

    for (var i = 5; i >= 0; i--) {
      final dt = DateTime.utc(now.year, now.month - i, 1);
      final key = '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
      months.add(key);
      incomeByMonth[key] = 0;
      expenseByMonth[key] = 0;
    }

    for (final tx in widget.transactions) {
      final key = istanbulDateKey(tx.occurredAt).substring(0, 7);
      if (!incomeByMonth.containsKey(key)) continue;
      final kurus = amountToKurus(tx.amount).abs();
      if (tx.type == TransactionType.income) {
        incomeByMonth[key] = (incomeByMonth[key] ?? 0) + kurus;
      } else {
        expenseByMonth[key] = (expenseByMonth[key] ?? 0) + kurus;
      }
    }

    return months
        .map(
          (String m) => LedgerGroupedMonthPoint(
            monthLabel: formatMonthKeyTR(m),
            incomeKurus: incomeByMonth[m] ?? 0,
            expenseKurus: expenseByMonth[m] ?? 0,
          ),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final range = _activeRangeKeys();

    final filtered = widget.transactions.where((TransactionItem tx) {
      if (tx.type != _stream) return false;
      final dKey = istanbulDateKey(tx.occurredAt);
      return dKey.compareTo(range.startKey) >= 0 &&
          dKey.compareTo(range.endKey) <= 0;
    }).toList();

    final totalKurus = filtered.fold<int>(
      0,
      (int sum, TransactionItem tx) => sum + amountToKurus(tx.amount).abs(),
    );
    final avgKurus = filtered.isEmpty
        ? 0
        : (totalKurus / filtered.length).round();

    final byCategoryKurus = <String, int>{};
    for (final tx in filtered) {
      final cName = _categoryName(tx.categoryId);
      byCategoryKurus[cName] =
          (byCategoryKurus[cName] ?? 0) + amountToKurus(tx.amount).abs();
    }
    final sortedCategories = byCategoryKurus.entries.toList()
      ..sort(
        (MapEntry<String, int> a, MapEntry<String, int> b) =>
            b.value.compareTo(a.value),
      );
    final topCategory = sortedCategories.isNotEmpty
        ? sortedCategories.first
        : null;

    final slices = List<LedgerSliceData>.generate(sortedCategories.length, (
      int i,
    ) {
      final entry = sortedCategories[i];
      final pct = totalKurus > 0 ? (entry.value / totalKurus) * 100.0 : 0.0;
      return LedgerSliceData(
        label: entry.key,
        value: entry.value.toDouble(),
        formattedAmount: formatKurus(entry.value),
        formattedShare: formatPlainPercentTR(pct.toStringAsFixed(1)),
        color: tokens.chartColor(i),
      );
    });

    final matchingSubs = widget.subscriptions
        .where((SubscriptionItem s) => s.type == _stream)
        .toList();
    final activeRecurringMonthlyKurus = matchingSubs
        .where((SubscriptionItem s) => s.isActive)
        .fold<int>(
          0,
          (int sum, SubscriptionItem s) =>
              sum + amountToKurus(s.monthlyEquivalent).abs(),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: <Widget>[
        LedgerSheet(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const StampBadge(
                label: 'Detaylı Akış Analizi',
                icon: Icons.pie_chart_outline_rounded,
              ),
              const SizedBox(height: 8),
              Text(
                _stream == TransactionType.expense
                    ? 'Gider dağılımı ve geçmiş'
                    : 'Gelir kaynakları ve geçmiş',
                style: context.displayStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<TransactionType>(
                  segments: const <ButtonSegment<TransactionType>>[
                    ButtonSegment<TransactionType>(
                      value: TransactionType.expense,
                      label: Text('Giderler'),
                    ),
                    ButtonSegment<TransactionType>(
                      value: TransactionType.income,
                      label: Text('Gelirler'),
                    ),
                  ],
                  selected: <TransactionType>{_stream},
                  onSelectionChanged: (Set<TransactionType> s) =>
                      setState(() => _stream = s.first),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children:
                    <({String id, String label})>[
                      (id: 'this_month', label: 'Bu ay'),
                      (id: 'last_month', label: 'Geçen ay'),
                      (id: '3m', label: 'Son 3 ay'),
                      (id: 'all', label: 'Tüm kayıtlar'),
                      (id: 'custom', label: 'Özel aralık'),
                    ].map((p) {
                      final selected = _preset == p.id;
                      return ChoiceChip(
                        label: Text(p.label),
                        selected: selected,
                        onSelected: (_) => setState(() => _preset = p.id),
                      );
                    }).toList(),
              ),
              if (_preset == 'custom') ...<Widget>[
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _customStart ?? DateTime(2026, 1, 1),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null && mounted) {
                            setState(() => _customStart = picked);
                          }
                        },
                        icon: const Icon(Icons.event_rounded, size: 16),
                        label: Text(
                          _customStart == null
                              ? 'Başlangıç'
                              : formatDateObjectTR(_customStart!),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _customEnd ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null && mounted) {
                            setState(() => _customEnd = picked);
                          }
                        },
                        icon: const Icon(Icons.event_rounded, size: 16),
                        label: Text(
                          _customEnd == null
                              ? 'Bitiş'
                              : formatDateObjectTR(_customEnd!),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: CashEnvelopeCard(
                eyebrow: _stream == TransactionType.expense
                    ? 'Toplam gider'
                    : 'Toplam gelir',
                value: formatKurus(totalKurus),
                valueColor: _stream == TransactionType.income
                    ? tokens.primary
                    : tokens.foreground,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CashEnvelopeCard(
                eyebrow: 'Kayıt ve ortalama',
                value: '${filtered.length} işlem',
                subtitle: 'Ortalama: ${formatKurus(avgKurus)}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: CashEnvelopeCard(
                eyebrow: 'En büyük kalem',
                value: topCategory?.key ?? 'Yok',
                subtitle: topCategory != null
                    ? formatKurus(topCategory.value)
                    : 'Dönemde kayıt yok',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CashEnvelopeCard(
                eyebrow: 'Aylık tekrarlayan',
                value: formatKurus(activeRecurringMonthlyKurus),
                subtitle: '${matchingSubs.length} tanımlı tekrarlayan',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: tokens.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: tokens.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('6 AYLIK SEYİR', style: context.eyebrowStyle()),
              const SizedBox(height: 2),
              Text(
                'Gelir ve gider karşılaştırması',
                style: context.displayStyle(fontSize: 21),
              ),
              const SizedBox(height: 12),
              LedgerGroupedBarChart(points: _buildSixMonthSeries()),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: tokens.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: tokens.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('DÖNEM DAĞILIMI', style: context.eyebrowStyle()),
              const SizedBox(height: 2),
              Text(
                'Kategorilere göre paylar',
                style: context.displayStyle(fontSize: 21),
              ),
              const SizedBox(height: 12),
              LedgerDonutChart(slices: slices),
            ],
          ),
        ),
        if (matchingSubs.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: tokens.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: tokens.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('TEKRARLAYAN ANALİZİ', style: context.eyebrowStyle()),
                const SizedBox(height: 2),
                Text(
                  'Ödeme geçmişi ve artış takibi',
                  style: context.displayStyle(fontSize: 21),
                ),
                const SizedBox(height: 10),
                ...matchingSubs.map((SubscriptionItem sub) {
                  final history = subscriptionPaymentHistory(
                    widget.transactions,
                    sub,
                  );
                  final paidTotal = subscriptionPaidTotalKurus(
                    widget.transactions,
                    sub,
                  );
                  final latestDelta = subscriptionLatestIncreaseKurus(
                    widget.transactions,
                    sub,
                  );
                  final maxHist = history.fold<int>(
                    1,
                    (int m, TransactionItem t) =>
                        math.max(m, amountToKurus(t.amount).abs()),
                  );

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: tokens.muted.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: tokens.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  sub.name,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () async {
                                  final changed =
                                      await showRecurringManagerSheet(
                                        context: context,
                                        subscription: sub,
                                        categories: widget.categories,
                                        transactions: widget.transactions,
                                      );
                                  if (changed == true) {
                                    await widget.onRefresh();
                                  }
                                },
                                child: const Text('Yönet'),
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            children: <Widget>[
                              Text(
                                'Güncel: ${formatAmountString(sub.amount)}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'Toplam ödenen: ${formatKurus(paidTotal)} (${history.length} kayıt)',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: tokens.mutedForeground,
                                ),
                              ),
                              if (latestDelta != null && latestDelta != 0)
                                Text(
                                  latestDelta > 0
                                      ? 'Son değişim: +${formatKurus(latestDelta)}'
                                      : 'Son değişim: ${formatKurus(latestDelta)}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: latestDelta > 0
                                        ? tokens.destructive
                                        : tokens.primary,
                                  ),
                                ),
                            ],
                          ),
                          if (history.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 36,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: history.reversed.take(6).map((
                                  TransactionItem tx,
                                ) {
                                  final frac =
                                      (amountToKurus(tx.amount).abs() / maxHist)
                                          .clamp(0.18, 1.0);
                                  return Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 2,
                                      ),
                                      child: FractionallySizedBox(
                                        heightFactor: frac,
                                        alignment: Alignment.bottomCenter,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: tokens.primary.withValues(
                                              alpha: 0.75,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              5,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: tokens.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: tokens.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('FİLTRELENEN KAYITLAR', style: context.eyebrowStyle()),
              const SizedBox(height: 2),
              Text(
                '${filtered.length} kayıt listeleniyor',
                style: context.displayStyle(fontSize: 21),
              ),
              const SizedBox(height: 10),
              if (filtered.isEmpty)
                const EmptyStateCard(
                  icon: Icons.filter_list_off_rounded,
                  title: 'Bu filtrede kayıt bulunmuyor',
                  description: 'Farklı bir tarih aralığı seçebilir veya İşlemler sekmesinden yeni kayıt ekleyebilirsin.',
                )
              else
                ...filtered.map((TransactionItem tx) {
                  final catName = _categoryName(tx.categoryId);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      type: MaterialType.transparency,
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: tokens.border),
                        ),
                        tileColor: tokens.muted.withValues(alpha: 0.3),
                        title: Text(
                          tx.merchant ?? catName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          '$catName · ${formatDateTR(tx.occurredAt)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: tokens.mutedForeground,
                          ),
                        ),
                        trailing: Text(
                          formatTransactionAmount(tx.amount, tx.type),
                          style: context.displayStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            tabular: true,
                          ),
                        ),
                        onTap: () async {
                          final changed = await showTransactionEditSheet(
                            context: context,
                            transaction: tx,
                            categories: widget.categories,
                          );
                          if (changed == true) {
                            await widget.onRefresh();
                          }
                        },
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ],
    );
  }
}
