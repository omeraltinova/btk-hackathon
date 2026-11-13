import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_client.dart';
import '../../core/format/tl_format.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/ledger_charts.dart';
import '../../core/widgets/ledger_widgets.dart';
import '../../core/widgets/weekly_quiz_card.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';

/// Dashboard — mobile adaptation of `/dashboard`.
/// Summary stats, envelope strip, top expense categories pie, recent
/// transactions, proactive insight hint.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  TransactionSummary? _summary;
  List<Transaction>? _recent;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final api = context.read<AppState>().api;
      // Materialize due recurring transactions once per dashboard load,
      // same contract as the web dashboard-client.
      api
          .requestJson<void>('/api/recurring/materialize',
              method: 'POST', fromJson: (_) {})
          .ignore();
      final summary = await api.requestJson(
        '/api/transactions/summary',
        fromJson: (j) =>
            TransactionSummary.fromJson(Map<String, dynamic>.from(j)),
      );
      final recent = await api.requestJson(
        '/api/transactions?page_size=5',
        fromJson: (j) => ((j as Map)['items'] as List)
            .map((e) => Transaction.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
      if (mounted) {
        setState(() {
          _summary = summary;
          _recent = recent;
        });
      }
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.detail);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        children: [
          if (_error != null)
            LedgerCard(
              child: Text(
                _error!,
                style: TextStyle(color: palette.destructive),
              ),
            )
          else if (_summary == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 80),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            _BalanceCard(summary: _summary!),
            if (_summary!.envelopes.isNotEmpty) ...[
              const SizedBox(height: 18),
              const LedgerSectionHeader(title: 'Zarflar'),
              SizedBox(
                height: 118,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _summary!.envelopes.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, i) => SizedBox(
                    width: 190,
                    child: _EnvelopeCard(envelope: _summary!.envelopes[i]),
                  ),
                ),
              ),
            ],
            if (_summary!.categoryTotals.isNotEmpty) ...[
              const SizedBox(height: 18),
              LedgerCard(
                binderHoles: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const LedgerSectionHeader(title: 'Bu ay nereye gitti?'),
                    LedgerPieChart(
                      data: [
                        for (final c in _summary!.categoryTotals.take(6))
                          ChartDatum(
                            label: c.categoryName,
                            value: double.tryParse(c.amount) ?? 0,
                            valueText: formatAmount(c.amount),
                          ),
                      ],
                      centerLabel: 'toplam',
                      centerValue: formatAmount(_summary!.spentMonth),
                    ),
                  ],
                ),
              ),
            ],
            if (_summary!.riskyCategory != null) ...[
              const SizedBox(height: 18),
              LedgerCard(
                color: palette.accent.withValues(alpha: 0.14),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        color: palette.accentForeground),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${_summary!.riskyCategory!.label} zarfı dikkat istiyor: '
                        '${formatAmount(_summary!.riskyCategory!.spent)} / '
                        '${formatAmount(_summary!.riskyCategory!.budget)}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
          const SizedBox(height: 18),
          const WeeklyQuizCard(),
          const SizedBox(height: 18),
          const LedgerSectionHeader(title: 'Son işlemler'),
          if (_recent == null)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_recent!.isEmpty)
            const EmptyLedger(
              icon: Icons.receipt_long_outlined,
              title: 'Henüz işlem yok',
              message:
                  'İlk giderini "İşlemler" sekmesinden ekle ya da fiş yükle.',
            )
          else
            LedgerCard(
              ledgerLines: false,
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, tx) in _recent!.indexed) ...[
                    if (i > 0) Divider(height: 1, color: palette.border),
                    _TransactionRow(tx: tx),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.summary});

  final TransactionSummary summary;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    return ReceiptTape(
      child: Column(
        children: [
          const StampLabel('Bu Ay'),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _BalanceStat(
                  label: 'Gelir',
                  amount: summary.income,
                  color: palette.primary,
                  change: summary.incomeChangePercent,
                ),
              ),
              Expanded(
                child: _BalanceStat(
                  label: 'Gider',
                  amount: summary.expense,
                  color: palette.destructive,
                  change: summary.expenseChangePercent,
                ),
              ),
              Expanded(
                child: _BalanceStat(
                  label: 'Net',
                  amount: summary.balance,
                  color: (double.tryParse(summary.balance) ?? 0) >= 0
                      ? palette.primary
                      : palette.destructive,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Dönem: ${formatDateIso(summary.periodStart)} – '
            '${formatDateIso(summary.periodEnd)}',
            style: TextStyle(fontSize: 11.5, color: palette.mutedForeground),
          ),
        ],
      ),
    );
  }
}

class _BalanceStat extends StatelessWidget {
  const _BalanceStat({
    required this.label,
    required this.amount,
    required this.color,
    this.change,
  });

  final String label;
  final String amount;
  final Color color;
  final String? change;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    return Column(
      children: [
        Text(
          label.toUpperCase(),
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
            color: palette.mutedForeground,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          formatAmount(amount),
          style: TextStyle(
            fontFamily: 'Afacad',
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        if (change != null && change!.isNotEmpty)
          Text(
            'geçen aya göre %$change',
            style: TextStyle(fontSize: 10.5, color: palette.mutedForeground),
          ),
      ],
    );
  }
}

class _EnvelopeCard extends StatelessWidget {
  const _EnvelopeCard({required this.envelope});

  final BudgetEnvelope envelope;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    return CashEnvelope(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            envelope.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
          ),
          const SizedBox(height: 2),
          Text(
            '${formatAmount(envelope.spent)} / ${formatAmount(envelope.budget)}',
            style: TextStyle(
              fontSize: 12,
              color: palette.mutedForeground,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          LedgerProgressBar(
            fraction: envelope.usedFraction,
            color: palette.severityColor(envelope.status),
          ),
          const SizedBox(height: 4),
          Text(
            '%${envelope.usedPercent} · ${formatAmount(envelope.remaining)} kaldı',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: palette.severityColor(envelope.status),
            ),
          ),
        ],
      ),
    );
  }
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({required this.tx});

  final Transaction tx;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: tx.isExpense
                  ? palette.destructive.withValues(alpha: 0.12)
                  : palette.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              tx.isExpense
                  ? Icons.south_west_rounded
                  : Icons.north_east_rounded,
              size: 17,
              color: tx.isExpense ? palette.destructive : palette.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tx.displayLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                Text(
                  formatDateTimeTR(tx.occurredAt),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: palette.mutedForeground,
                  ),
                ),
              ],
            ),
          ),
          MoneyText(
            tx.amount,
            type: tx.type,
            signAware: true,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          ),
        ],
      ),
    );
  }
}
