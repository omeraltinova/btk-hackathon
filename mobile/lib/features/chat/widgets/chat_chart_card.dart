import 'dart:math' as math;

import 'package:cuzdan_kocu/core/config/app_config.dart';
import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/models/chat_models.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Renders inline AI Coach charts (`bar`, `pie`, `monthly`) from `tool_result`.
class ChatChartCard extends StatelessWidget {
  const ChatChartCard({super.key, required this.spec});

  final ChatChartSpec spec;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      spec.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (spec.subtitle != null &&
                        spec.subtitle!.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        spec.subtitle!,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: c.mutedForeground),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                spec.type == 'pie'
                    ? LucideIcons.chartPie
                    : LucideIcons.chartBar,
                size: 18,
                color: c.primary,
              ),
            ],
          ),
          const SizedBox(height: 12),
          switch (spec.type) {
            'pie' => _ChatPieView(spec: spec),
            'monthly' => _ChatMonthlyView(spec: spec),
            _ => _ChatBarView(spec: spec),
          },
        ],
      ),
    );
  }
}

class _ChatBarView extends StatelessWidget {
  const _ChatBarView({required this.spec});
  final ChatChartSpec spec;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final palette = c.chartPalette;
    final maxVal = spec.data.fold<double>(
      1,
      (prev, item) => math.max(prev, item.value.abs()),
    );

    return Column(
      children: <Widget>[
        SizedBox(
          height: 180,
          child: BarChart(
            BarChartData(
              maxY: maxVal * 1.18,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) => FlLine(
                  color: c.border.withValues(alpha: 0.45),
                  strokeWidth: 1,
                ),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    getTitlesWidget: (val, _) {
                      final idx = val.toInt();
                      if (idx < 0 || idx >= spec.data.length) {
                        return const SizedBox.shrink();
                      }
                      final raw = spec.data[idx].label;
                      final short = raw.length > 9
                          ? '${raw.substring(0, 8)}…'
                          : raw;
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          short,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: c.mutedForeground),
                        ),
                      );
                    },
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => c.background,
                  getTooltipItem: (group, _, _, _) {
                    final pt = spec.data[group.x];
                    return BarTooltipItem(
                      '${pt.label}\n${pt.valueFormatted}',
                      Theme.of(context).textTheme.labelMedium!,
                    );
                  },
                ),
              ),
              barGroups: List<BarChartGroupData>.generate(spec.data.length, (
                i,
              ) {
                return BarChartGroupData(
                  x: i,
                  barRods: <BarChartRodData>[
                    BarChartRodData(
                      toY: math.max(spec.data[i].value, 0),
                      width: spec.data.length > 6 ? 12 : 18,
                      color: palette[i % palette.length],
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(6),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
        const SizedBox(height: 10),
        ...List<Widget>.generate(spec.data.length, (i) {
          final pt = spec.data[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: <Widget>[
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: palette[i % palette.length],
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    pt.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                MoneyText(
                  pt.valueFormatted,
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}

class _ChatPieView extends StatelessWidget {
  const _ChatPieView({required this.spec});
  final ChatChartSpec spec;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final palette = c.chartPalette;
    final positive = spec.data.where((p) => p.value > 0).toList();
    final total = positive.fold<double>(0, (sum, p) => sum + p.value);
    if (total <= 0) {
      return Text(
        'Grafik için pozitif veri yok.',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: c.mutedForeground),
      );
    }

    return Column(
      children: <Widget>[
        SizedBox(
          height: 170,
          child: PieChart(
            PieChartData(
              centerSpaceRadius: 36,
              sectionsSpace: 2,
              sections: List<PieChartSectionData>.generate(positive.length, (
                i,
              ) {
                return PieChartSectionData(
                  value: positive[i].value,
                  color: palette[i % palette.length],
                  radius: 36,
                  showTitle: false,
                );
              }),
            ),
          ),
        ),
        const SizedBox(height: 10),
        ...List<Widget>.generate(positive.length, (i) {
          final pt = positive[i];
          final pct = ((pt.value / total) * 100).round();
          return Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: <Widget>[
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: palette[i % palette.length],
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    pt.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                MoneyText(
                  '${pt.valueFormatted} · %$pct',
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}

class _ChatMonthlyView extends StatelessWidget {
  const _ChatMonthlyView({required this.spec});
  final ChatChartSpec spec;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    // Group points by label when multi-series (e.g. Gelir / Gider), otherwise single line/bars.
    final seriesNames = <String>[];
    for (final p in spec.data) {
      final s = p.series ?? 'Tutar';
      if (!seriesNames.contains(s)) seriesNames.add(s);
    }
    final labels = <String>[];
    for (final p in spec.data) {
      if (!labels.contains(p.label)) labels.add(p.label);
    }

    var maxVal = 1.0;
    for (final p in spec.data) {
      maxVal = math.max(maxVal, p.value.abs());
    }

    final palette = c.chartPalette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          height: 185,
          child: BarChart(
            BarChartData(
              maxY: maxVal * 1.18,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) => FlLine(
                  color: c.border.withValues(alpha: 0.45),
                  strokeWidth: 1,
                ),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    getTitlesWidget: (val, _) {
                      final idx = val.toInt();
                      if (idx < 0 || idx >= labels.length) {
                        return const SizedBox.shrink();
                      }
                      final raw = labels[idx];
                      final short = raw.length > 8
                          ? '${raw.substring(0, 7)}…'
                          : raw;
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          short,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: c.mutedForeground),
                        ),
                      );
                    },
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => c.background,
                  getTooltipItem: (group, _, rod, rodIdx) {
                    final lbl = labels[group.x];
                    final sName = seriesNames[rodIdx];
                    return BarTooltipItem(
                      '$lbl · $sName\n${formatTryDouble(rod.toY)}',
                      Theme.of(context).textTheme.labelMedium!,
                    );
                  },
                ),
              ),
              barGroups: List<BarChartGroupData>.generate(labels.length, (i) {
                final lbl = labels[i];
                final rods = <BarChartRodData>[];
                for (var sIdx = 0; sIdx < seriesNames.length; sIdx++) {
                  final sName = seriesNames[sIdx];
                  final match = spec.data
                      .where(
                        (p) => p.label == lbl && (p.series ?? 'Tutar') == sName,
                      )
                      .firstOrNull;
                  rods.add(
                    BarChartRodData(
                      toY: math.max(match?.value ?? 0, 0),
                      width: seriesNames.length > 1 ? 10 : 16,
                      color: palette[sIdx % palette.length],
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(5),
                      ),
                    ),
                  );
                }
                return BarChartGroupData(x: i, barsSpace: 3, barRods: rods);
              }),
            ),
          ),
        ),
        if (seriesNames.length > 1) ...<Widget>[
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: List<Widget>.generate(seriesNames.length, (i) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: palette[i % palette.length],
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    seriesNames[i],
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: c.mutedForeground),
                  ),
                ],
              );
            }),
          ),
        ],
      ],
    );
  }
}

/// Renders AI-generated educational illustrations (`image` SSE event) with
/// Android emulator MinIO URL remapping and tap-to-zoom preview.
class ChatImageCard extends ConsumerWidget {
  const ChatImageCard({super.key, required this.attachment});

  final ChatImageAttachment attachment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final baseUrl = ref.watch(apiBaseUrlProvider);
    final resolved = AppConfig.resolveUrl(attachment.imageUrl, baseUrl);

    return GestureDetector(
      onTap: () {
        showDialog<void>(
          context: context,
          builder: (dialogCtx) => Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.all(16),
            child: Stack(
              alignment: Alignment.topRight,
              children: <Widget>[
                InteractiveViewer(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.network(resolved, fit: BoxFit.contain),
                  ),
                ),
                IconButton.filled(
                  onPressed: () => Navigator.of(dialogCtx).pop(),
                  icon: const Icon(LucideIcons.x, size: 18),
                ),
              ],
            ),
          ),
        );
      },
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AspectRatio(
              aspectRatio: 16 / 10,
              child: Image.network(
                resolved,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: c.primary,
                    ),
                  );
                },
                errorBuilder: (_, _, _) => Container(
                  color: c.muted.withValues(alpha: 0.5),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(LucideIcons.imageOff, color: c.mutedForeground),
                      const SizedBox(height: 6),
                      Text(
                        'Görsel yüklenemedi',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: c.mutedForeground),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (attachment.altText.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Text(
                  attachment.altText,
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: c.mutedForeground),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
