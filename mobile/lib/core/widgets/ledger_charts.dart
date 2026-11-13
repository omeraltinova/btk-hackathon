import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../format/tl_format.dart';
import '../theme/app_palette.dart';

/// Lightweight ledger-styled charts — the Flutter counterpart of the Recharts
/// surfaces in the web client. Data stays decimal-string-safe: values arrive
/// as API strings (or chat chart point `value` numbers) and are only used for
/// proportions; labels keep the backend's formatted text.

/// Distinct, ledger-friendly category colors. The web generates extra OKLCH
/// fallbacks past a short static list; we ship a wider fixed palette so colors
/// never repeat within a chart.
List<Color> chartPalette(AppPalette palette) => [
      palette.primary,
      palette.accent,
      palette.ring,
      palette.isDark ? const Color(0xFFD6A04B) : const Color(0xFF8F6B1F),
      palette.isDark ? const Color(0xFF7FB5A8) : const Color(0xFF3F7E6B),
      palette.isDark ? const Color(0xFFC98BB0) : const Color(0xFF9A5578),
      palette.isDark ? const Color(0xFF9E9BD9) : const Color(0xFF5E5AA8),
      palette.isDark ? const Color(0xFFBB8D6F) : const Color(0xFF8A5B3C),
      palette.mutedForeground,
      palette.secondaryForeground,
    ];

class ChartDatum {
  const ChartDatum({
    required this.label,
    required this.value,
    this.valueText,
    this.series,
  });

  final String label;
  final double value;
  final String? valueText;
  final String? series;
}

// ---------------------------------------------------------------------------
// Donut pie chart with legend
// ---------------------------------------------------------------------------

class LedgerPieChart extends StatelessWidget {
  const LedgerPieChart({
    super.key,
    required this.data,
    this.size = 150,
    this.strokeWidth = 26,
    this.centerLabel,
    this.centerValue,
  });

  final List<ChartDatum> data;
  final double size;
  final double strokeWidth;
  final String? centerLabel;
  final String? centerValue;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final colors = chartPalette(palette);
    final total = data.fold<double>(0, (sum, d) => sum + d.value.abs());
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _PiePainter(
              data: data,
              colors: colors,
              total: total,
              strokeWidth: strokeWidth,
              trackColor: palette.muted,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (centerValue != null)
                    Text(
                      centerValue!,
                      style: const TextStyle(
                        fontFamily: 'Afacad',
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  if (centerLabel != null)
                    Text(
                      centerLabel!,
                      style: TextStyle(
                        fontSize: 11,
                        color: palette.mutedForeground,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, d) in data.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: colors[i % colors.length],
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          d.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        d.valueText ?? '',
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.mutedForeground,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PiePainter extends CustomPainter {
  const _PiePainter({
    required this.data,
    required this.colors,
    required this.total,
    required this.strokeWidth,
    required this.trackColor,
  });

  final List<ChartDatum> data;
  final List<Color> colors;
  final double total;
  final double strokeWidth;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, track);
    if (total <= 0) return;

    var start = -math.pi / 2;
    for (final (i, d) in data.indexed) {
      final sweep = (d.value.abs() / total) * math.pi * 2;
      final paint = Paint()
        ..color = colors[i % colors.length]
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, start + 0.015, math.max(0, sweep - 0.03), false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_PiePainter oldDelegate) =>
      oldDelegate.data != data || oldDelegate.total != total;
}

// ---------------------------------------------------------------------------
// Horizontal bar list (category totals, member breakdowns)
// ---------------------------------------------------------------------------

class LedgerBarList extends StatelessWidget {
  const LedgerBarList({
    super.key,
    required this.data,
    this.maxItems,
    this.barHeight = 10,
    this.valueOnRight = true,
  });

  final List<ChartDatum> data;
  final int? maxItems;
  final double barHeight;
  final bool valueOnRight;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final colors = chartPalette(palette);
    final items = maxItems != null ? data.take(maxItems!).toList() : data;
    final maxValue = items.fold<double>(
      0,
      (m, d) => math.max(m, d.value.abs()),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, d) in items.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        d.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (valueOnRight)
                      Text(
                        d.valueText ?? '',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: palette.mutedForeground,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final fraction =
                        maxValue <= 0 ? 0.0 : (d.value.abs() / maxValue);
                    return Stack(
                      children: [
                        Container(
                          height: barHeight,
                          decoration: BoxDecoration(
                            color: palette.muted.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(barHeight / 2),
                          ),
                        ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 450),
                          curve: Curves.easeOutCubic,
                          height: barHeight,
                          width: math.max(
                            barHeight,
                            constraints.maxWidth * fraction.clamp(0.0, 1.0),
                          ),
                          decoration: BoxDecoration(
                            color: colors[i % colors.length],
                            borderRadius: BorderRadius.circular(barHeight / 2),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Vertical bar / monthly grouped chart (chat `bar` and `monthly` specs)
// ---------------------------------------------------------------------------

class LedgerColumnChart extends StatelessWidget {
  const LedgerColumnChart({
    super.key,
    required this.data,
    this.height = 170,
    this.grouped = false,
  });

  /// For [grouped] (monthly spec): each datum carries [series]; labels are
  /// month keys. Otherwise simple labeled columns.
  final List<ChartDatum> data;
  final double height;
  final bool grouped;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final colors = chartPalette(palette);
    final maxValue =
        data.fold<double>(0, (m, d) => math.max(m, d.value.abs()));

    if (!grouped) {
      return SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (i, d) in data.indexed)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (d.valueText != null)
                        Text(
                          d.valueText!,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: palette.mutedForeground,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      const SizedBox(height: 3),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 450),
                        curve: Curves.easeOutCubic,
                        height: maxValue <= 0
                            ? 2
                            : math.max(
                                3,
                                (height - 46) *
                                    (d.value.abs() / maxValue).clamp(0.0, 1.0),
                              ),
                        decoration: BoxDecoration(
                          color: colors[i % colors.length],
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(5),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        d.label,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: palette.mutedForeground,
                          height: 1.15,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    }

    // Grouped monthly series: group points by label (month), one column per
    // series inside each group.
    final groups = <String, List<ChartDatum>>{};
    for (final d in data) {
      groups.putIfAbsent(d.label, () => []).add(d);
    }
    final seriesNames = data.map((d) => d.series ?? '').toSet().toList();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final entry in groups.entries)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (final d in entry.value)
                              Expanded(
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 1.5),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 450),
                                    curve: Curves.easeOutCubic,
                                    height: maxValue <= 0
                                        ? 2
                                        : math.max(
                                            3,
                                            (height - 52) *
                                                (d.value.abs() / maxValue)
                                                    .clamp(0.0, 1.0),
                                          ),
                                    decoration: BoxDecoration(
                                      color: colors[
                                          seriesNames.indexOf(d.series ?? '') %
                                              colors.length],
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(4),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          entry.key,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            color: palette.mutedForeground,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (seriesNames.length > 1) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            children: [
              for (final (i, name) in seriesNames.indexed)
                if (name.isNotEmpty)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: colors[i % colors.length],
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        name,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: palette.mutedForeground,
                        ),
                      ),
                    ],
                  ),
            ],
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Progress bar (envelopes, goals)
// ---------------------------------------------------------------------------

class LedgerProgressBar extends StatelessWidget {
  const LedgerProgressBar({
    super.key,
    required this.fraction,
    this.color,
    this.height = 9,
    this.trackColor,
  });

  /// 0..1 (values >1 clamp for display).
  final double fraction;
  final Color? color;
  final double height;
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final effective = color ?? palette.primary;
    return LayoutBuilder(
      builder: (context, constraints) => Stack(
        children: [
          Container(
            height: height,
            decoration: BoxDecoration(
              color: trackColor ?? palette.muted.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(height / 2),
            ),
          ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOutCubic,
            height: height,
            width: math.max(
              fraction > 0 ? height : 0,
              constraints.maxWidth * fraction.clamp(0.0, 1.0),
            ),
            decoration: BoxDecoration(
              color: effective,
              borderRadius: BorderRadius.circular(height / 2),
            ),
          ),
        ],
      ),
    );
  }
}

/// Parse a chat `chart` spec (from `visualize_spending`/`visualize_saving_goals`
/// tool results) into [ChartDatum] lists. Returns null when the shape is off.
class ChatChartSpec {
  const ChatChartSpec({
    required this.type,
    required this.title,
    this.subtitle,
    required this.points,
  });

  final String type; // bar | pie | monthly
  final String title;
  final String? subtitle;
  final List<ChartDatum> points;

  static ChatChartSpec? tryParse(Map<String, dynamic>? chart) {
    if (chart == null) return null;
    final type = chart['type'] as String?;
    final rawData = chart['data'];
    if (type == null || rawData is! List) return null;
    final points = rawData
        .map((e) {
          if (e is! Map) return null;
          final label = e['label'];
          final value = e['value'];
          final formatted = e['value_formatted'];
          final series = e['series'];
          final numeric =
              value is num ? value.toDouble() : double.tryParse('$value');
          if (label == null || numeric == null) return null;
          return ChartDatum(
            label: '$label',
            value: numeric,
            valueText: formatted is String ? formatted : formatAmount('$value'),
            series: series is String ? series : null,
          );
        })
        .nonNulls
        .toList();
    if (points.isEmpty) return null;
    return ChatChartSpec(
      type: type,
      title: chart['title'] as String? ?? '',
      subtitle: chart['subtitle'] as String?,
      points: points,
    );
  }

  Widget build(BuildContext context) {
    return switch (type) {
      'pie' => LedgerPieChart(
          data: points,
          centerLabel: subtitle,
        ),
      'monthly' => LedgerColumnChart(data: points, grouped: true),
      _ => points.length > 7
          ? LedgerBarList(data: points)
          : LedgerColumnChart(data: points),
    };
  }
}
