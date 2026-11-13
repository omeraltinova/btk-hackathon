import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:cuzdan_kocu/core/models/misc_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/features/dashboard/application/dashboard_calculations.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_common.dart';

/// The top coach note with its actions (web: InsightBanner + the overview insight
/// logic). Shows the first note; the rest are counted.
class DashboardInsightCard extends StatelessWidget {
  const DashboardInsightCard({
    super.key,
    required this.insights,
    required this.isRefreshing,
    required this.onRefresh,
    required this.onRetry,
    required this.onDismiss,
    required this.onPlan,
  });

  final AsyncValue<List<ProactiveInsight>> insights;
  final bool isRefreshing;
  final VoidCallback onRefresh;
  final VoidCallback onRetry;
  final void Function(ProactiveInsight insight) onDismiss;
  final VoidCallback onPlan;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final list = insights.value;
    final primary = list == null || list.isEmpty ? null : list.first;

    final String label;
    final String title;
    final Widget body;
    if (primary != null) {
      label = dashboardInsightSeverityLabel(primary.severity);
      title = primary.title;
      body = _NoteBody(
        insight: primary,
        extraCount: (list?.length ?? 1) - 1,
        isRefreshing: isRefreshing,
        onRefresh: onRefresh,
        onDismiss: () => onDismiss(primary),
        onPlan: onPlan,
      );
    } else if (insights.hasError && list == null) {
      label = 'Proaktif koç';
      title = 'Koç notu hazırlanamadı';
      body = _RetryBody(onRetry: onRetry);
    } else if (list == null) {
      label = 'Proaktif koç';
      title = 'Koç notu hazırlanıyor';
      body = Row(
        children: <Widget>[
          const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(width: 10),
          Expanded(child: Text('Güncel hareketler okunuyor.', style: textTheme.bodyMedium)),
        ],
      );
    } else {
      label = 'Proaktif koç';
      title = 'Şu an yeni uyarı yok';
      body = _EmptyBody(isRefreshing: isRefreshing, onRefresh: onRefresh);
    }

    return ReceiptTape(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          DashboardEyebrow(label),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: palette.accent, shape: BoxShape.circle),
                child: Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 20,
                  color: palette.accentForeground,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: textTheme.headlineSmall),
                    const SizedBox(height: 10),
                    body,
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoteBody extends StatelessWidget {
  const _NoteBody({
    required this.insight,
    required this.extraCount,
    required this.isRefreshing,
    required this.onRefresh,
    required this.onDismiss,
    required this.onPlan,
  });

  final ProactiveInsight insight;
  final int extraCount;
  final bool isRefreshing;
  final VoidCallback onRefresh;
  final VoidCallback onDismiss;
  final VoidCallback onPlan;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final type = insight.insightType;
    final actionLabel = insight.actionLabel;
    final overspend = dashboardInsightIsOverspend(insight);
    final wantsGoalLink = type == 'goal_reached';
    final wantsPlan = dashboardInsightWantsPlan(insight);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          insight.content,
          style: textTheme.bodyLarge?.copyWith(color: palette.foreground.withValues(alpha: 0.78)),
        ),
        if (extraCount > 0) ...<Widget>[
          const SizedBox(height: 10),
          Text('$extraCount ek koç notu hazır.', style: textTheme.labelMedium),
        ],
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            if (actionLabel != null)
              FilledButton(
                onPressed: () => context.go(dashboardInsightRoute(insight)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(actionLabel),
                    const SizedBox(width: 6),
                    const Icon(Icons.arrow_forward, size: 16),
                  ],
                ),
              ),
            if (overspend && actionLabel == null)
              FilledButton(
                onPressed: () => context.go('/goals'),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text('Tasarruf hedefi aç'),
                    SizedBox(width: 6),
                    Icon(Icons.track_changes, size: 16),
                  ],
                ),
              ),
            if (wantsGoalLink)
              OutlinedButton(
                onPressed: () => context.go('/goals'),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text('Hedeflerime bak'),
                    SizedBox(width: 6),
                    Icon(Icons.track_changes, size: 16),
                  ],
                ),
              )
            else if (wantsPlan)
              OutlinedButton(
                onPressed: onPlan,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text('Plan çıkar'),
                    SizedBox(width: 6),
                    Icon(Icons.auto_awesome, size: 16),
                  ],
                ),
              ),
            IconButton(
              tooltip: 'Koç notlarını yenile',
              onPressed: isRefreshing ? null : onRefresh,
              icon: isRefreshing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
            ),
            IconButton(
              tooltip: 'Bu uyarıyı kapat',
              onPressed: onDismiss,
              icon: const Icon(Icons.cancel_outlined),
            ),
          ],
        ),
      ],
    );
  }
}

class _EmptyBody extends StatelessWidget {
  const _EmptyBody({required this.isRefreshing, required this.onRefresh});

  final bool isRefreshing;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Yeni işlem, fiş veya tekrarlayan kayıt geldikçe koç buraya uyarı çıkarır.',
          style: textTheme.bodyLarge?.copyWith(color: palette.foreground.withValues(alpha: 0.78)),
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: isRefreshing ? null : onRefresh,
          icon: isRefreshing
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh, size: 18),
          label: const Text('Yeniden tara'),
        ),
      ],
    );
  }
}

class _RetryBody extends StatelessWidget {
  const _RetryBody({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Bütçe verileri yüklenemedi, biraz sonra tekrar dener misin?',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Tekrar dene'),
        ),
      ],
    );
  }
}
