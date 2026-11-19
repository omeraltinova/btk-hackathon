import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/format/datetime_tr.dart';
import '../../core/format/money.dart';
import '../../core/models/models.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';

/// Monthly income & expense flow trends and horizontal bar comparisons.
/// Mirrors `FlowBars` in `frontend/components/dashboard-client.tsx`.
class FlowBarsCard extends StatelessWidget {
  const FlowBarsCard({
    super.key,
    required this.summary,
  });

  final TransactionSummary? summary;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    final currentIncome = amountToKurus(summary?.income ?? '0');
    final currentExpense = amountToKurus(summary?.expense ?? '0');
    final previousIncome = amountToKurus(summary?.previousIncome ?? '0');
    final previousExpense = amountToKurus(summary?.previousExpense ?? '0');
    final maxAmount = math.max(
      math.max(currentIncome, currentExpense),
      math.max(previousIncome, math.max(previousExpense, 1)),
    );

    final bars = <(String, int, Color)>[
      ('Bu ay gider', currentExpense, palette.accent),
      ('Geçen ay gider', previousExpense, palette.accent.withValues(alpha: 0.45)),
      ('Bu ay gelir', currentIncome, palette.primary),
      ('Geçen ay gelir', previousIncome, palette.primary.withValues(alpha: 0.45)),
    ];

    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Ay karşılaştırması'),
          const SizedBox(height: 6),
          Text(
            'Gelir ve gider temposu',
            style: context.displayStyle(size: 22),
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final twoCols = constraints.maxWidth >= 460;
              final expenseTile = _TrendMetricTile(
                title: 'Gider eğilimi',
                amountKurus: currentExpense,
                changePercent: summary?.expenseChangePercent,
                increaseLabel: 'gider arttı',
                decreaseLabel: 'gider azaldı',
              );
              final incomeTile = _TrendMetricTile(
                title: 'Gelir eğilimi',
                amountKurus: currentIncome,
                changePercent: summary?.incomeChangePercent,
                increaseLabel: 'gelir arttı',
                decreaseLabel: 'gelir azaldı',
              );

              if (twoCols) {
                return Row(
                  children: [
                    Expanded(child: expenseTile),
                    const SizedBox(width: 12),
                    Expanded(child: incomeTile),
                  ],
                );
              }
              return Column(
                children: [
                  expenseTile,
                  const SizedBox(height: 10),
                  incomeTile,
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          for (final (label, value, color) in bars) ...[
            _HorizontalFlowRow(
              label: label,
              amountLabel: formatKurus(value),
              fraction: (value / maxAmount).clamp(0.0, 1.0),
              color: color,
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _TrendMetricTile extends StatelessWidget {
  const _TrendMetricTile({
    required this.title,
    required this.amountKurus,
    required this.changePercent,
    required this.increaseLabel,
    required this.decreaseLabel,
  });

  final String title;
  final int amountKurus;
  final String? changePercent;
  final String increaseLabel;
  final String decreaseLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border.withValues(alpha: 0.65)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: palette.mutedForeground,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatKurus(amountKurus),
              style: context.displayStyle(size: 24).copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 10),
          _TrendBadge(
            value: changePercent,
            increaseLabel: increaseLabel,
            decreaseLabel: decreaseLabel,
          ),
        ],
      ),
    );
  }
}

class _TrendBadge extends StatelessWidget {
  const _TrendBadge({
    required this.value,
    required this.increaseLabel,
    required this.decreaseLabel,
  });

  final String? value;
  final String increaseLabel;
  final String decreaseLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    final parsed = value == null ? null : double.tryParse(value!.replaceAll(',', '.'));

    if (parsed == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: palette.muted,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          'Geçen ay verisi yok',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
      );
    }

    if (parsed == 0) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: palette.secondary,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          'Geçen ayla aynı',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: palette.onSecondary,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }

    final isUp = parsed > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.border.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isUp ? Icons.north_east : Icons.south_east,
            size: 14,
            color: palette.foreground,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              '${formatPercentTR(value)} · ${isUp ? increaseLabel : decreaseLabel}',
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _HorizontalFlowRow extends StatelessWidget {
  const _HorizontalFlowRow({
    required this.label,
    required this.amountLabel,
    required this.fraction,
    required this.color,
  });

  final String label;
  final String amountLabel;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.mutedForeground,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              amountLabel,
              style: context.displayStyle(size: 14).copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Container(
          height: 10,
          decoration: BoxDecoration(
            color: palette.muted.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(999),
          ),
          clipBehavior: Clip.antiAlias,
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: fraction,
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Month-end spending projection and safe daily budget pace card.
/// Mirrors `MonthEndProjection` in `frontend/components/dashboard-client.tsx`.
class MonthEndProjectionCard extends StatelessWidget {
  const MonthEndProjectionCard({
    super.key,
    required this.summary,
  });

  final TransactionSummary? summary;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    final today = istanbulNow();
    final elapsedDays = math.max(today.day, 1);
    final daysInMonth = DateTime(today.year, today.month + 1, 0).day;
    final daysLeft = math.max(daysInMonth - elapsedDays, 0);

    final currentExpense = amountToKurus(summary?.expense ?? '0');
    final remainingBudget = amountToKurus(summary?.remainingBudget ?? '0');
    final budgetedMonth = amountToKurus(summary?.budgetedMonth ?? '0');
    final projectedExpense = ((currentExpense * daysInMonth) / elapsedDays).round();
    final safeDaily = daysLeft > 0 ? math.max(0, (remainingBudget / daysLeft).round()) : 0;

    final scale = math.max(math.max(projectedExpense, budgetedMonth), math.max(currentExpense, 1)) * 1.05;
    final actualFraction = (currentExpense / scale).clamp(0.0, 1.0);
    final projectedFraction = (projectedExpense / scale).clamp(0.0, 1.0);
    final budgetFraction = budgetedMonth > 0 ? (budgetedMonth / scale).clamp(0.0, 1.0) : null;
    final exceedsBudget = budgetedMonth > 0 && projectedExpense > budgetedMonth;

    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Ay sonu projeksiyonu'),
          const SizedBox(height: 6),
          Text('Bu ay sonu ne olur?', style: context.displayStyle(size: 22)),
          const SizedBox(height: 6),
          Text(
            'Bu kart kesin taahhüt değil; sadece bugüne kadarki harcama temposunu aya yayarak görünür kılar.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _ProjectionStatBox(
                  icon: Icons.calendar_today_outlined,
                  iconColor: palette.primary,
                  label: 'Mevcut hızla',
                  value: formatKurus(projectedExpense),
                  valueColor: palette.primary,
                  helper: 'ay sonu gider tahmini',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ProjectionStatBox(
                  icon: Icons.shield_outlined,
                  iconColor: palette.onAccent,
                  label: 'Güvenli günlük tempo',
                  value: formatKurus(safeDaily),
                  valueColor: palette.foreground,
                  helper: daysLeft > 0 ? '$daysLeft gün için yaklaşık üst sınır' : 'Ay bugün kapanıyor',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.background.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: palette.border.withValues(alpha: 0.7)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'BUGÜNE KADAR / PROJEKSİYON',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                        color: palette.mutedForeground,
                      ),
                    ),
                    Text(
                      'Gün $elapsedDays / $daysInMonth',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: palette.mutedForeground,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 20,
                  width: double.infinity,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: CustomPaint(
                      painter: _ProjectionBarPainter(
                        actualFraction: actualFraction,
                        projectedFraction: projectedFraction,
                        budgetFraction: budgetFraction,
                        trackColor: palette.muted.withValues(alpha: 0.5),
                        actualColor: palette.primary,
                        projectedColor: palette.primary.withValues(alpha: 0.42),
                        budgetMarkerColor: palette.accent,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  children: [
                    _LegendDotLabel(color: palette.primary, label: 'Bugüne kadar ${formatKurus(currentExpense)}'),
                    _LegendDotLabel(
                      color: palette.primary.withValues(alpha: 0.45),
                      label: 'Projeksiyon ${formatKurus(projectedExpense)}',
                    ),
                    if (budgetFraction != null)
                      _LegendDotLabel(color: palette.accent, label: 'Bütçe ${formatKurus(budgetedMonth)}'),
                  ],
                ),
                if (exceedsBudget) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Mevcut tempo aylık bütçeyi aşıyor.',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: palette.destructive,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProjectionStatBox extends StatelessWidget {
  const _ProjectionStatBox({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.valueColor,
    required this.helper,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final Color valueColor;
  final String helper;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.card.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: iconColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: palette.mutedForeground,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: context.displayStyle(size: 20, color: valueColor).copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            helper,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
          ),
        ],
      ),
    );
  }
}

class _ProjectionBarPainter extends CustomPainter {
  const _ProjectionBarPainter({
    required this.actualFraction,
    required this.projectedFraction,
    required this.budgetFraction,
    required this.trackColor,
    required this.actualColor,
    required this.projectedColor,
    required this.budgetMarkerColor,
  });

  final double actualFraction;
  final double projectedFraction;
  final double? budgetFraction;
  final Color trackColor;
  final Color actualColor;
  final Color projectedColor;
  final Color budgetMarkerColor;

  @override
  void paint(Canvas canvas, Size size) {
    final trackPaint = Paint()..color = trackColor;
    canvas.drawRect(Offset.zero & size, trackPaint);

    if (projectedFraction > actualFraction) {
      final left = size.width * actualFraction;
      final right = size.width * projectedFraction;
      final projPaint = Paint()..color = projectedColor;
      canvas.drawRect(Rect.fromLTRB(left, 0, right, size.height), projPaint);

      final stripePaint = Paint()
        ..color = actualColor.withValues(alpha: 0.55)
        ..strokeWidth = 2.5;
      for (var x = left - size.height; x < right; x += 9) {
        canvas.drawLine(
          Offset(math.max(left, x), size.height),
          Offset(math.min(right, x + size.height), 0),
          stripePaint,
        );
      }
    }

    if (actualFraction > 0) {
      final actualPaint = Paint()..color = actualColor;
      canvas.drawRect(Rect.fromLTRB(0, 0, size.width * actualFraction, size.height), actualPaint);
    }

    if (budgetFraction != null) {
      final x = size.width * budgetFraction!;
      final markerPaint = Paint()
        ..color = budgetMarkerColor
        ..strokeWidth = 2.5;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), markerPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ProjectionBarPainter oldDelegate) {
    return oldDelegate.actualFraction != actualFraction ||
        oldDelegate.projectedFraction != projectedFraction ||
        oldDelegate.budgetFraction != budgetFraction;
  }
}

class _LegendDotLabel extends StatelessWidget {
  const _LegendDotLabel({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
        ),
      ],
    );
  }
}
