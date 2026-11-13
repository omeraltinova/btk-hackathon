import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/features/income_expense/application/income_expense_view.dart';
import 'package:cuzdan_kocu/features/income_expense/presentation/income_expense_charts.dart';
import 'package:cuzdan_kocu/features/income_expense/presentation/income_expense_widgets.dart';

/// Last six months inside the range (or the latest six when no range is set).
class IncomeExpenseMonthlySection extends StatelessWidget {
  const IncomeExpenseMonthlySection({super.key, required this.months, required this.hasRange});

  final List<MonthlyTotals> months;
  final bool hasRange;

  @override
  Widget build(BuildContext context) {
    return ReceiptTape(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          IncomeExpenseSectionHead(
            eyebrow: 'Ay ay ayrım',
            title: 'Gelir, gider ve net durum',
            trailing: IncomeExpenseStamp(hasRange ? 'Seçili aralık' : 'Son 6 ay'),
          ),
          const SizedBox(height: 16),
          if (months.isEmpty)
            const IncomeExpenseEmptyNote(
              title: 'Aylık ayrım için kayıt yok',
              message: 'Seçili tarihlerde gelir veya gider yok. Aralığı genişletebilir ya da yeni kayıt ekleyebilirsin.',
            )
          else ...<Widget>[
            MonthlyBarChart(months: months),
            const SizedBox(height: 16),
            for (final month in months) _MonthRow(month: month),
          ],
        ],
      ),
    );
  }
}

class _MonthRow extends StatelessWidget {
  const _MonthRow({required this.month});

  final MonthlyTotals month;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(palette.radius),
        border: Border.all(color: palette.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(monthLabel(DateTime(month.year, month.month)), style: textTheme.titleMedium),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _Figure(label: 'Gelir', kurus: month.income),
              ),
              Expanded(
                child: _Figure(label: 'Gider', kurus: month.expense),
              ),
              Expanded(
                child: _Figure(label: 'Net', kurus: month.net),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.kurus});

  final String label;
  final int kurus;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: textTheme.labelMedium?.copyWith(color: palette.mutedForeground)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(Money.formatKurus(kurus), style: textTheme.titleMedium),
        ),
      ],
    );
  }
}
