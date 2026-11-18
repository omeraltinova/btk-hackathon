// Interactive household-ledger charts:
// - `LedgerDonutChart` (touch-selectable slices + center callout + legend)
// - `LedgerHorizontalBars` (category & member comparisons)
// - `LedgerGroupedBarChart` (6-month income vs expense vertical bars)
// - `ChatChartCard` (`bar`, `pie`, and multi-series `monthly` specs in chat)

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/models.dart';

class LedgerSliceData {
  const LedgerSliceData({
    required this.label,
    required this.value,
    required this.formattedAmount,
    required this.formattedShare,
    this.color,
  });

  final String label;
  final double value;
  final String formattedAmount;
  final String formattedShare;
  final Color? color;
}

class LedgerDonutChart extends StatefulWidget {
  const LedgerDonutChart({
    super.key,
    required this.slices,
    this.centerLabel = 'Seçili dilim',
    this.size = 196,
  });

  final List<LedgerSliceData> slices;
  final String centerLabel;
  final double size;

  @override
  State<LedgerDonutChart> createState() => _LedgerDonutChartState();
}

class _LedgerDonutChartState extends State<LedgerDonutChart> {
  int _selectedIndex = 0;

  void _handleCanvasTap(Offset localPosition, Size size) {
    if (widget.slices.isEmpty) return;
    final center = Offset(size.width / 2, size.height / 2);
    final vector = localPosition - center;
    final radius = math.min(size.width, size.height) / 2;
    if (vector.distance < radius * 0.36 || vector.distance > radius * 1.08) {
      return;
    }

    var angle = math.atan2(vector.dy, vector.dx) + math.pi / 2;
    if (angle < 0) angle += math.pi * 2;

    final total = widget.slices.fold<double>(
      0,
      (double s, LedgerSliceData item) => s + math.max(0, item.value),
    );
    if (total <= 0) return;

    var cursor = 0.0;
    for (var i = 0; i < widget.slices.length; i++) {
      final sweep = (math.max(0, widget.slices[i].value) / total) * math.pi * 2;
      if (angle >= cursor && angle <= cursor + sweep) {
        setState(() => _selectedIndex = i);
        return;
      }
      cursor += sweep;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final nonZero = widget.slices
        .where((LedgerSliceData s) => s.value > 0)
        .toList();
    if (nonZero.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          'Grafik çizmek için bu dönemde harcama verisi bulunmuyor.',
          style: TextStyle(fontSize: 13.5, color: tokens.mutedForeground),
        ),
      );
    }

    final safeIdx = _selectedIndex.clamp(0, nonZero.length - 1);
    final active = nonZero[safeIdx];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Center(
          child: GestureDetector(
            onTapDown: (TapDownDetails d) =>
                _handleCanvasTap(d.localPosition, Size.square(widget.size)),
            child: SizedBox(
              width: widget.size,
              height: widget.size,
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  CustomPaint(
                    size: Size.square(widget.size),
                    painter: _DonutPainter(
                      slices: nonZero,
                      selectedIndex: safeIdx,
                      tokens: tokens,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(widget.size * 0.25),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          active.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: tokens.mutedForeground,
                          ),
                        ),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            active.formattedAmount,
                            style: context.displayStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              tabular: true,
                            ),
                          ),
                        ),
                        Text(
                          active.formattedShare,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: tokens.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Column(
          children: List<Widget>.generate(nonZero.length, (int i) {
            final item = nonZero[i];
            final color = item.color ?? tokens.chartColor(i);
            final selected = i == safeIdx;
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(() => _selectedIndex = i),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? color.withValues(alpha: 0.14)
                        : tokens.muted.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected
                          ? color.withValues(alpha: 0.65)
                          : tokens.border.withValues(alpha: 0.65),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          item.label,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: selected
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        item.formattedAmount,
                        style: context.displayStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          tabular: true,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        item.formattedShare,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: tokens.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({
    required this.slices,
    required this.selectedIndex,
    required this.tokens,
  });

  final List<LedgerSliceData> slices;
  final int selectedIndex;
  final LedgerTokens tokens;

  @override
  void paint(Canvas canvas, Size size) {
    final total = slices.fold<double>(
      0,
      (double sum, LedgerSliceData s) => sum + math.max(0, s.value),
    );
    if (total <= 0) return;

    final center = Offset(size.width / 2, size.height / 2);
    final baseStroke = size.width * 0.145;
    final baseRadius = (size.width - baseStroke) / 2 - 6;

    var startAngle = -math.pi / 2;
    const gap = 0.025;

    for (var i = 0; i < slices.length; i++) {
      final fraction = math.max(0, slices[i].value) / total;
      final rawSweep = fraction * math.pi * 2;
      final sweep = slices.length > 1
          ? math.max(0.01, rawSweep - gap)
          : rawSweep;
      final selected = i == selectedIndex;
      final color = slices[i].color ?? tokens.chartColor(i);

      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? baseStroke + 5 : baseStroke
        ..strokeCap = StrokeCap.butt;

      final rect = Rect.fromCircle(
        center: center,
        radius: selected ? baseRadius + 2 : baseRadius,
      );
      canvas.drawArc(rect, startAngle, sweep, false, paint);
      startAngle += rawSweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) {
    return oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.slices != slices ||
        oldDelegate.tokens != tokens;
  }
}

class LedgerGroupedMonthPoint {
  const LedgerGroupedMonthPoint({
    required this.monthLabel,
    required this.incomeKurus,
    required this.expenseKurus,
  });

  final String monthLabel;
  final int incomeKurus;
  final int expenseKurus;
}

/// Interactive 6-month Income vs Expense grouped vertical bar chart.
class LedgerGroupedBarChart extends StatefulWidget {
  const LedgerGroupedBarChart({super.key, required this.points});

  final List<LedgerGroupedMonthPoint> points;

  @override
  State<LedgerGroupedBarChart> createState() => _LedgerGroupedBarChartState();
}

class _LedgerGroupedBarChartState extends State<LedgerGroupedBarChart> {
  int _selected = 0;

  @override
  void initState() {
    super.initState();
    if (widget.points.isNotEmpty) {
      _selected = widget.points.length - 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    if (widget.points.isEmpty) {
      return Text(
        'Aylık dağılım için kayıt bulunmuyor.',
        style: TextStyle(fontSize: 13.5, color: tokens.mutedForeground),
      );
    }

    final safeIdx = _selected.clamp(0, widget.points.length - 1);
    final active = widget.points[safeIdx];
    final maxKurus = widget.points.fold<int>(
      1,
      (int m, LedgerGroupedMonthPoint p) =>
          math.max(m, math.max(p.incomeKurus, p.expenseKurus)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: tokens.muted.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: tokens.border.withValues(alpha: 0.7)),
          ),
          child: Wrap(
            spacing: 14,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                active.monthLabel,
                style: context.displayStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                'Gelir: ${formatKurus(active.incomeKurus)}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: tokens.primary,
                ),
              ),
              Text(
                'Gider: ${formatKurus(active.expenseKurus)}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: tokens.destructive,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 156,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List<Widget>.generate(widget.points.length, (int i) {
              final point = widget.points[i];
              final isSelected = i == safeIdx;
              final incFrac = (point.incomeKurus / maxKurus).clamp(0.0, 1.0);
              final expFrac = (point.expenseKurus / maxKurus).clamp(0.0, 1.0);

              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _selected = i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: <Widget>[
                                _VerticalBar(
                                  heightFraction: incFrac,
                                  color: tokens.primary,
                                  highlighted: isSelected,
                                ),
                                const SizedBox(width: 4),
                                _VerticalBar(
                                  heightFraction: expFrac,
                                  color: tokens.accent,
                                  highlighted: isSelected,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          point.monthLabel.split(' ').first,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isSelected
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: isSelected
                                ? tokens.foreground
                                : tokens.mutedForeground,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }
}

class _VerticalBar extends StatelessWidget {
  const _VerticalBar({
    required this.heightFraction,
    required this.color,
    required this.highlighted,
  });

  final double heightFraction;
  final Color color;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final safeFrac = heightFraction <= 0
        ? 0.03
        : math.max(0.06, heightFraction);
    return FractionallySizedBox(
      heightFactor: safeFrac,
      alignment: Alignment.bottomCenter,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: highlighted ? 13 : 10,
        decoration: BoxDecoration(
          color: highlighted ? color : color.withValues(alpha: 0.72),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
        ),
      ),
    );
  }
}

/// Renders inline `ChatChartSpec` (`bar`, `pie`, and multi-series `monthly`)
/// emitted by `visualize_spending` and `visualize_saving_goals` tools.
class ChatChartCard extends StatelessWidget {
  const ChatChartCard({super.key, required this.spec});

  final ChatChartSpec spec;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tokens.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: tokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            spec.title,
            style: context.displayStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (spec.subtitle != null && spec.subtitle!.isNotEmpty) ...<Widget>[
            const SizedBox(height: 3),
            Text(
              spec.subtitle!,
              style: TextStyle(fontSize: 12.5, color: tokens.mutedForeground),
            ),
          ],
          const SizedBox(height: 12),
          switch (spec.type) {
            ChatChartType.pie => _buildPie(tokens),
            ChatChartType.monthly => _buildMonthly(context, tokens),
            ChatChartType.bar => _buildBar(context, tokens),
          },
        ],
      ),
    );
  }

  Widget _buildPie(LedgerTokens tokens) {
    final total = spec.data.fold<double>(
      0,
      (double s, ChatChartPoint p) => s + math.max(0, p.value),
    );
    final slices = <LedgerSliceData>[];
    for (var i = 0; i < spec.data.length; i++) {
      final point = spec.data[i];
      final pct = total > 0 ? (point.value / total) * 100 : 0.0;
      slices.add(
        LedgerSliceData(
          label: point.label,
          value: point.value,
          formattedAmount: point.valueFormatted,
          formattedShare: formatPlainPercentTR(pct.toStringAsFixed(1)),
          color: tokens.chartColor(i),
        ),
      );
    }
    return LedgerDonutChart(slices: slices, size: 172);
  }

  Widget _buildBar(BuildContext context, LedgerTokens tokens) {
    final maxVal = spec.data.fold<double>(
      1,
      (double m, ChatChartPoint p) => math.max(m, p.value),
    );
    return Column(
      children: List<Widget>.generate(spec.data.length, (int i) {
        final item = spec.data[i];
        final frac = (item.value / maxVal).clamp(0.03, 1.0);
        final color = tokens.chartColor(i);
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      item.label,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    item.valueFormatted,
                    style: context.displayStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      tabular: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: frac,
                  minHeight: 8,
                  backgroundColor: tokens.muted,
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildMonthly(BuildContext context, LedgerTokens tokens) {
    // Group by `label` (month) with optional `series` breakdown.
    final monthOrder = <String>[];
    final byMonth = <String, List<ChatChartPoint>>{};
    final seriesNames = <String>[];

    for (final p in spec.data) {
      if (!byMonth.containsKey(p.label)) {
        monthOrder.add(p.label);
        byMonth[p.label] = <ChatChartPoint>[];
      }
      byMonth[p.label]!.add(p);
      final sName = p.series ?? (spec.valueLabel ?? 'Tutar');
      if (!seriesNames.contains(sName)) {
        seriesNames.add(sName);
      }
    }

    final maxVal = spec.data.fold<double>(
      1,
      (double m, ChatChartPoint p) => math.max(m, p.value),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (seriesNames.length > 1) ...<Widget>[
          Wrap(
            spacing: 10,
            runSpacing: 6,
            children: List<Widget>.generate(seriesNames.length, (int idx) {
              final c = tokens.chartColor(idx);
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    seriesNames[idx],
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: tokens.mutedForeground,
                    ),
                  ),
                ],
              );
            }),
          ),
          const SizedBox(height: 10),
        ],
        ...monthOrder.map((String month) {
          final entries = byMonth[month]!;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: tokens.muted.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    month,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...entries.map((ChatChartPoint entry) {
                    final sName = entry.series ?? (spec.valueLabel ?? 'Tutar');
                    final sIdx = math.max(0, seriesNames.indexOf(sName));
                    final frac = (entry.value / maxVal).clamp(0.03, 1.0);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Text(
                                sName,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: tokens.mutedForeground,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                entry.valueFormatted,
                                style: context.displayStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  tabular: true,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: frac,
                              minHeight: 6,
                              backgroundColor: tokens.background,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                tokens.chartColor(sIdx),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
