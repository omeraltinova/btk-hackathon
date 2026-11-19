import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/widgets/app_toast.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/models/insight_models.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:cuzdan_kocu/state/dashboard_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

String _insightDestination(ProactiveInsightModel insight) {
  final label = insight.actionLabel ?? '';
  if (insight.insightType == 'upcoming_recurring' ||
      insight.insightType == 'receipt_activity' ||
      label.contains('Tekrar') ||
      label.contains('fiş') ||
      label.contains('İşlem')) {
    return '/transactions';
  }
  if (insight.insightType == 'savings_opportunity' ||
      insight.insightType.contains('goal')) {
    return '/goals';
  }
  return '/dashboard';
}

bool _supportsSmartPlan(ProactiveInsightModel insight) {
  return const <String>{
    'monthly_status',
    'savings_opportunity',
    'goal_at_risk_critical',
    'spending_spike',
    'category_overspending',
  }.contains(insight.insightType);
}

class InsightBannerCard extends ConsumerWidget {
  const InsightBannerCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dash = ref.watch(dashboardProvider);
    final c = context.colors;
    final primary = dash.insights.isNotEmpty ? dash.insights.first : null;
    final extraCount = dash.insights.length > 1 ? dash.insights.length - 1 : 0;

    final label = primary?.bannerLabelTR ?? 'Proaktif koç';
    final title =
        primary?.title ??
        (dash.isLoading ? 'Koç notu hazırlanıyor' : 'Şu an yeni uyarı yok');

    return ReceiptTapeCard(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall,
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: c.accent,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  LucideIcons.walletCards,
                  size: 20,
                  color: c.accentForeground,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    if (dash.isLoading && primary == null)
                      Row(
                        children: <Widget>[
                          SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: c.primary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Güncel hareketler okunuyor.',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: c.mutedForeground),
                          ),
                        ],
                      )
                    else if (primary == null) ...<Widget>[
                      Text(
                        'Yeni işlem, fiş veya tekrarlayan kayıt geldikçe koç buraya uyarı çıkarır.',
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(color: c.mutedForeground),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: dash.isRefreshingInsights
                            ? null
                            : () => ref
                                  .read(dashboardProvider.notifier)
                                  .refreshInsights(surfaceError: true),
                        icon: dash.isRefreshingInsights
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(LucideIcons.refreshCw, size: 15),
                        label: const Text('Yeniden tara'),
                      ),
                    ] else ...<Widget>[
                      Text(
                        primary.content,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: c.foreground.withValues(alpha: 0.82),
                        ),
                      ),
                      if (extraCount > 0) ...<Widget>[
                        const SizedBox(height: 6),
                        Text(
                          '$extraCount ek koç notu hazır.',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: c.foreground,
                              ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          if (primary.actionLabel != null &&
                              primary.actionLabel!.trim().isNotEmpty)
                            FilledButton(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 38),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                              ),
                              onPressed: () =>
                                  context.go(_insightDestination(primary)),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(primary.actionLabel!),
                                  const SizedBox(width: 6),
                                  const Icon(LucideIcons.arrowRight, size: 15),
                                ],
                              ),
                            )
                          else if (primary.insightType == 'spending_spike' ||
                              primary.insightType == 'category_overspending')
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 38),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                              ),
                              onPressed: () => context.go('/goals'),
                              icon: const Icon(LucideIcons.target, size: 15),
                              label: const Text('Tasarruf hedefi aç'),
                            ),
                          if (primary.insightType == 'goal_reached')
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 38),
                                backgroundColor: c.secondary,
                                foregroundColor: c.secondaryForeground,
                              ),
                              onPressed: () => context.go('/goals'),
                              icon: const Icon(LucideIcons.target, size: 15),
                              label: const Text('Hedeflerime bak'),
                            )
                          else if (_supportsSmartPlan(primary))
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 38),
                                backgroundColor: c.secondary,
                                foregroundColor: c.secondaryForeground,
                              ),
                              onPressed: () async {
                                final store = ref.read(localStoreProvider);
                                await store.writePendingChatMessage(
                                  message: 'Akıllı hedef planı çıkar. Son harcamalarıma bakıp nereden kısabileceğimi ve hangi birikim hedefini açabileceğimi öner.',
                                  source: 'dashboard',
                                  title: 'Akıllı hedef planı',
                                  startNew: true,
                                );
                                await store.clearActiveConversationId();
                                if (context.mounted) context.go('/chat');
                              },
                              icon: const Icon(LucideIcons.sparkles, size: 15),
                              label: const Text('Plan çıkar'),
                            ),
                          IconButton(
                            tooltip: 'Koç notlarını yenile',
                            visualDensity: VisualDensity.compact,
                            onPressed: dash.isRefreshingInsights
                                ? null
                                : () => ref
                                      .read(dashboardProvider.notifier)
                                      .refreshInsights(surfaceError: true),
                            icon: dash.isRefreshingInsights
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(LucideIcons.refreshCw, size: 17),
                          ),
                          IconButton(
                            tooltip: 'Bu uyarıyı kapat',
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              final notifier = ref.read(
                                dashboardProvider.notifier,
                              );
                              notifier.dismissInsightWithUndo(
                                primary.id,
                                onError: (msg) {
                                  if (context.mounted) {
                                    showAppToast(context, msg, isError: true);
                                  }
                                },
                              );
                              showAppToast(
                                context,
                                'Koç notu kapatıldı.',
                                actionLabel: 'Geri al',
                                duration: const Duration(seconds: 5),
                                onAction: () =>
                                    notifier.undoDismissInsight(primary.id),
                              );
                            },
                            icon: const Icon(LucideIcons.circleX, size: 17),
                          ),
                        ],
                      ),
                    ],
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
