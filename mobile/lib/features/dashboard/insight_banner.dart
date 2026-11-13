import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/domain.dart';
import '../../providers/data_providers.dart';
import '../../providers/providers.dart';
import '../../widgets/common.dart';

/// Proactive insight banner: severity styling, action label, dismiss + undo.
class InsightBanner extends ConsumerStatefulWidget {
  const InsightBanner({super.key, required this.insight});

  final ProactiveInsight insight;

  @override
  ConsumerState<InsightBanner> createState() => _InsightBannerState();
}

class _InsightBannerState extends ConsumerState<InsightBanner> {
  bool _dismissing = false;

  String get _severityLabel => switch (widget.insight.severity) {
        'warning' => 'Dikkat',
        'critical' => 'Öncelikli uyarı',
        _ => 'Proaktif koç',
      };

  Color _bannerColor(LedgerPalette p) => switch (widget.insight.severity) {
        'warning' => p.accent.withValues(alpha: 0.30),
        'critical' => p.destructive.withValues(alpha: 0.16),
        _ => p.muted.withValues(alpha: 0.5),
      };

  Color _accentColor(LedgerPalette p) => switch (widget.insight.severity) {
        'warning' => p.onAccent,
        'critical' => p.destructive,
        _ => p.primary,
      };

  void _openTarget() {
    final String type = widget.insight.insightType;
    final String? label = widget.insight.actionLabel;
    if (type == 'upcoming_recurring' || (label?.contains('Tekrar') ?? false)) {
      context.go('/transactions');
    } else if (type == 'receipt_activity' || (label?.toLowerCase().contains('fiş') ?? false)) {
      context.go('/transactions');
    } else if (type == 'category_overspending' || (label?.contains('İşlem') ?? false)) {
      context.go('/transactions');
    } else if (type == 'savings_opportunity' || (label?.contains('Hedef') ?? false)) {
      context.go('/goals');
    } else if (type == 'low_activity') {
      context.go('/receipts');
    } else {
      context.go('/chat');
    }
  }

  Future<void> _dismiss() async {
    setState(() => _dismissing = true);
    try {
      await ref.read(insightRepoProvider).dismiss(widget.insight.id);
      bumpDataVersion(ref);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Bildirim kapatıldı'),
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'Geri al',
              onPressed: () async {
                try {
                  // Re-showing = refresh regenerates; for demo parity we
                  // simply refetch (backend keeps dismissed state).
                  await ref.read(insightRepoProvider).refresh();
                  bumpDataVersion(ref);
                } on ApiException {
                  // ignore: refresh errors surface on next load
                }
              },
            ),
          ),
        );
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.detail, error: true);
    } finally {
      if (mounted) setState(() => _dismissing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    final ProactiveInsight insight = widget.insight;
    return HardShadowCard(
      color: _bannerColor(p),
      shadowColor: p.border,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                switch (insight.severity) {
                  'warning' => Icons.warning_amber_rounded,
                  'critical' => Icons.error_outline,
                  _ => Icons.auto_awesome,
                },
                size: 17,
                color: _accentColor(p),
              ),
              const SizedBox(width: 8),
              Text(
                _severityLabel,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: _accentColor(p),
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: _dismissing ? null : _dismiss,
                borderRadius: BorderRadius.circular(999),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: _dismissing
                      ? SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: p.mutedForeground),
                        )
                      : Icon(Icons.close, size: 16, color: p.mutedForeground),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            insight.title,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: p.foreground,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            insight.content,
            style: TextStyle(fontSize: 12.5, color: p.mutedForeground, height: 1.45),
          ),
          if (insight.actionLabel != null && insight.actionLabel!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _openTarget,
                icon: const Icon(Icons.arrow_forward, size: 15),
                label: Text(insight.actionLabel!),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
