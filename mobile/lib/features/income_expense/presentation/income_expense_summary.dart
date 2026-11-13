import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/cash_envelope.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/features/income_expense/application/income_expense_type.dart';
import 'package:cuzdan_kocu/features/income_expense/application/income_expense_view.dart';
import 'package:cuzdan_kocu/features/income_expense/presentation/income_expense_widgets.dart';

/// The four totals cards. Range and type drive them, as on the web.
class IncomeExpenseTotals extends StatelessWidget {
  const IncomeExpenseTotals({
    super.key,
    required this.view,
    required this.type,
    required this.rangeSummary,
  });

  final IncomeExpenseView view;
  final IncomeExpenseType type;
  final String rangeSummary;

  @override
  Widget build(BuildContext context) {
    final isIncome = type == IncomeExpenseType.income;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        IntrinsicHeight(
          child: Row(
            children: <Widget>[
              Expanded(
                child: _TotalCard(
                  label: 'Seçili aralık',
                  value: Money.formatKurus(view.rangeTotalKurus),
                  caption: '${isIncome ? 'Gelir toplamı' : 'Gider toplamı'} / $rangeSummary',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _TotalCard(
                  label: 'Tüm kayıtlar',
                  value: Money.formatKurus(view.allTimeTotalKurus),
                  caption: 'Son 100 işlem içinde',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            children: <Widget>[
              Expanded(
                child: _TotalCard(
                  label: 'Kategori seti',
                  value: '${view.categorySetCount}',
                  caption: isIncome ? 'Gelire özel seçenek' : 'Gidere özel seçenek',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _TotalCard(
                  label: 'Tekrarlayan net',
                  value: Money.formatKurus(view.recurringNetKurus),
                  caption:
                      'Gelir ${Money.formatKurus(view.recurringIncomeKurus)} / gider '
                      '${Money.formatKurus(view.recurringExpenseKurus)}.',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Current-month income, expense and net from `GET /api/transactions/summary`.
/// The date range does not apply here; the stamp says so.
class IncomeExpenseMonthStrip extends StatelessWidget {
  const IncomeExpenseMonthStrip({super.key, required this.summary});

  final TransactionSummary summary;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final net = Money.fromApi(summary.income) - Money.fromApi(summary.expense);
    return LedgerSheet(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const IncomeExpenseSectionHead(
            eyebrow: 'Aylık durum penceresi',
            title: 'Gelir ve gider akışı',
            trailing: IncomeExpenseStamp('Bu ay'),
          ),
          const SizedBox(height: 8),
          _StripRow(
            label: 'Gelir',
            amount: Money.formatApi(summary.income),
            caption: _trendCaption(
              summary.incomeChangePercent,
              increase: 'gelir arttı',
              decrease: 'gelir azaldı',
            ),
          ),
          Divider(height: 1, color: palette.ruledLine),
          _StripRow(
            label: 'Gider',
            amount: Money.formatApi(summary.expense),
            caption: _trendCaption(
              summary.expenseChangePercent,
              increase: 'gider arttı',
              decrease: 'gider azaldı',
            ),
          ),
          Divider(height: 1, color: palette.ruledLine),
          _StripRow(label: 'Net', amount: Money.formatKurus(net), caption: 'Gelir eksi gider'),
        ],
      ),
    );
  }
}

class _TotalCard extends StatelessWidget {
  const _TotalCard({required this.label, required this.value, required this.caption});

  final String label;
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return CashEnvelope(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: textTheme.labelMedium?.copyWith(
              color: palette.secondaryForeground.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              style: textTheme.headlineMedium?.copyWith(
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(caption, style: textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _StripRow extends StatelessWidget {
  const _StripRow({required this.label, required this.amount, required this.caption});

  final String label;
  final String amount;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: textTheme.labelMedium?.copyWith(color: palette.mutedForeground)),
                const SizedBox(height: 4),
                Text(caption, style: textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              amount,
              style: textTheme.headlineSmall?.copyWith(
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Web copy from the dashboard's trend badge.
String _trendCaption(String? change, {required String increase, required String decrease}) {
  final value = change == null ? null : double.tryParse(change.trim().replaceAll(',', '.'));
  if (value == null) return 'Geçen ay verisi yok';
  if (value == 0) return 'Geçen ayla aynı';
  return '${Money.formatPercent(change)} · ${value > 0 ? increase : decrease}';
}
