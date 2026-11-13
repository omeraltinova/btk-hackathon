/// Notification bell — mobile adaptation of web
/// `components/NotificationBell.tsx`.
///
/// Shows a badge with the count of open (not dismissed) insights that the
/// user has not seen yet; opens a bottom-sheet panel listing the first 6
/// open insights with undo-able dismissal and deep links.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../data/local_state.dart';
import '../../data/models.dart';
import '../../data/services.dart';
import '../../data/session.dart';
import '../../shared/widgets.dart';

/// Short severity labels used inside the bell panel (the shared
/// `severityLabel` uses longer wording for dashboard cards).
String _bellSeverityLabel(String severity) {
  switch (severity) {
    case 'warning':
      return 'Dikkat';
    case 'critical':
      return 'Öncelikli';
    default:
      return 'Bilgi';
  }
}

/// Deep-link target for an insight, mirroring the web's `insightHref`.
String _routeForInsight(ProactiveInsight insight) {
  switch (insight.insightType) {
    case 'receipt_activity':
    case 'upcoming_recurring':
      return '/transactions';
    case 'savings_opportunity':
      return '/goals';
  }
  if (insight.insightType.contains('goal')) return '/goals';
  return '/dashboard';
}

class NotificationBell extends ConsumerStatefulWidget {
  const NotificationBell({super.key});

  @override
  ConsumerState<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends ConsumerState<NotificationBell> {
  static const _undoWindow = Duration(seconds: 5);
  static const _seenDelay = Duration(milliseconds: 1200);
  static const _panelLimit = 6;

  List<ProactiveInsight> _insights = [];
  bool _loading = false;
  String? _error;
  bool _sheetOpen = false;
  Timer? _seenTimer;
  final Map<String, Timer> _pendingDismissals = {};

  /// Rebuild callback of the open sheet (null while closed). The sheet is a
  /// separate route, so the bell's own setState does not rebuild it.
  void Function(void Function())? _sheetSetState;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _seenTimer?.cancel();
    for (final timer in _pendingDismissals.values) {
      timer.cancel();
    }
    _pendingDismissals.clear();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await ref.read(insightServiceProvider).list();
      if (!mounted) return;
      setState(() {
        _insights = rows.where((insight) => !insight.isDismissed).toList();
        _loading = false;
      });
      if (_sheetOpen) _scheduleSeenMark();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Bildirimler yüklenemedi.';
      });
    }
  }

  /// After the panel has been open for a moment, mark currently listed
    /// insights as seen (web parity: 1200 ms after open / after load).
  void _scheduleSeenMark() {
    _seenTimer?.cancel();
    _seenTimer = Timer(_seenDelay, () {
      if (!mounted || _insights.isEmpty) return;
      _markSeen(_insights.map((insight) => insight.id));
    });
  }

  void _markSeen(Iterable<String> ids) {
    ref.read(bellSeenProvider.notifier).markSeen(ids);
    _notifyBoth();
  }

  /// Mutates panel-related state and refreshes both the bell and the sheet.
  void _notifyBoth() {
    if (mounted) setState(() {});
    _sheetSetState?.call(() {});
  }

  void _dismissInsight(ProactiveInsight insight) {
    if (_pendingDismissals.containsKey(insight.id)) return;

    // Optimistically hide the row; the server call happens after the undo
    // window closes (web parity).
    _notifyBothWith(() {
      _insights = _insights
          .where((item) => item.id != insight.id)
          .toList(growable: false);
    });

    final timer = Timer(_undoWindow, () {
      _pendingDismissals.remove(insight.id);
      _sendDismiss(insight);
    });
    _pendingDismissals[insight.id] = timer;

    showAppToast(
      context,
      'Bildirim kapatıldı.',
      actionLabel: 'Geri al',
      onAction: () {
        final pending = _pendingDismissals.remove(insight.id);
        pending?.cancel();
        _notifyBothWith(() {
          if (!_insights.any((item) => item.id == insight.id)) {
            _insights = [insight, ..._insights];
          }
        });
      },
    );
  }

  void _notifyBothWith(void Function() mutation) {
    mutation();
    _notifyBoth();
  }

  Future<void> _sendDismiss(ProactiveInsight insight) async {
    try {
      await ref.read(insightServiceProvider).dismiss(insight.id);
    } catch (_) {
      if (!mounted) return;
      // Restore the insight so the user sees it again (web parity).
      _notifyBothWith(() {
        if (!_insights.any((item) => item.id == insight.id)) {
          _insights = [insight, ..._insights];
        }
      });
      showAppToast(context, 'Bildirim kapatılamadı, tekrar dener misin?');
    }
  }

  Future<void> _openPanel() async {
    setState(() => _sheetOpen = true);
    _scheduleSeenMark();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          _sheetSetState = setSheetState;
          return _buildPanel(sheetContext);
        },
      ),
    );
    _sheetOpen = false;
    _seenTimer?.cancel();
    _sheetSetState = null;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // Reload when the effective profile changes (parent ↔ child switch).
    ref.listen<String?>(
      sessionProvider.select(
        (state) => state.activeProfileUser?.id ?? state.user?.id,
      ),
      (previous, next) {
        if (previous != next) _load();
      },
    );

    final seen = ref.watch(bellSeenProvider);
    final unseenCount =
        _insights.where((insight) => !seen.contains(insight.id)).length;

    return Badge(
      isLabelVisible: unseenCount > 0,
      label: Text(unseenCount > 9 ? '9+' : '$unseenCount'),
      child: IconButton(
        tooltip: 'Bildirimler',
        onPressed: _openPanel,
        icon: const Icon(Icons.notifications_outlined),
      ),
    );
  }

  Widget _buildPanel(BuildContext sheetContext) {
    final scheme = Theme.of(sheetContext).colorScheme;
    final seen = ref.read(bellSeenProvider);
    final items = _insights.take(_panelLimit).toList(growable: false);
    final unseenCount =
        _insights.where((insight) => !seen.contains(insight.id)).length;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(sheetContext).size.height * 0.78,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Eyebrow('Bildirim merkezi'),
                        const SizedBox(height: 4),
                        Text(
                          'Koç notları',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_loading)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  if (unseenCount > 0)
                    TextButton(
                      onPressed: () => _markSeen(_insights.map((i) => i.id)),
                      child: const Tooltip(
                        message: 'Tümünü okundu işaretle',
                        child: Text('Tümü okundu'),
                      ),
                    ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: scheme.error,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              if (_insights.isEmpty && !_loading)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: scheme.outline),
                    color: scheme.onSurface.withValues(alpha: 0.03),
                  ),
                  child: Text(
                    'Açık bildirim yok. Koç yeni bir içgörü bulduğunda burada görünür.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: scheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) => _buildPanelItem(
                      sheetContext,
                      items[index],
                      unseen: !seen.contains(items[index].id),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPanelItem(
    BuildContext sheetContext,
    ProactiveInsight insight, {
    required bool unseen,
  }) {
    final scheme = Theme.of(sheetContext).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: unseen
              ? scheme.primary.withValues(alpha: 0.45)
              : scheme.outline.withValues(alpha: 0.7),
        ),
        color: unseen
            ? scheme.primary.withValues(alpha: 0.05)
            : scheme.onSurface.withValues(alpha: 0.03),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        color: scheme.surface.withValues(alpha: 0.85),
                      ),
                      child: Text(
                        '${_bellSeverityLabel(insight.severity)} · ${formatDateTimeTr(insight.createdAt)}',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.3,
                          color: scheme.onSurface.withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      insight.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                        color: scheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Bildirimi kapat',
                onPressed: () => _dismissInsight(insight),
                icon: Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: scheme.onSurface.withValues(alpha: 0.55),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            insight.content,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: scheme.onSurface.withValues(alpha: 0.65),
            ),
          ),
          const SizedBox(height: 6),
          TextButton(
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () {
              Navigator.pop(sheetContext);
              context.push(_routeForInsight(insight));
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  insight.actionLabel ?? 'Detaya bak',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.open_in_new_rounded, size: 13),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
