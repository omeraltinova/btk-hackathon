import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_client.dart';
import '../../core/format/tl_format.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/ledger_charts.dart';
import '../../core/widgets/ledger_widgets.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';

/// Gelir / Gider — `/income-expense` counterpart: date-range selector,
/// income-vs-expense columns, category pie, monthly bars.
class IncomeExpenseScreen extends StatefulWidget {
  const IncomeExpenseScreen({super.key});

  @override
  State<IncomeExpenseScreen> createState() => _IncomeExpenseScreenState();
}

class _IncomeExpenseScreenState extends State<IncomeExpenseScreen> {
  String _period = 'month'; // week | month | year
  _PeriodStats? _stats;
  List<BudgetEnvelope>? _envelopes;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _stats = null;
    });
    try {
      final api = context.read<AppState>().api;
      api
          .requestJson<void>('/api/recurring/materialize',
              method: 'POST', fromJson: (_) {})
          .ignore();
      // `/api/transactions/summary` has no period param — the web page does
      // the same aggregation client-side over the transaction list.
      final txs = await api.requestJson(
        '/api/transactions?limit=100',
        fromJson: (j) => (j as List)
            .map((e) => Transaction.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
      final cats = await api.requestJson(
        '/api/categories',
        fromJson: (j) => (j as List)
            .map((e) => Category.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
      final summary = await api.requestJson(
        '/api/transactions/summary',
        fromJson: (j) =>
            TransactionSummary.fromJson(Map<String, dynamic>.from(j)),
      );
      if (mounted) {
        setState(() {
          _stats = _aggregate(txs, cats);
          _envelopes = summary.envelopes;
        });
      }
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.detail);
    }
  }

  /// Aggregate the transaction list for the selected period, mirroring the
  /// web's `transactionInDateRange` + `summarizeTransactions` helpers.
  /// Boundaries are Istanbul wall-clock days; money stays in kuruş.
  _PeriodStats _aggregate(List<Transaction> txs, List<Category> cats) {
    final nowIst = toIstanbul(DateTime.now());
    final start = switch (_period) {
      'week' => DateTime.utc(nowIst.year, nowIst.month, nowIst.day)
          .subtract(Duration(days: nowIst.weekday - 1)),
      'year' => DateTime.utc(nowIst.year),
      _ => DateTime.utc(nowIst.year, nowIst.month),
    };
    final startKey = _dateKey(start);
    final endKey =
        _dateKey(DateTime.utc(nowIst.year, nowIst.month, nowIst.day));
    final names = {for (final c in cats) c.id: c.name};
    var income = 0, expense = 0;
    final totals = <String, int>{};
    for (final t in txs) {
      final day = formatDateIso(t.occurredAt);
      if (day.isEmpty ||
          day.compareTo(startKey) < 0 ||
          day.compareTo(endKey) > 0) {
        continue;
      }
      final kurus = amountToKurus(t.amount);
      if (t.type == 'income') {
        income += kurus;
      } else {
        expense += kurus;
        totals[t.categoryId ?? ''] =
            (totals[t.categoryId ?? ''] ?? 0) + kurus;
      }
    }
    final entries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = entries.fold<int>(0, (sum, e) => sum + e.value);
    return _PeriodStats(
      startKey: startKey,
      endKey: endKey,
      income: _decimal(income),
      expense: _decimal(expense),
      balance: _decimal(income - expense),
      categoryTotals: [
        for (final e in entries)
          CategoryTotal(
            categoryId: e.key.isEmpty ? null : e.key,
            categoryName: e.key.isEmpty
                ? 'Kategorisiz'
                : names[e.key] ?? 'Kategori',
            amount: _decimal(e.value),
            percentage: _percentTenths(e.value, total),
          ),
      ],
    );
  }

  /// Integer kuruş → backend decimal string ("1250.50").
  static String _decimal(int kurus) {
    final sign = kurus < 0 ? '-' : '';
    final abs = kurus.abs();
    return '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
  }

  /// Share of [part] in [total], one decimal like the backend's summary.
  static String _percentTenths(int part, int total) {
    if (total == 0) return '0';
    final tenths = part * 1000 ~/ total;
    return '${tenths ~/ 10}.${tenths % 10}';
  }

  static String _dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final s = _stats;
    return Scaffold(
      appBar: AppBar(title: const Text('Gelir / Gider')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'week', label: Text('Bu hafta')),
                ButtonSegment(value: 'month', label: Text('Bu ay')),
                ButtonSegment(value: 'year', label: Text('Bu yıl')),
              ],
              selected: {_period},
              onSelectionChanged: (v) {
                setState(() => _period = v.first);
                _load();
              },
            ),
            const SizedBox(height: 14),
            if (_error != null)
              LedgerCard(
                child: Text(_error!,
                    style: TextStyle(color: palette.destructive)),
              )
            else if (s == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 80),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              ReceiptTape(
                child: Column(
                  children: [
                    const StampLabel('Dönem Özeti'),
                    const SizedBox(height: 8),
                    Text(
                      s.periodLabel,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.mutedForeground,
                      ),
                    ),
                    const SizedBox(height: 10),
                    LedgerColumnChart(
                      height: 180,
                      data: [
                        ChartDatum(
                          label: 'Gelir',
                          value: double.tryParse(s.income) ?? 0,
                          valueText: formatAmount(s.income),
                        ),
                        ChartDatum(
                          label: 'Gider',
                          value: double.tryParse(s.expense) ?? 0,
                          valueText: formatAmount(s.expense),
                        ),
                        ChartDatum(
                          label: 'Net',
                          value: double.tryParse(s.balance) ?? 0,
                          valueText: formatAmount(s.balance),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (s.categoryTotals.isNotEmpty)
                LedgerCard(
                  binderHoles: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const LedgerSectionHeader(
                          title: 'Kategori dağılımı'),
                      LedgerPieChart(
                        data: [
                          for (final c in s.categoryTotals)
                            ChartDatum(
                              label: c.categoryName,
                              value: double.tryParse(c.amount) ?? 0,
                              valueText:
                                  '${formatAmount(c.amount)} · %${c.percentage}',
                            ),
                        ],
                        centerLabel: 'gider',
                        centerValue: formatAmount(s.expense),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              if (s.categoryTotals.isNotEmpty)
                LedgerCard(
                  ledgerLines: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const LedgerSectionHeader(
                          title: 'En yüksek kategoriler'),
                      LedgerBarList(
                        data: [
                          for (final c in s.categoryTotals)
                            ChartDatum(
                              label: c.categoryName,
                              value: double.tryParse(c.amount) ?? 0,
                              valueText:
                                  '${formatAmount(c.amount)} (%${c.percentage})',
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              if ((_envelopes ?? const []).isNotEmpty)
                LedgerCard(
                  ledgerLines: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const LedgerSectionHeader(title: 'Zarf durumu'),
                      LedgerBarList(
                        data: [
                          for (final e in _envelopes!)
                            ChartDatum(
                              label: e.label,
                              value: double.tryParse(e.spent) ?? 0,
                              valueText:
                                  '${formatAmount(e.spent)} / ${formatAmount(e.budget)}',
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Period totals computed client-side — `/api/transactions/summary` is
/// month-only, so the selector aggregates the transaction list itself.
class _PeriodStats {
  const _PeriodStats({
    required this.startKey,
    required this.endKey,
    required this.income,
    required this.expense,
    required this.balance,
    required this.categoryTotals,
  });

  /// Istanbul date keys in `yyyy-mm-dd` form.
  final String startKey;
  final String endKey;
  final String income;
  final String expense;
  final String balance;
  final List<CategoryTotal> categoryTotals;

  String get periodLabel => '${_tr(startKey)} – ${_tr(endKey)}';

  static String _tr(String key) =>
      '${key.substring(8)}.${key.substring(5, 7)}.${key.substring(0, 4)}';
}
