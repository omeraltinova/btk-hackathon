import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/features/income_expense/application/income_expense_view.dart';
import 'package:cuzdan_kocu/features/income_expense/presentation/income_expense_charts.dart';
import 'package:cuzdan_kocu/features/income_expense/presentation/income_expense_widgets.dart';

/// Matched payment history per subscription: paid total, count and latest increase.
/// Linked rows match exactly; the web's heuristics cover the rest.
class IncomeExpenseRecurringSection extends StatelessWidget {
  const IncomeExpenseRecurringSection({
    super.key,
    required this.view,
    required this.rangeSummary,
    required this.onSelect,
  });

  final IncomeExpenseView view;
  final String rangeSummary;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final selected = view.selectedSubscription;
    return LedgerSheet(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          IncomeExpenseSectionHead(
            eyebrow: 'Tekrarlayan kayıt analizi',
            title: 'Geçmiş kayıt ve artış özeti',
            subtitle: rangeSummary,
            trailing: Icon(Icons.repeat, color: palette.primary),
          ),
          const SizedBox(height: 16),
          if (view.subscriptions.isEmpty)
            const IncomeExpenseEmptyNote(
              title: 'Tekrarlayan kayıt yok',
              message: 'Düzenli gelir veya ödeme eklediğinde geçmiş kayıt tahmini burada görünür.',
            )
          else ...<Widget>[
            for (final analysis in view.subscriptions)
              _SubscriptionTile(
                analysis: analysis,
                isSelected: analysis.subscription.id == selected?.subscription.id,
                onTap: () => onSelect(analysis.subscription.id),
              ),
            if (selected != null) ...<Widget>[
              const SizedBox(height: 8),
              _SubscriptionDetail(analysis: selected),
            ],
          ],
        ],
      ),
    );
  }
}

class _SubscriptionTile extends StatelessWidget {
  const _SubscriptionTile({required this.analysis, required this.isSelected, required this.onTap});

  final SubscriptionAnalysis analysis;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final subscription = analysis.subscription;
    final amount = signedKurusText(
      Money.fromApi(subscription.amount),
      isIncome: subscription.isIncome,
    );
    final paid = signedKurusText(analysis.paidKurus, isIncome: subscription.isIncome);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: isSelected
            ? palette.primary.withValues(alpha: 0.1)
            : palette.card.withValues(alpha: 0.7),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(palette.radius + 4),
          side: BorderSide(
            color: isSelected ? palette.primary : palette.border.withValues(alpha: 0.7),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(subscription.name, style: textTheme.titleMedium),
                const SizedBox(height: 4),
                Text('Bugünkü tutar $amount / geçmişte eşleşen $paid', style: textTheme.bodySmall),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SubscriptionDetail extends StatelessWidget {
  const _SubscriptionDetail({required this.analysis});

  final SubscriptionAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final subscription = analysis.subscription;
    final history = analysis.history;
    final increase = analysis.latestIncreaseKurus;
    final monthly = signedKurusText(
      Money.fromApi(subscription.monthlyEquivalent),
      isIncome: subscription.isIncome,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.card.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(palette.radiusLarge),
        border: Border.all(color: palette.border.withValues(alpha: 0.7)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(subscription.name, style: textTheme.headlineSmall),
                      const SizedBox(height: 4),
                      Text(
                        '${subscription.recurrenceLabel} / aylık etki $monthly',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                IncomeExpenseStamp(subscription.isActive ? 'Aktif' : 'Pasif'),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: _StatTile(
                    label: 'Geçmiş toplam',
                    value: signedKurusText(analysis.paidKurus, isIncome: subscription.isIncome),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StatTile(label: 'Eşleşen kayıt', value: '${history.length}'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StatTile(
                    label: 'Son artış',
                    value: increase == null ? 'Yok' : Money.formatKurus(increase),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: history.isEmpty
                  ? const Center(
                      child: IncomeExpenseEmptyNote(
                        message: 'Bu tekrarlayan kayıt için geçmiş işlem eşleşmedi. Aynı kaynak veya benzer tutarla işlem eklediğinde grafik oluşur.',
                      ),
                    )
                  : RecurringHistoryChart(history: history),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(palette.radius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: textTheme.bodySmall),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(value, style: textTheme.titleLarge),
            ),
          ],
        ),
      ),
    );
  }
}
