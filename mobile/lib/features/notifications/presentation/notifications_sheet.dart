import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:cuzdan_kocu/core/models/misc_models.dart';
import 'package:cuzdan_kocu/core/navigation/web_routes.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/state_views.dart';
import 'package:cuzdan_kocu/features/notifications/application/notifications_controller.dart';
import 'package:cuzdan_kocu/features/notifications/application/seen_insights_controller.dart';
import 'package:cuzdan_kocu/features/notifications/presentation/insight_card.dart';
import 'package:cuzdan_kocu/features/notifications/presentation/insight_format.dart';

const int _maxVisibleInsights = 6;
const Duration _markSeenDelay = Duration(milliseconds: 1200);

/// The web bell panel ("Koç notları") as a bottom sheet. Its own Scaffold hosts the undo
/// SnackBar, so the message stays visible above the sheet.
class NotificationsSheet extends ConsumerStatefulWidget {
  const NotificationsSheet({super.key});

  @override
  ConsumerState<NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends ConsumerState<NotificationsSheet> {
  Timer? _markSeenTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.invalidate(notificationsProvider);
      _scheduleMarkSeen();
    });
  }

  @override
  void dispose() {
    _markSeenTimer?.cancel();
    super.dispose();
  }

  /// As on the web: notes shown for a moment count as read.
  void _scheduleMarkSeen() {
    _markSeenTimer?.cancel();
    _markSeenTimer = Timer(_markSeenDelay, () {
      if (!mounted) return;
      _markAllSeen(ref.read(notificationsProvider).value ?? const <ProactiveInsight>[]);
    });
  }

  void _markAllSeen(List<ProactiveInsight> items) {
    ref.read(seenInsightIdsProvider.notifier).markAll(items.map((insight) => insight.id));
  }

  void _reload() => ref.invalidate(notificationsProvider);

  void _dismiss(ProactiveInsight insight) {
    final notifier = ref.read(notificationsProvider.notifier);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final destructive = context.palette.destructive;
    notifier.dismiss(
      insight,
      onFailed: () {
        messenger?.showSnackBar(
          SnackBar(
            content: const Text('Bildirim kapatılamadı, tekrar dener misin?'),
            backgroundColor: destructive,
          ),
        );
      },
    );
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Bildirim kapatıldı.'),
          duration: insightUndoWindow,
          action: SnackBarAction(
            label: 'Geri al',
            onPressed: () => notifier.undoDismiss(insight.id),
          ),
        ),
      );
  }

  void _open(ProactiveInsight insight) {
    final route = mobileRouteFor(insightWebPath(insight)) ?? '/dashboard';
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.go(route);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<List<ProactiveInsight>>>(notificationsProvider, (previous, next) {
      if (next.hasValue) _scheduleMarkSeen();
    });
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final async = ref.watch(notificationsProvider);
    final seen = ref.watch(seenInsightIdsProvider);
    final items = async.value ?? const <ProactiveInsight>[];
    final unreadCount = items.where((insight) => !seen.contains(insight.id)).length;
    return Scaffold(
      backgroundColor: palette.card,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'BİLDİRİM MERKEZİ',
                          style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                        ),
                        Text('Koç notları', style: textTheme.titleLarge),
                      ],
                    ),
                  ),
                  if (async.isLoading)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  if (unreadCount > 0)
                    Tooltip(
                      message: 'Tümünü okundu işaretle',
                      child: TextButton.icon(
                        onPressed: () => _markAllSeen(items),
                        icon: const Icon(Icons.done_all, size: 16),
                        label: const Text('Tümü okundu'),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(child: _buildBody(async, items, seen)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    AsyncValue<List<ProactiveInsight>> async,
    List<ProactiveInsight> items,
    Set<String> seen,
  ) {
    if (items.isEmpty) {
      if (async.hasError) {
        return ErrorState(message: 'Bildirimler yüklenemedi.', onRetry: _reload);
      }
      if (async.isLoading) return const LoadingBlock();
      return const _EmptyNotes();
    }
    final visible = items.take(_maxVisibleInsights).toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (async.hasError)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Bildirimler yüklenemedi.',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: context.palette.destructive),
            ),
          ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.only(bottom: 8),
            itemCount: visible.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final insight = visible[index];
              return InsightCard(
                insight: insight,
                isUnread: !seen.contains(insight.id),
                onDismiss: () => _dismiss(insight),
                onOpen: () => _open(insight),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _EmptyNotes extends StatelessWidget {
  const _EmptyNotes();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.muted.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(palette.radius),
        border: Border.all(color: palette.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          'Açık bildirim yok. Koç yeni bir içgörü bulduğunda burada görünür.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
        ),
      ),
    );
  }
}
