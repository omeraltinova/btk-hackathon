import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../core/recurring_analysis.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../widgets/ledger_widgets.dart';

class IncomeExpenseScreen extends StatefulWidget {
  const IncomeExpenseScreen({super.key});

  @override
  State<IncomeExpenseScreen> createState() => _IncomeExpenseScreenState();
}

class _IncomeExpenseScreenState extends State<IncomeExpenseScreen> {
  TransactionType _activeType = TransactionType.expense;
  String _preset = 'thisMonth'; // "thisMonth" | "lastMonth" | "last3Months" | "all"
  DateTime? _customStart;
  DateTime? _customEnd;

  List<TransactionItem> _filterTransactions(List<TransactionItem> all) {
    final now = DateTime.now().toUtc().add(const Duration(hours: 3));
    DateTime? start;
    DateTime? end;

    if (_preset == 'thisMonth') {
      start = DateTime(now.year, now.month, 1);
      end = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
    } else if (_preset == 'lastMonth') {
      start = DateTime(now.year, now.month - 1, 1);
      end = DateTime(now.year, now.month, 0, 23, 59, 59);
    } else if (_preset == 'last3Months') {
      start = DateTime(now.year, now.month - 2, 1);
      end = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
    } else if (_preset == 'custom') {
      start = _customStart;
      end = _customEnd != null
          ? DateTime(
              _customEnd!.year,
              _customEnd!.month,
              _customEnd!.day,
              23,
              59,
              59,
            )
          : null;
    }

    return all.where((tx) {
      final dt = toIstanbulDateTime(tx.occurredAt);
      if (start != null && dt.isBefore(start)) return false;
      if (end != null && dt.isAfter(end)) return false;
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final palette = LedgerPalette.of(context);

    final filtered = _filterTransactions(appState.transactions);
    var totalIncome = 0;
    var totalExpense = 0;
    final categoryBreakdown = <String, int>{};
    final monthlyBuckets = <String, _MonthBucket>{};

    for (final tx in filtered) {
      final kurus = amountToKurus(tx.amount);
      final dt = toIstanbulDateTime(tx.occurredAt);
      final monthKey =
          '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
      final bucket = monthlyBuckets.putIfAbsent(
        monthKey,
        () => _MonthBucket(label: formatMonthYearTR(dt)),
      );

      if (tx.type == TransactionType.income) {
        totalIncome += kurus;
        bucket.income += kurus;
      } else {
        totalExpense += kurus;
        bucket.expense += kurus;
      }

      if (tx.type == _activeType) {
        final catName = tx.categoryId != null
            ? (appState.categoryMap[tx.categoryId!]?.name ?? 'Genel')
            : 'Genel';
        categoryBreakdown[catName] =
            (categoryBreakdown[catName] ?? 0) + kurus;
      }
    }

    final netBalance = totalIncome - totalExpense;
    final sortedCats = categoryBreakdown.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final sortedMonthKeys = monthlyBuckets.keys.toList()
      ..sort((a, b) => b.compareTo(a));

    final recurringAnalyses = analyzeRecurringPayments(
      appState.subscriptions
          .where((s) => s.type == _activeType)
          .toList(),
      appState.transactions,
      appState.categoryMap,
    );

    var recurringMonthlyTotal = 0;
    for (final sub in appState.subscriptions.where((s) => s.isActive)) {
      final eq = monthlyEquivalentKurus(sub);
      if (sub.type == _activeType) {
        recurringMonthlyTotal += eq;
      }
    }

    final activeTransactions =
        filtered.where((tx) => tx.type == _activeType).toList();

    return RefreshIndicator(
      onRefresh: appState.reloadAllData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: <Widget>[
          LedgerSheet(
            showBinderHoles: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const StampLabel(
                  text: 'Gelir / Gider Analizi',
                  icon: Icons.analytics_outlined,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Dönem, kategori ve abonelik fiyat değişimi analizi',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 12),
                // Expense vs Income toggle
                Row(
                  children: <Widget>[
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('Gider Analizi'),
                        selected: _activeType == TransactionType.expense,
                        onSelected: (_) => setState(
                          () => _activeType = TransactionType.expense,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('Gelir Analizi'),
                        selected: _activeType == TransactionType.income,
                        onSelected: (_) => setState(
                          () => _activeType = TransactionType.income,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Date range presets
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    _PresetChip(
                      label: 'Bu ay',
                      selected: _preset == 'thisMonth',
                      onTap: () => setState(() => _preset = 'thisMonth'),
                    ),
                    _PresetChip(
                      label: 'Geçen ay',
                      selected: _preset == 'lastMonth',
                      onTap: () => setState(() => _preset = 'lastMonth'),
                    ),
                    _PresetChip(
                      label: 'Son 3 ay',
                      selected: _preset == 'last3Months',
                      onTap: () => setState(() => _preset = 'last3Months'),
                    ),
                    _PresetChip(
                      label: 'Tüm kayıtlar',
                      selected: _preset == 'all',
                      onTap: () => setState(() => _preset = 'all'),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.date_range, size: 15),
                      label: Text(
                        _preset == 'custom' &&
                                _customStart != null &&
                                _customEnd != null
                            ? '${formatDateTR(toDateInputString(_customStart!))} - ${formatDateTR(toDateInputString(_customEnd!))}'
                            : 'Özel aralık',
                        style: const TextStyle(fontSize: 12),
                      ),
                      onPressed: () async {
                        final range = await showDateRangePicker(
                          context: context,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now().add(const Duration(days: 30)),
                        );
                        if (range != null) {
                          setState(() {
                            _preset = 'custom';
                            _customStart = range.start;
                            _customEnd = range.end;
                          });
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 4 Summary Envelopes
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: <Widget>[
              _SummaryBox(
                label: 'Dönem Geliri',
                value: formatKurus(totalIncome),
                detail: 'Seçili aralık toplamı',
              ),
              _SummaryBox(
                label: 'Dönem Gideri',
                value: formatKurus(totalExpense),
                detail: 'Seçili aralık toplamı',
              ),
              _SummaryBox(
                label: 'Net Durum',
                value: formatKurus(netBalance),
                detail: netBalance >= 0 ? 'Pozitif bakiye' : 'Açık bakiye',
              ),
              _SummaryBox(
                label: _activeType == TransactionType.expense
                    ? 'Aylık Düzenli Gider'
                    : 'Aylık Düzenli Gelir',
                value: formatKurus(recurringMonthlyTotal),
                detail: 'Aktif tekrarlayan etkisi',
              ),
            ],
          ),

          // Category Donut Chart
          const SizedBox(height: 16),
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SectionEyebrow(
                  _activeType == TransactionType.expense
                      ? 'Gider kategori dağılımı'
                      : 'Gelir kaynak dağılımı',
                ),
                const SizedBox(height: 4),
                Text(
                  _activeType == TransactionType.expense
                      ? 'Hangi kategorilere ne kadar harcandı?'
                      : 'Gelirler hangi kalemlerden geldi?',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                InteractiveDonutChart(
                  slices: List<DonutChartSlice>.generate(
                    sortedCats.length,
                    (index) {
                      final entry = sortedCats[index];
                      return DonutChartSlice(
                        label: entry.key,
                        value: entry.value.toDouble(),
                        formattedValue: formatKurus(entry.value),
                        color: palette.chartPalette[
                            index % palette.chartPalette.length],
                      );
                    },
                  ),
                  centerTitle: _activeType == TransactionType.expense
                      ? 'Toplam Gider'
                      : 'Toplam Gelir',
                  centerValue: formatKurus(
                    _activeType == TransactionType.expense
                        ? totalExpense
                        : totalIncome,
                  ),
                ),
              ],
            ),
          ),

          // Month by Month Breakdown
          if (sortedMonthKeys.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            ReceiptTape(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const SectionEyebrow('Aylık özet tablosu'),
                  const SizedBox(height: 4),
                  const Text(
                    'Gelir, gider ve net durum',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 10),
                  ...sortedMonthKeys.map((key) {
                    final b = monthlyBuckets[key]!;
                    final net = b.income - b.expense;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: palette.background.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: palette.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Text(
                                  b.label,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13.5,
                                  ),
                                ),
                                Text(
                                  'Net: ${formatKurus(net)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13,
                                    color: net >= 0
                                        ? palette.primary
                                        : palette.destructive,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Gelir: ${formatKurus(b.income)} · Gider: ${formatKurus(b.expense)}',
                              style: TextStyle(
                                color: palette.mutedForeground,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],

          // Recurring Payment History & Price Increase Analysis
          if (recurringAnalyses.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            LedgerSheet(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const SectionEyebrow('Tekrarlayan kayıt ve zam analizi'),
                  const SizedBox(height: 4),
                  Text(
                    _activeType == TransactionType.expense
                        ? 'Abonelik ve fatura geçmişi'
                        : 'Düzenli gelir geçmişi',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...recurringAnalyses.map((item) {
                    final hasIncrease =
                        item.deltaKurus != null && item.deltaKurus! > 0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: palette.background.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: palette.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    '${item.subscription.name} (${item.categoryName})',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                Text(
                                  formatKurus(item.currentAmountKurus),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${item.cycleLabel} · Aylık karşılığı: ${formatKurus(item.monthlyEquivalentKurus)}',
                              style: TextStyle(
                                color: palette.mutedForeground,
                                fontSize: 12,
                              ),
                            ),
                            if (item.deltaKurus != null &&
                                item.deltaKurus != 0) ...<Widget>[
                              const SizedBox(height: 6),
                              StampLabel(
                                text:
                                    'Önceki: ${formatKurus(item.previousAmountKurus ?? 0)} · Fark: ${formatKurus(item.deltaKurus!)}${item.deltaPercent != null ? ' (%${item.deltaPercent})' : ''}',
                                color: hasIncrease
                                    ? palette.destructive
                                    : palette.primary,
                                tilted: false,
                              ),
                            ],
                            if (item.history.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: item.history
                                    .take(4)
                                    .map(
                                      (h) => Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: palette.card,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          border:
                                              Border.all(color: palette.border),
                                        ),
                                        child: Text(
                                          '${h.monthLabel}: ${h.amountFormatted}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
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

          // Filtered Transactions List
          const SizedBox(height: 16),
          ReceiptTape(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SectionEyebrow(
                  'Seçili dönem kayıtları (${activeTransactions.length})',
                ),
                const SizedBox(height: 8),
                if (activeTransactions.isEmpty)
                  Text(
                    'Bu tarih aralığında kayıt bulunamadı.',
                    style: TextStyle(
                      color: palette.mutedForeground,
                      fontSize: 13,
                    ),
                  )
                else
                  ...activeTransactions.map((tx) {
                    final catName = tx.categoryId != null
                        ? (appState.categoryMap[tx.categoryId!]?.name ??
                            'Genel')
                        : 'Genel';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: palette.background.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: palette.border),
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    tx.merchant ?? tx.description ?? catName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    '$catName · ${formatDateTR(tx.occurredAt)}',
                                    style: TextStyle(
                                      color: palette.mutedForeground,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              formatSignedAmount(
                                amount: tx.amount,
                                isExpense: tx.type == TransactionType.expense,
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthBucket {
  _MonthBucket({required this.label});
  final String label;
  int income = 0;
  int expense = 0;
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? palette.primary : palette.background,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? palette.primary : palette.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? palette.primaryForeground : palette.foreground,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _SummaryBox extends StatelessWidget {
  const _SummaryBox({
    required this.label,
    required this.value,
    required this.detail,
  });

  final String label;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    return CashEnvelope(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.secondaryForeground,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.mutedForeground,
              fontSize: 10.5,
            ),
          ),
        ],
      ),
    );
  }
}
