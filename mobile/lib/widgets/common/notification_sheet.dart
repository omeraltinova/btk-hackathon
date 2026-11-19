import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format/datetime_tr.dart';
import '../../core/models/models.dart';
import '../../state/app_state.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';

/// Opens the mobile Notification Center bottom sheet anchored from the AppBar bell.
/// Mirrors `frontend/components/NotificationBell.tsx`.
Future<void> showNotificationCenterSheet(BuildContext context) async {
  final appState = context.read<AppState>();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.ledger.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetCtx) => ChangeNotifierProvider.value(
      value: appState,
      child: const _NotificationCenterSheet(),
    ),
  );
}

class _NotificationCenterSheet extends StatelessWidget {
  const _NotificationCenterSheet();

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final palette = context.ledger;
    final insights = appState.activeInsights;
    final seenIds = appState.seenInsightIds;
    final unseenCount = appState.unseenInsightsCount;

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Eyebrow('Bildirimler'),
                        const SizedBox(height: 4),
                        Text('Koç uyarıları', style: context.displayStyle(size: 22)),
                      ],
                    ),
                  ),
                  if (unseenCount > 0)
                    TextButton(
                      onPressed: () => appState.markAllInsightsSeen(),
                      child: const Text('Tümünü okundu yap'),
                    ),
                  IconButton(
                    tooltip: 'İçgörüleri yenile',
                    onPressed: appState.insightsLoading ? null : () => appState.refreshInsights(),
                    icon: appState.insightsLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
              if (appState.insightsError != null) ...[
                const SizedBox(height: 8),
                ErrorBanner(message: appState.insightsError!),
              ],
              const SizedBox(height: 10),
              Expanded(
                child: insights.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.notifications_none_rounded, size: 40, color: palette.mutedForeground),
                              const SizedBox(height: 10),
                              Text(
                                'Yeni bildirim yok',
                                style: context.displayStyle(size: 18),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Harcamalarını ve hedeflerini tarayarak önemli bir durum oluştuğunda buraya düşüreceğiz.',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        itemCount: insights.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final insight = insights[index];
                          final isNew = !seenIds.contains(insight.id);
                          return _NotificationCard(
                            insight: insight,
                            isNew: isNew,
                            onAction: () {
                              Navigator.of(context).pop();
                              _navigateForInsight(appState, insight);
                            },
                            onDismiss: () {
                              final messenger = ScaffoldMessenger.of(context);
                              appState.dismissInsightWithUndo(
                                insight.id,
                                showUndoToast: (onUndo) {
                                  messenger.hideCurrentSnackBar();
                                  messenger.showSnackBar(
                                    SnackBar(
                                      duration: const Duration(seconds: 5),
                                      content: Text('Bildirim kapatıldı: ${insight.title}'),
                                      action: SnackBarAction(
                                        label: 'Geri al',
                                        onPressed: onUndo,
                                      ),
                                    ),
                                  );
                                },
                                showErrorToast: (err) {
                                  messenger.showSnackBar(SnackBar(content: Text(err)));
                                },
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _navigateForInsight(AppState appState, ProactiveInsight insight) {
    final type = insight.insightType;
    final action = (insight.actionLabel ?? '').toLowerCase();
    if (type == 'upcoming_recurring' ||
        type == 'receipt_activity' ||
        action.contains('tekrar') ||
        action.contains('fiş')) {
      appState.navigateTo(AppRoute.transactions);
      return;
    }
    if (type == 'budget_alert' || action.contains('zarf')) {
      appState.navigateTo(
        appState.isKidMode ? AppRoute.goals : AppRoute.goals,
        envelopesTab: !appState.isKidMode,
      );
      return;
    }
    if (type == 'goal_risk' || action.contains('hedef')) {
      appState.navigateTo(AppRoute.goals);
      return;
    }
    appState.openChatWithPrompt(
      PendingChatHandoff(
        message: 'Şu koç uyarısını birlikte değerlendirelim: ${insight.title} — ${insight.content}',
        source: 'bildirim',
        title: insight.title,
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.insight,
    required this.isNew,
    required this.onAction,
    required this.onDismiss,
  });

  final ProactiveInsight insight;
  final bool isNew;
  final VoidCallback onAction;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    final (Color badgeColor, String severityLabel) = switch (insight.severity) {
      'critical' => (palette.destructive, 'Öncelikli uyarı'),
      'warning' => (palette.accent, 'Dikkat'),
      _ => (palette.primary, 'Proaktif koç'),
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isNew ? palette.primary.withValues(alpha: 0.06) : palette.background.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isNew ? palette.primary.withValues(alpha: 0.45) : palette.border.withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  severityLabel,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: badgeColor == palette.accent ? palette.onAccent : badgeColor,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (isNew)
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: palette.primary, shape: BoxShape.circle),
                ),
              const Spacer(),
              Text(
                formatDateTR(insight.createdAt),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
              ),
              IconButton(
                tooltip: 'Kapat',
                visualDensity: VisualDensity.compact,
                onPressed: onDismiss,
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(insight.title, style: context.displayStyle(size: 16)),
          const SizedBox(height: 4),
          Text(
            insight.content,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground, height: 1.4),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.arrow_forward_rounded, size: 16),
              label: Text(insight.actionLabel ?? 'İncele'),
            ),
          ),
        ],
      ),
    );
  }
}
