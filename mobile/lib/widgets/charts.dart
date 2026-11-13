import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/format/tl_format.dart';
import '../core/theme/app_palette.dart';

class ChartSlice {
  const ChartSlice({
    required this.label,
    required this.value,
    required this.formatted,
    this.series,
  });

  final String label;
  final double value;
  final String formatted;
  final String? series;
}

List<Color> chartPalette(AppPalette palette) => <Color>[
  palette.primary,
  palette.accent,
  const Color(0xFF3E8E8A),
  const Color(0xFFC25B4E),
  const Color(0xFF6C6BB3),
  const Color(0xFFB07A2E),
  const Color(0xFF4F8F5B),
  const Color(0xFFA85C8A),
  const Color(0xFF5B7FA8),
  const Color(0xFF9A7B4F),
  const Color(0xFF7A9A4F),
  const Color(0xFFB35C6A),
];

/// Interactive donut chart with a receipt-style legend.
class DonutChart extends StatefulWidget {
  const DonutChart({
    super.key,
    required this.slices,
    this.centerLabel,
    this.centerValue,
    this.height = 190,
    this.showLegend = true,
  });

  final List<ChartSlice> slices;
  final String? centerLabel;
  final String? centerValue;
  final double height;
  final bool showLegend;

  @override
  State<DonutChart> createState() => _DonutChartState();
}

class _DonutChartState extends State<DonutChart> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final colors = chartPalette(palette);
    final total = widget.slices.fold<double>(
      0,
      (sum, slice) => sum + slice.value,
    );
    if (widget.slices.isEmpty || total <= 0) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Text(
          'Pasta için gider bekleniyor',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }
    final selected = _selected != null && _selected! < widget.slices.length
        ? widget.slices[_selected!]
        : null;
    return Column(
      children: [
        SizedBox(
          height: widget.height,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return GestureDetector(
                onTapDown: (details) {
                  final size = constraints.biggest;
                  final center = Offset(size.width / 2, size.height / 2);
                  final vector = details.localPosition - center;
                  final radius = math.sqrt(
                    vector.dx * vector.dx + vector.dy * vector.dy,
                  );
                  if (radius < size.shortestSide * 0.18 ||
                      radius > size.shortestSide * 0.5) {
                    setState(() => _selected = null);
                    return;
                  }
                  var angle = math.atan2(vector.dy, vector.dx) + math.pi / 2;
                  if (angle < 0) angle += math.pi * 2;
                  var cursor = 0.0;
                  for (var i = 0; i < widget.slices.length; i++) {
                    final sweep = widget.slices[i].value / total * math.pi * 2;
                    if (angle >= cursor && angle < cursor + sweep) {
                      setState(() => _selected = _selected == i ? null : i);
                      return;
                    }
                    cursor += sweep;
                  }
                },
                child: CustomPaint(
                  painter: _DonutPainter(
                    slices: widget.slices,
                    colors: colors,
                    selectedIndex: _selected,
                    trackColor: palette.muted,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          selected?.label ?? widget.centerLabel ?? 'Toplam',
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: palette.mutedForeground),
                        ),
                        const SizedBox(height: 3),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 46),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              selected?.formatted ??
                                  widget.centerValue ??
                                  TlFormat.moneyFromKurus(
                                    (total * 100).round(),
                                  ),
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontSize: 19),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (widget.showLegend) ...[
          const SizedBox(height: 8),
          ...widget.slices.asMap().entries.map((entry) {
            final index = entry.key;
            final slice = entry.value;
            final percent = total <= 0 ? 0.0 : slice.value / total * 100;
            final isSelected = _selected == index;
            return InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () =>
                  setState(() => _selected = _selected == index ? null : index),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                color: isSelected
                    ? palette.muted.withValues(alpha: 0.6)
                    : Colors.transparent,
                child: Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: colors[index % colors.length],
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        slice.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: palette.foreground),
                      ),
                    ),
                    Text(
                      '%${percent.toStringAsFixed(percent >= 10 ? 0 : 1).replaceAll('.', ',')}',
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: palette.mutedForeground),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      slice.formatted,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontSize: 12,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.slices,
    required this.colors,
    required this.selectedIndex,
    required this.trackColor,
  });

  final List<ChartSlice> slices;
  final List<Color> colors;
  final int? selectedIndex;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final total = slices.fold<double>(0, (sum, slice) => sum + slice.value);
    if (total <= 0) return;
    final center = Offset(size.width / 2, size.height / 2);
    final outer = size.shortestSide / 2;
    final stroke = outer * 0.34;
    final rect = Rect.fromCircle(center: center, radius: outer - stroke / 2);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    var start = -math.pi / 2;
    for (var i = 0; i < slices.length; i++) {
      final sweep = slices[i].value / total * math.pi * 2;
      final isSelected = selectedIndex == i;
      final paint = Paint()
        ..color = colors[i % colors.length]
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? stroke + 7 : stroke
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(
        rect,
        start + 0.012,
        math.max(sweep - 0.024, 0.01),
        false,
        paint,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.selectedIndex != selectedIndex ||
      oldDelegate.slices != slices ||
      oldDelegate.trackColor != trackColor;
}

/// Vertical bars with tap-to-select detail. Used for monthly trends and chat
/// chart payloads.
class SimpleBarChart extends StatefulWidget {
  const SimpleBarChart({
    super.key,
    required this.slices,
    this.height = 180,
    this.color,
    this.horizontal = false,
    this.showValues = false,
  });

  final List<ChartSlice> slices;
  final double height;
  final Color? color;
  final bool horizontal;
  final bool showValues;

  @override
  State<SimpleBarChart> createState() => _SimpleBarChartState();
}

class _SimpleBarChartState extends State<SimpleBarChart> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    if (widget.slices.isEmpty) {
      return Text(
        'Grafik için kayıt yok',
        style: Theme.of(context).textTheme.bodySmall,
      );
    }
    final maxValue = widget.slices
        .map((slice) => slice.value)
        .fold<double>(0, (max, value) => math.max(max, value));
    final selected = _selected != null && _selected! < widget.slices.length
        ? widget.slices[_selected!]
        : null;
    final color = widget.color ?? palette.primary;

    if (widget.horizontal) {
      return Column(
        children: widget.slices.asMap().entries.map((entry) {
          final slice = entry.value;
          final ratio = maxValue <= 0 ? 0.0 : slice.value / maxValue;
          return InkWell(
            onTap: () => setState(
              () => _selected = _selected == entry.key ? null : entry.key,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  SizedBox(
                    width: 92,
                    child: Text(
                      slice.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: ratio.clamp(0.0, 1.0),
                        minHeight: 9,
                        backgroundColor: palette.muted,
                        valueColor: AlwaysStoppedAnimation(
                          _selected == entry.key ? palette.accent : color,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 88,
                    child: Text(
                      slice.formatted,
                      textAlign: TextAlign.right,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: palette.foreground,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (selected != null)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: palette.muted,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '${selected.label} · ${selected.formatted}',
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: palette.foreground),
            ),
          ),
        SizedBox(
          height: widget.height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: widget.slices.asMap().entries.map((entry) {
              final slice = entry.value;
              final ratio = maxValue <= 0 ? 0.0 : slice.value / maxValue;
              final isSelected = _selected == entry.key;
              return Expanded(
                child: InkWell(
                  onTap: () =>
                      setState(() => _selected = isSelected ? null : entry.key),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (widget.showValues)
                          Text(
                            slice.formatted,
                            maxLines: 1,
                            overflow: TextOverflow.fade,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(fontSize: 8.5),
                          ),
                        const SizedBox(height: 3),
                        Flexible(
                          child: FractionallySizedBox(
                            heightFactor: ratio <= 0
                                ? 0.02
                                : ratio.clamp(0.04, 1.0),
                            alignment: Alignment.bottomCenter,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              decoration: BoxDecoration(
                                color: isSelected ? palette.accent : color,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(5),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          slice.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(fontSize: 9),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

/// Rounded progress track used by goals, envelopes and kid badges.
class ProgressTrack extends StatelessWidget {
  const ProgressTrack({
    super.key,
    required this.value,
    this.color,
    this.height = 8,
    this.background,
  });

  final double value;
  final Color? color;
  final double height;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0),
        minHeight: height,
        backgroundColor: background ?? palette.muted,
        valueColor: AlwaysStoppedAnimation(color ?? palette.primary),
      ),
    );
  }
}

/// Two-bar comparison (actual vs target / you vs benchmark).
class ComparisonBars extends StatelessWidget {
  const ComparisonBars({
    super.key,
    required this.leftLabel,
    required this.leftValue,
    required this.rightLabel,
    required this.rightValue,
    this.leftColor,
    this.rightColor,
    this.maxValue,
  });

  final String leftLabel;
  final double leftValue;
  final String rightLabel;
  final double rightValue;
  final Color? leftColor;
  final Color? rightColor;
  final double? maxValue;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final max = maxValue ?? math.max(leftValue, rightValue);
    return Column(
      children: [
        _row(context, leftLabel, leftValue, max, leftColor ?? palette.primary),
        const SizedBox(height: 6),
        _row(
          context,
          rightLabel,
          rightValue,
          max,
          rightColor ?? palette.accent,
        ),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    String label,
    double value,
    double max,
    Color color,
  ) {
    final palette = AppPalette.of(context);
    final ratio = max <= 0 ? 0.0 : value / max;
    return Row(
      children: [
        SizedBox(
          width: 76,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: ratio.clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: palette.muted,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ),
      ],
    );
  }
}
