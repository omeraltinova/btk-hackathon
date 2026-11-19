import 'dart:async';

import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/widgets/app_toast.dart';
import 'package:cuzdan_kocu/models/insight_models.dart';
import 'package:cuzdan_kocu/state/notifications_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

String _insightRoute(ProactiveInsightModel insight) {
  if (insight.insightType == 'receipt_activity' ||
      insight.insightType == 'upcoming_recurring') {
    return '/transactions';
  }
  if (insight.insightType == 'savings_opportunity' ||
      insight.insightType.contains('goal')) {
    return '/goals';
  }
  return '/dashboard';
}

/// Top-bar notification bell button with unseen count badge, opening the
/// mobile Notification Center bottom sheet.
class NotificationBellButton extends ConsumerWidget {
  const NotificationBellButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notif = ref.watch(notificationsProvider);
    final c = context.colors;
    final count = notif.unseenCount;

    return IconButton(
      tooltip: count > 0 ? 'Bildirimler ($count yeni)' : 'Bildirimler',
      onPressed: () {
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          backgroundColor: Colors.transparent,
          builder: (_) => const _NotificationCenterSheet(),
        );
      },
      icon: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Icon(LucideIcons.bell, size: 22, color: c.foreground),
          if (count > 0)
            Positioned(
              right: -6,
              top: -6,
              child: Container(
                constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: c.primary,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: c.background, width: 1.5),
                ),
                alignment: Alignment.center,
                child: Text(
                  count > 9 ? '9+' : '$count',
                  style: TextStyle(
                    color: c.primaryForeground,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NotificationCenterSheet extends ConsumerStatefulWidget {
  const _NotificationCenterSheet();

  @override
  ConsumerState<_NotificationCenterSheet> createState() =>
      _NotificationCenterSheetState();
}

class _NotificationCenterSheetState
    extends ConsumerState<_NotificationCenterSheet> {
  Timer? _autoSeenTimer;

  @override
  void initState() {
    super.initState();
    // Auto-mark currently displayed insights as seen after 1200ms (matching web).
    _autoSeenTimer = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      final notif = ref.read(notificationsProvider);
      if (notif.insights.isNotEmpty) {
        ref.read(notificationsProvider.notifier).markAllAsRead();
      }
    });
  }

  @override
  void dispose() {
    _autoSeenTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notif = ref.watch(notificationsProvider);
    final c = context.colors;
    final visible = notif.insights.take(6).toList();

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.82,
      ),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: c.border,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'BİLDİRİM MERKEZİ',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Koç notları',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ],
                  ),
                ),
                if (notif.isLoading)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: c.primary,
                      ),
                    ),
                  ),
                if (notif.unseenCount > 0)
                  TextButton.icon(
                    onPressed: () => ref
                        .read(notificationsProvider.notifier)
                        .markAllAsRead(),
                    icon: const Icon(LucideIcons.checkCheck, size: 16),
                    label: const Text('Tümü okundu'),
                  ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(LucideIcons.x, size: 20),
                  tooltip: 'Kapat',
                ),
              ],
            ),
          ),
          Divider(height: 1, color: c.border.withValues(alpha: 0.7)),
          if (notif.error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Text(
                notif.error!,
                style: TextStyle(
                  color: c.destructive,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          Flexible(
            child: visible.isEmpty && !notif.isLoading
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: c.muted.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: c.border),
                      ),
                      child: Text(
                        'Açık bildirim yok. Koç yeni bir içgörü bulduğunda burada görünür.',
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(color: c.mutedForeground),
                      ),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                    itemCount: visible.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final insight = visible[index];
                      final isUnseen = !notif.seenIds.contains(insight.id);
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isUnseen
                              ? c.primary.withValues(alpha: 0.06)
                              : c.muted.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isUnseen
                                ? c.primary.withValues(alpha: 0.45)
                                : c.border.withValues(alpha: 0.75),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: c.background.withValues(
                                            alpha: 0.85,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Text(
                                          '${insight.severityLabelTR} · ${formatDateTimeTR(insight.createdAt)}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        insight.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(
                                    LucideIcons.x,
                                    size: 16,
                                    color: c.mutedForeground,
                                  ),
                                  tooltip: 'Bildirimi kapat',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    final notifier = ref.read(
                                      notificationsProvider.notifier,
                                    );
                                    notifier.scheduleDismiss(
                                      insight.id,
                                      onServerError: (msg) {
                                        if (context.mounted) {
                                          showAppToast(
                                            context,
                                            msg,
                                            isError: true,
                                          );
                                        }
                                      },
                                    );
                                    showAppToast(
                                      context,
                                      'Bildirim kapatıldı.',
                                      actionLabel: 'Geri al',
                                      duration: const Duration(seconds: 5),
                                      onAction: () =>
                                          notifier.undoDismiss(insight.id),
                                    );
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              insight.content,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: c.mutedForeground),
                            ),
                            const SizedBox(height: 10),
                            InkWell(
                              onTap: () {
                                Navigator.of(context).pop();
                                context.go(_insightRoute(insight));
                              },
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(
                                    insight.actionLabel ?? 'Detaya bak',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(color: c.primary),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    LucideIcons.externalLink,
                                    size: 14,
                                    color: c.primary,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
