import 'package:flutter/material.dart';

import '../core/format/tl_format.dart';
import '../core/theme/app_palette.dart';
import '../models/insight.dart';
import 'ledger.dart';

class InsightBanner extends StatelessWidget {
  const InsightBanner({
    super.key,
    required this.insight,
    required this.extraCount,
    required this.onRefresh,
    required this.onDismiss,
    required this.onAction,
    required this.onPlan,
    this.loading = false,
  });

  final ProactiveInsight? insight;
  final int extraCount;
  final Future<void> Function() onRefresh;
  final VoidCallback onDismiss;
  final VoidCallback onAction;
  final VoidCallback onPlan;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final severity = insight?.severity ?? 'info';
    final color = switch (severity) {
      'critical' => palette.destructive,
      'warning' => palette.warning,
      _ => palette.primary,
    };
    return ReceiptTape(
      padding: const EdgeInsets.fromLTRB(14, 20, 14, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StatusPill(
                label: insight?.severityLabel ?? 'Proaktif koç',
                color: color,
                icon: Icons.auto_awesome,
              ),
              const Spacer(),
              if (insight != null)
                Text(
                  TlFormat.date(insight!.createdAt),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              IconButton(
                tooltip: 'Koç notlarını yenile',
                visualDensity: VisualDensity.compact,
                onPressed: loading ? null : onRefresh,
                icon: loading
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: palette.primary,
                        ),
                      )
                    : const Icon(Icons.refresh, size: 18),
              ),
              if (insight != null)
                IconButton(
                  tooltip: 'Bu uyarıyı kapat',
                  visualDensity: VisualDensity.compact,
                  onPressed: onDismiss,
                  icon: const Icon(Icons.close, size: 18),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            insight?.title ??
                (loading ? 'Koç notu hazırlanıyor' : 'Şu an yeni uyarı yok'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            insight?.content ?? 'Yeni işlem, fiş veya tekrarlayan kayıt geldikçe koç buraya uyarı çıkarır.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: palette.foreground.withValues(alpha: 0.85)),
          ),
          if (extraCount > 0) ...[
            const SizedBox(height: 4),
            Text(
              '$extraCount ek koç notu hazır.',
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: palette.mutedForeground),
            ),
          ],
          if (insight != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (insight!.actionLabel != null)
                  OutlinedButton.icon(
                    onPressed: onAction,
                    icon: const Icon(Icons.arrow_forward, size: 15),
                    label: Text(insight!.actionLabel!),
                  ),
                TextButton.icon(
                  onPressed: onPlan,
                  icon: const Icon(Icons.auto_awesome, size: 15),
                  label: const Text('Plan çıkar'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
