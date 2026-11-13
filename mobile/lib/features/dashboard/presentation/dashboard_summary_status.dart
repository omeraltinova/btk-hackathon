import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/core/widgets/money_text.dart';
import 'package:cuzdan_kocu/features/dashboard/application/dashboard_calculations.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_common.dart';

/// Income and expense this month against last month, with change pills and the net
/// balance (web: SummaryStatus).
class DashboardSummaryStatus extends StatelessWidget {
  const DashboardSummaryStatus({super.key, required this.summary});

  final TransactionSummary summary;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final income = Money.fromApi(summary.income);
    final expense = Money.fromApi(summary.expense);
    final previousIncome = Money.fromApi(summary.previousIncome);
    final previousExpense = Money.fromApi(summary.previousExpense);
    final balance = Money.fromApi(summary.balance);
    final maxAmount = math.max(
      math.max(income, expense),
      math.max(math.max(previousIncome, previousExpense), 1),
    );
    final bars = <(String, int, Color)>[
      ('Bu ay gelir', income, palette.primary),
      ('Bu ay gider', expense, palette.accent),
      ('Geçen ay gelir', previousIncome, palette.primary.withValues(alpha: 0.45)),
      ('Geçen ay gider', previousExpense, palette.accent.withValues(alpha: 0.45)),
    ];

    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const DashboardEyebrow('Aylık durum penceresi'),
                    const SizedBox(height: 6),
                    Text('Gelir ve gider akışı', style: textTheme.headlineSmall),
                  ],
                ),
              ),
              const DashboardStamp('Canlı özet'),
            ],
          ),
          const SizedBox(height: 18),
          _FlowTile(
            label: 'Gider eğilimi',
            amount: summary.expense,
            change: summary.expenseChangePercent,
            increaseLabel: 'gider arttı',
            decreaseLabel: 'gider azaldı',
          ),
          const SizedBox(height: 10),
          _FlowTile(
            label: 'Gelir eğilimi',
            amount: summary.income,
            change: summary.incomeChangePercent,
            increaseLabel: 'gelir arttı',
            decreaseLabel: 'gelir azaldı',
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Text('Net', style: textTheme.labelMedium?.copyWith(color: palette.mutedForeground)),
              const Spacer(),
              MoneyText.kurus(
                balance,
                style: textTheme.titleMedium?.copyWith(
                  color: balance >= 0 ? palette.income : palette.expense,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          for (final (label, value, color) in bars) ...<Widget>[
            _BarRow(label: label, kurus: value, fraction: value / maxAmount, color: color),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _FlowTile extends StatelessWidget {
  const _FlowTile({
    required this.label,
    required this.amount,
    required this.change,
    required this.increaseLabel,
    required this.decreaseLabel,
  });

  final String label;
  final String amount;
  final String? change;
  final String increaseLabel;
  final String decreaseLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(palette.radiusLarge),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: textTheme.labelMedium?.copyWith(color: palette.mutedForeground)),
            const SizedBox(height: 8),
            MoneyText.api(amount, style: textTheme.headlineSmall, maxLines: 1),
            const SizedBox(height: 10),
            _TrendChip(
              change: change,
              increaseLabel: increaseLabel,
              decreaseLabel: decreaseLabel,
            ),
          ],
        ),
      ),
    );
  }
}

class _TrendChip extends StatelessWidget {
  const _TrendChip({
    required this.change,
    required this.increaseLabel,
    required this.decreaseLabel,
  });

  final String? change;
  final String increaseLabel;
  final String decreaseLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final value = dashboardParsePercent(change);
    if (value == null) {
      return DashboardPill(
        label: Money.formatPercent(change),
        background: palette.muted,
        foreground: palette.foreground,
      );
    }
    if (value == 0) {
      return DashboardPill(
        label: 'Geçen ayla aynı',
        background: palette.secondary,
        foreground: palette.secondaryForeground,
      );
    }
    final rising = value > 0;
    return DashboardPill(
      label: '${Money.formatPercent(change)} · ${rising ? increaseLabel : decreaseLabel}',
      background: palette.card,
      foreground: palette.foreground,
      border: palette.border,
      icon: rising ? Icons.north_east : Icons.south_east,
    );
  }
}

class _BarRow extends StatelessWidget {
  const _BarRow({
    required this.label,
    required this.kurus,
    required this.fraction,
    required this.color,
  });

  final String label;
  final int kurus;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: textTheme.labelMedium?.copyWith(color: context.palette.mutedForeground),
              ),
            ),
            MoneyText.kurus(kurus, style: textTheme.titleSmall),
          ],
        ),
        const SizedBox(height: 6),
        DashboardTrack(fraction: fraction, color: color, height: 12),
      ],
    );
  }
}
