// Notification bell button + bottom-sheet popover mirroring `NotificationBell.tsx`:
// - Unread count badge (`9+` cap) over open insights not yet seen
// - 1.2s auto-mark-seen timer when sheet opens + manual `Tümü okundu`
// - 5-second undoable `PATCH /api/insights/{id}/dismiss` with SnackBar `Geri al`
// - Deep-link navigation (`receipt_activity`/`upcoming_recurring` -> İşlemler,
//   `savings_opportunity`/`*goal*` -> Hedefler, else Panel)

import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/models.dart';
import 'ledger_primitives.dart';

AppDestination destinationForInsight(ProactiveInsight insight) {
  final type = insight.insightType;
  final actionLower = toTurkishLower(insight.actionLabel ?? '');
  if (type == 'receipt_activity' ||
      type == 'upcoming_recurring' ||
      actionLower.contains('fiş') ||
      actionLower.contains('tekrar') ||
      actionLower.contains('işlem')) {
    return AppDestination.transactions;
  }
  if (type == 'savings_opportunity' ||
      type.contains('goal') ||
      actionLower.contains('hedef')) {
    return AppDestination.goals;
  }
  return AppDestination.dashboard;
}

class NotificationBellButton extends StatefulWidget {
  const NotificationBellButton({super.key});

  @override
  State<NotificationBellButton> createState() => _NotificationBellButtonState();
}

class _NotificationBellButtonState extends State<NotificationBellButton> {
  List<ProactiveInsight> _insights = <ProactiveInsight>[];
  final Map<String, Timer> _pendingDismissTimers = <String, Timer>{};
  int? _lastProfileRevision;
  bool _loading = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppStateScope.of(context);
    if (_lastProfileRevision != state.profileRevision) {
      _lastProfileRevision = state.profileRevision;
      _loadInsights();
    }
  }

  @override
  void dispose() {
    for (final timer in _pendingDismissTimers.values) {
      timer.cancel();
    }
    _pendingDismissTimers.clear();
    super.dispose();
  }

  Future<void> _loadInsights() async {
    if (_loading) return;
    final state = AppStateScope.of(context);
    if (!state.isAuthenticated) return;
    setState(() => _loading = true);
    try {
      final rows = await state.api.listInsights();
      if (!mounted) return;
      setState(() {
        _insights = rows
            .where((ProactiveInsight item) => !item.isDismissed)
            .take(6)
            .toList();
      });
    } catch (_) {
      // Silent background load, same as web bell.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _scheduleDismiss(
    ProactiveInsight target,
    int originalIndex,
    VoidCallback? onSheetUpdated,
  ) {
    final state = AppStateScope.of(context);
    setState(() {
      _insights = _insights
          .where((ProactiveInsight item) => item.id != target.id)
          .toList();
    });
    onSheetUpdated?.call();

    _pendingDismissTimers[target.id]?.cancel();
    final timer = Timer(const Duration(seconds: 5), () async {
      _pendingDismissTimers.remove(target.id);
      try {
        await state.api.dismissInsight(target.id);
      } catch (_) {
        if (!mounted) return;
        setState(() {
          final copy = List<ProactiveInsight>.from(_insights);
          final insertAt = originalIndex.clamp(0, copy.length);
          copy.insert(insertAt, target);
          _insights = copy;
        });
        onSheetUpdated?.call();
      }
    });
    _pendingDismissTimers[target.id] = timer;

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.clearSnackBars();
    messenger?.showSnackBar(
      SnackBar(
        content: const Text('Öneri gizlendi.'),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'Geri al',
          onPressed: () {
            final activeTimer = _pendingDismissTimers.remove(target.id);
            activeTimer?.cancel();
            if (!mounted) return;
            setState(() {
              final copy = List<ProactiveInsight>.from(_insights);
              final insertAt = originalIndex.clamp(0, copy.length);
              copy.insert(insertAt, target);
              _insights = copy;
            });
            onSheetUpdated?.call();
          },
        ),
      ),
    );
  }

  Future<void> _openSheet() async {
    await _loadInsights();
    if (!mounted) return;
    final state = AppStateScope.of(context);

    Timer? seenTimer;
    if (_insights.isNotEmpty) {
      seenTimer = Timer(const Duration(milliseconds: 1200), () {
        if (mounted) {
          state.markInsightsSeen(_insights.map((ProactiveInsight e) => e.id));
        }
      });
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext sheetContext) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setSheetState) {
            final tokens = ctx.ledger;
            return DraggableScrollableSheet(
              initialChildSize: 0.62,
              minChildSize: 0.4,
              maxChildSize: 0.9,
              expand: false,
              builder: (BuildContext context, ScrollController scrollCtrl) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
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
                                  'KOÇ BİLDİRİMLERİ',
                                  style: ctx.eyebrowStyle(),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Açık içgörüler (${_insights.length})',
                                  style: ctx.displayStyle(fontSize: 21),
                                ),
                              ],
                            ),
                          ),
                          if (_insights.isNotEmpty)
                            TextButton(
                              onPressed: () async {
                                await state.markInsightsSeen(
                                  _insights.map((ProactiveInsight e) => e.id),
                                );
                                setSheetState(() {});
                              },
                              child: const Text('Tümü okundu'),
                            ),
                          IconButton(
                            onPressed: () => Navigator.of(sheetContext).pop(),
                            icon: const Icon(Icons.close_rounded),
                            tooltip: 'Kapat',
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: _insights.isEmpty
                            ? Center(
                                child: EmptyStateCard(
                                  icon: Icons.notifications_none_rounded,
                                  title: 'Açık bildirim yok',
                                  description: 'Yeni harcama, fiş veya bütçe uyarısı oluştuğunda burada listelenir.',
                                ),
                              )
                            : ListView.separated(
                                controller: scrollCtrl,
                                itemCount: _insights.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (BuildContext context, int index) {
                                  final item = _insights[index];
                                  final seen = state.seenInsightIds.contains(
                                    item.id,
                                  );
                                  final badgeColor = switch (item.severity) {
                                    InsightSeverity.critical =>
                                      tokens.destructive,
                                    InsightSeverity.warning => tokens.accent,
                                    InsightSeverity.info => tokens.primary,
                                  };

                                  return Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: seen
                                          ? tokens.muted.withValues(alpha: 0.35)
                                          : tokens.card,
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: seen
                                            ? tokens.border
                                            : badgeColor.withValues(alpha: 0.5),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Row(
                                          children: <Widget>[
                                            StampBadge(
                                              label: item.severity.bellLabel,
                                              color: badgeColor,
                                              tilted: false,
                                            ),
                                            const Spacer(),
                                            Text(
                                              formatDateTR(item.createdAt),
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: tokens.mutedForeground,
                                              ),
                                            ),
                                            IconButton(
                                              visualDensity:
                                                  VisualDensity.compact,
                                              tooltip: 'Gizle',
                                              icon: const Icon(
                                                Icons.close_rounded,
                                                size: 18,
                                              ),
                                              onPressed: () {
                                                _scheduleDismiss(
                                                  item,
                                                  index,
                                                  () => setSheetState(() {}),
                                                );
                                              },
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          item.title,
                                          style: ctx.displayStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          item.content,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            color: tokens.mutedForeground,
                                            height: 1.4,
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: OutlinedButton.icon(
                                            onPressed: () {
                                              Navigator.of(sheetContext).pop();
                                              state.navigateTo(
                                                destinationForInsight(item),
                                              );
                                            },
                                            icon: const Icon(
                                              Icons.arrow_forward_rounded,
                                              size: 16,
                                            ),
                                            label: Text(
                                              item.actionLabel ?? 'İncele',
                                            ),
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
              },
            );
          },
        );
      },
    );

    seenTimer?.cancel();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final tokens = context.ledger;
    final unreadCount = _insights
        .where(
          (ProactiveInsight item) => !state.seenInsightIds.contains(item.id),
        )
        .length;

    return IconButton(
      tooltip: 'Bildirimler',
      onPressed: _openSheet,
      icon: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          const Icon(Icons.notifications_outlined),
          if (unreadCount > 0)
            Positioned(
              right: -5,
              top: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: tokens.destructive,
                  borderRadius: BorderRadius.circular(999),
                ),
                constraints: const BoxConstraints(minWidth: 17, minHeight: 16),
                child: Center(
                  child: Text(
                    unreadCount > 9 ? '9+' : '$unreadCount',
                    style: TextStyle(
                      color: tokens.destructiveForeground,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
