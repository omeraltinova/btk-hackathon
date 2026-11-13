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
  TransactionSummary? _summary;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _summary = null;
    });
    try {
      final api = context.read<AppState>().api;
      api
          .requestJson<void>('/api/recurring/materialize',
              method: 'POST', fromJson: (_) {})
          .ignore();
      final summary = await api.requestJson(
            '/api/transactions/summary?period=$_period',
            fromJson: (j) =>
                TransactionSummary.fromJson(Map<String, dynamic>.from(j)),
          );
      if (mounted) setState(() => _summary = summary);
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.detail);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final s = _summary;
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
                      '${formatDateIso(s.periodStart)} – ${formatDateIso(s.periodEnd)}',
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
              if (s.envelopes.isNotEmpty)
                LedgerCard(
                  ledgerLines: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const LedgerSectionHeader(title: 'Zarf durumu'),
                      LedgerBarList(
                        data: [
                          for (final e in s.envelopes)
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
