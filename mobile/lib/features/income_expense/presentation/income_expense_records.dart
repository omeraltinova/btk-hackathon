import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/features/income_expense/application/income_expense_view.dart';
import 'package:cuzdan_kocu/features/income_expense/presentation/income_expense_widgets.dart';

/// Rows of the active type inside the range, grouped by Istanbul day. Tapping a row
/// edits it; the screen refreshes when the sheet saves.
class IncomeExpenseRecords extends StatelessWidget {
  const IncomeExpenseRecords({
    super.key,
    required this.view,
    required this.rangeSummary,
    required this.onEdit,
  });

  final IncomeExpenseView view;
  final String rangeSummary;
  final ValueChanged<Transaction> onEdit;

  @override
  Widget build(BuildContext context) {
    final content = <Widget>[];
    if (view.rangeTyped.isEmpty) {
      content.add(
        const IncomeExpenseEmptyNote(
          title: 'Kayıt yok',
          message: 'Seçili tarihlerde bu türde kayıt yok. Farklı bir aralık seçebilir ya da yeni gelir/gider ekleyebilirsin.',
        ),
      );
    } else {
      for (final group in view.dayGroups) {
        content.add(_DayHeader(dayKey: group.dayKey));
        for (final transaction in group.items) {
          content.add(
            _RecordRow(
              transaction: transaction,
              categoryName: view.categoryNameOf(transaction),
              onTap: () => onEdit(transaction),
            ),
          );
        }
      }
    }
    return ReceiptTape(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          IncomeExpenseSectionHead(
            eyebrow: 'Tarihli liste',
            title: 'Kayıt ayrıntıları',
            subtitle: rangeSummary,
            trailing: const IncomeExpenseStamp('Düzenlenebilir'),
          ),
          const SizedBox(height: 16),
          ...content,
        ],
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.dayKey});

  final String dayKey;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Row(
        children: <Widget>[
          Text(
            formatApiDate(dayKey),
            style: textTheme.titleSmall?.copyWith(color: palette.mutedForeground),
          ),
          const SizedBox(width: 10),
          Expanded(child: Divider(height: 1, color: palette.ruledLine)),
        ],
      ),
    );
  }
}

class _RecordRow extends StatelessWidget {
  const _RecordRow({required this.transaction, required this.categoryName, required this.onTap});

  final Transaction transaction;
  final String categoryName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final kurus = Money.fromApi(transaction.amount);
    final isIncome = transaction.isIncome;
    final radius = BorderRadius.circular(palette.radius + 2);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: palette.background.withValues(alpha: 0.7),
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        transaction.merchant ?? transaction.description ?? 'İsimsiz işlem',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(categoryName, style: textTheme.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Text(
                      signedKurusText(kurus, isIncome: isIncome),
                      style: textTheme.titleMedium?.copyWith(
                        color: isIncome ? palette.income : palette.expense,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Icon(Icons.edit_outlined, size: 16, color: palette.mutedForeground),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
