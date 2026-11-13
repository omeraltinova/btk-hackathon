import 'package:flutter/material.dart';

import '../core/theme/app_palette.dart';
import '../models/chat.dart';
import 'charts.dart';

/// Renders a `tool_result.result.chart` payload inside the chat timeline.
class ChatChartView extends StatelessWidget {
  const ChatChartView({super.key, required this.spec});

  final ChatChartSpec spec;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final slices = spec.data
        .map(
          (point) => ChartSlice(
            label: point.label,
            value: point.value,
            formatted: point.valueFormatted,
            series: point.series,
          ),
        )
        .toList();
    final isPie = spec.type == 'pie';
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isPie
                    ? Icons.pie_chart_outline
                    : spec.type == 'monthly'
                    ? Icons.stacked_bar_chart
                    : Icons.bar_chart,
                size: 16,
                color: palette.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  spec.title,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            ],
          ),
          if (spec.subtitle != null) ...[
            const SizedBox(height: 2),
            Text(spec.subtitle!, style: Theme.of(context).textTheme.labelSmall),
          ],
          const SizedBox(height: 8),
          if (slices.isEmpty)
            Text(
              'Grafik için veri yok.',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else if (isPie)
            DonutChart(
              slices: slices,
              centerLabel: spec.valueLabel ?? 'Toplam',
              centerValue: _total(slices),
              height: 170,
            )
          else
            SimpleBarChart(
              slices: slices,
              height: 160,
              showValues: spec.type == 'monthly',
            ),
          if (spec.type == 'monthly' && slices.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Aylık toplamlar Europe/Istanbul takvimine göre hesaplanır.',
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: palette.mutedForeground, fontSize: 9.5),
            ),
          ],
        ],
      ),
    );
  }

  String _total(List<ChartSlice> slices) {
    final total = slices.fold<double>(0, (sum, slice) => sum + slice.value);
    final text = total.toStringAsFixed(2).replaceAll('.', ',');
    final parts = text.split(',');
    final whole = parts[0];
    final buffer = StringBuffer();
    for (var i = 0; i < whole.length; i++) {
      final remaining = whole.length - i;
      buffer.write(whole[i]);
      if (remaining > 1 && remaining % 3 == 1) buffer.write('.');
    }
    return '$buffer,${parts[1]} ₺';
  }
}
