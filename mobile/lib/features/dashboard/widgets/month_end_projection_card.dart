import 'dart:math' as math;

import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/models/finance_models.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Month-end spending projection band matching `MonthEndProjection` in `dashboard-client.tsx`.
class MonthEndProjectionCard extends StatelessWidget {
  const MonthEndProjectionCard({super.key, required this.summary});

  final TransactionSummary? summary;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final today = istanbulNow();
    final elapsedDays = math.max(today.day, 1);
    final daysInMonth = DateTime.utc(today.year, today.month + 1, 0).day;
    final daysLeft = math.max(daysInMonth - elapsedDays, 0);

    final currentExpense = amountToKurus(summary?.expense ?? '0');
    final budgetedMonth = amountToKurus(summary?.budgetedMonth ?? '0');
    final remainingBudget = amountToKurus(summary?.remainingBudget ?? '0');

    final projectedExpense = ((currentExpense * daysInMonth) / elapsedDays)
        .round();
    final safeDaily = daysLeft > 0
        ? math.max(0, (remainingBudget / daysLeft).round())
        : 0;

    final scale =
        math.max(
          math.max(projectedExpense, budgetedMonth),
          math.max(currentExpense, 1),
        ) *
        1.05;
    final actualFraction = (currentExpense / scale).clamp(0.0, 1.0);
    final projectedFraction = (projectedExpense / scale).clamp(0.0, 1.0);
    final budgetFraction = budgetedMonth > 0
        ? (budgetedMonth / scale).clamp(0.0, 1.0)
        : null;
    final overBudget = budgetedMonth > 0 && projectedExpense > budgetedMonth;

    return LedgerCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'AY SONU PROJEKSİYONU',
            style: Theme.of(context).textTheme.labelSmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Bu ay sonu ne olur?',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          Text(
            'Bu kart kesin taahhüt değil; sadece bugüne kadarki harcama temposunu aya yayarak görünür kılar.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.muted.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: c.border.withValues(alpha: 0.7)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Icon(
                            LucideIcons.calendarDays,
                            size: 14,
                            color: c.primary,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              'Mevcut hızla',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      MoneyText(
                        formatKurus(projectedExpense),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: overBudget ? c.destructive : c.foreground,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'ay sonu gider tahmini',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.muted.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: c.border.withValues(alpha: 0.7)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Güvenli günlük tempo',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 6),
                      MoneyText(
                        formatKurus(safeDaily),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: c.primary,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        daysLeft > 0
                            ? '$daysLeft gün için yaklaşık üst sınır'
                            : 'Ay bugün kapanıyor',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                'Bugüne kadar / projeksiyon',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                'Gün $elapsedDays / $daysInMonth',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return SizedBox(
                height: 16,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    Container(
                      height: 14,
                      decoration: BoxDecoration(
                        color: c.muted,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    // Projected extra band
                    Container(
                      height: 14,
                      width: width * projectedFraction,
                      decoration: BoxDecoration(
                        color: (overBudget ? c.destructive : c.primary)
                            .withValues(alpha: 0.30),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    // Actual spent solid band
                    Container(
                      height: 14,
                      width: width * actualFraction,
                      decoration: BoxDecoration(
                        color: c.primary,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    if (budgetFraction != null)
                      Positioned(
                        left: (width * budgetFraction - 1.5).clamp(
                          0.0,
                          width - 3,
                        ),
                        top: -2,
                        bottom: 0,
                        child: Tooltip(
                          message:
                              'Bütçe sınırı: ${formatKurus(budgetedMonth)}',
                          child: Container(
                            width: 3,
                            decoration: BoxDecoration(
                              color: c.accentForeground,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: <Widget>[
              _LegendDot(
                color: c.primary,
                label: 'Bugüne kadar ${formatKurus(currentExpense)}',
              ),
              _LegendDot(
                color: (overBudget ? c.destructive : c.primary).withValues(
                  alpha: 0.4,
                ),
                label: 'Projeksiyon ${formatKurus(projectedExpense)}',
              ),
              if (budgetedMonth > 0)
                _LegendDot(
                  color: c.accentForeground,
                  label: 'Bütçe ${formatKurus(budgetedMonth)}',
                ),
            ],
          ),
          if (overBudget) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              'Mevcut tempo aylık bütçeyi aşıyor.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: c.destructive, fontWeight: FontWeight.w700),
            ),
          ],
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12),
        ),
      ],
    );
  }
}
