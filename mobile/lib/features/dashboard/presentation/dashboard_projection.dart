import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/core/widgets/money_text.dart';
import 'package:cuzdan_kocu/features/dashboard/application/dashboard_calculations.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_common.dart';

/// Where this month is heading at the current pace. Approximate, not a commitment
/// (web: MonthEndProjection). Uses summary numbers only.
class DashboardMonthProjection extends StatelessWidget {
  const DashboardMonthProjection({super.key, required this.summary, required this.today});

  final TransactionSummary summary;

  /// Istanbul wall-clock "now"; passed in so the card is deterministic to read.
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final forecast = DashboardMonthForecast.from(summary, today);
    final budget = forecast.budgetedMonth;
    final scale =
        math.max(
          math.max(forecast.projectedExpense, budget),
          math.max(forecast.currentExpense, 1),
        ) *
        1.05;
    final actualFraction = clampFraction(forecast.currentExpense / scale);
    final projectedFraction = clampFraction(forecast.projectedExpense / scale);
    final budgetFraction = budget > 0 ? clampFraction(budget / scale) : null;
    final semanticsLabel = StringBuffer()
      ..write(
        'Bugüne kadar ${Money.formatKurus(forecast.currentExpense)}, projeksiyon ${Money.formatKurus(forecast.projectedExpense)}.',
      );
    if (budget > 0) semanticsLabel.write(' Bütçe ${Money.formatKurus(budget)}.');

    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const DashboardEyebrow('Ay sonu projeksiyonu'),
          const SizedBox(height: 6),
          Text('Bu ay sonu ne olur?', style: textTheme.headlineSmall),
          const SizedBox(height: 6),
          Text(
            'Bu kart kesin taahhüt değil; sadece bugüne kadarki harcama temposunu aya yayarak görünür kılar.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: _ForecastTile(
                  icon: Icons.calendar_month_outlined,
                  label: 'Mevcut hızla',
                  kurus: forecast.projectedExpense,
                  color: palette.primary,
                  detail: 'ay sonu gider tahmini',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ForecastTile(
                  label: 'Güvenli günlük tempo',
                  kurus: forecast.safeDaily,
                  color: palette.accentForeground,
                  detail: forecast.daysLeft > 0
                      ? '${forecast.daysLeft} gün için yaklaşık üst sınır'
                      : 'Ay bugün kapanıyor',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          DecoratedBox(
            decoration: BoxDecoration(
              color: palette.card.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(palette.radiusLarge),
              border: Border.all(color: palette.border.withValues(alpha: 0.7)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'Bugüne kadar / projeksiyon',
                          style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                        ),
                      ),
                      Text(
                        'Gün ${forecast.elapsedDays} / ${forecast.daysInMonth}',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Semantics(
                    label: semanticsLabel.toString(),
                    child: SizedBox(
                      height: 20,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: _ProjectionPainter(
                          actual: actualFraction,
                          projected: projectedFraction,
                          budget: budgetFraction,
                          track: palette.muted.withValues(alpha: 0.55),
                          fill: palette.primary,
                          stripeStrong: palette.primary.withValues(alpha: 0.55),
                          stripeSoft: palette.primary.withValues(alpha: 0.18),
                          tick: palette.accent,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: <Widget>[
                      _LegendItem(
                        swatch: _Dot(color: palette.primary),
                        text: 'Bugüne kadar ${Money.formatKurus(forecast.currentExpense)}',
                      ),
                      _LegendItem(
                        swatch: Container(
                          width: 12,
                          height: 10,
                          decoration: BoxDecoration(
                            color: palette.primary.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        text: 'Projeksiyon ${Money.formatKurus(forecast.projectedExpense)}',
                      ),
                      if (budget > 0)
                        _LegendItem(
                          swatch: Container(width: 2, height: 12, color: palette.accent),
                          text: 'Bütçe ${Money.formatKurus(budget)}',
                        ),
                    ],
                  ),
                  if (forecast.exceedsBudget) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      'Mevcut tempo aylık bütçeyi aşıyor.',
                      style: textTheme.labelMedium?.copyWith(color: palette.destructive),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ForecastTile extends StatelessWidget {
  const _ForecastTile({
    required this.label,
    required this.kurus,
    required this.color,
    required this.detail,
    this.icon,
  });

  final String label;
  final int kurus;
  final Color color;
  final String detail;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final iconData = icon;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.card.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(palette.radiusLarge),
        border: Border.all(color: palette.border.withValues(alpha: 0.7)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                if (iconData != null) ...<Widget>[
                  Icon(iconData, size: 16, color: palette.primary),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    label,
                    style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            MoneyText.kurus(
              kurus,
              style: textTheme.titleLarge?.copyWith(color: color),
              maxLines: 1,
            ),
            const SizedBox(height: 4),
            Text(detail, style: textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.swatch, required this.text});

  final Widget swatch;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        swatch,
        const SizedBox(width: 6),
        Text(text, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

/// Actual spend (solid), projected extra (striped) and the budget tick. Fractions are 0..1.
class _ProjectionPainter extends CustomPainter {
  const _ProjectionPainter({
    required this.actual,
    required this.projected,
    required this.budget,
    required this.track,
    required this.fill,
    required this.stripeStrong,
    required this.stripeSoft,
    required this.tick,
  });

  final double actual;
  final double projected;
  final double? budget;
  final Color track;
  final Color fill;
  final Color stripeStrong;
  final Color stripeSoft;
  final Color tick;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final pill = RRect.fromRectAndRadius(bounds, Radius.circular(size.height / 2));
    canvas
      ..save()
      ..clipRRect(pill)
      ..drawRect(bounds, Paint()..color = track);
    final actualRight = size.width * actual;
    canvas.drawRect(Rect.fromLTRB(0, 0, actualRight, size.height), Paint()..color = fill);
    final projectedRight = size.width * projected;
    if (projectedRight > actualRight) {
      final stripeArea = Rect.fromLTRB(actualRight, 0, projectedRight, size.height);
      canvas
        ..save()
        ..clipRect(stripeArea)
        ..drawRect(stripeArea, Paint()..color = stripeSoft);
      final stripe = Paint()
        ..color = stripeStrong
        ..strokeWidth = 4;
      for (var x = actualRight - size.height; x < projectedRight + size.height; x += 12) {
        canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), stripe);
      }
      canvas.restore();
    }
    canvas.restore();
    final budgetFraction = budget;
    if (budgetFraction != null) {
      final x = size.width * budgetFraction;
      canvas.drawRect(Rect.fromLTWH(x - 1, 0, 2, size.height), Paint()..color = tick);
    }
  }

  @override
  bool shouldRepaint(_ProjectionPainter oldDelegate) =>
      oldDelegate.actual != actual ||
      oldDelegate.projected != projected ||
      oldDelegate.budget != budget ||
      oldDelegate.fill != fill ||
      oldDelegate.track != track ||
      oldDelegate.tick != tick;
}
