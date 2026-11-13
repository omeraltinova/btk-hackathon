import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api/api_exception.dart';
import '../core/format/tl_format.dart';
import '../core/theme/app_palette.dart';
import '../models/insight.dart';
import '../state/app_state.dart';
import 'ledger.dart';

/// Bell + notification sheet backed by scoped `/api/insights`.
class NotificationBell extends StatefulWidget {
  const NotificationBell({
    super.key,
    required this.onOpenTransactions,
    required this.onOpenGoals,
    required this.onOpenDashboard,
  });

  final VoidCallback onOpenTransactions;
  final VoidCallback onOpenGoals;
  final VoidCallback onOpenDashboard;

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  List<ProactiveInsight> _insights = const [];
  bool _loading = false;
  String? _error;
  int _seenVersion = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bus = context.watch<RefreshBus>();
    if (bus.version != _seenVersion) {
      _seenVersion = bus.version;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final insights = await context.read<AppState>().api.insights();
      if (!mounted) return;
      setState(() {
        _insights = insights.where((i) => !i.isDismissed).toList();
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Koç notları yüklenemedi.';
        _loading = false;
      });
    }
  }

  Future<void> _openSheet() async {
    final palette = AppPalette.of(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.card,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.72,
              maxChildSize: 0.92,
              minChildSize: 0.4,
              builder: (context, scrollController) {
                return ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Bildirim merkezi',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall,
                              ),
                              Text(
                                'Koç notları ve hatırlatmalar',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Yenile',
                          onPressed: () async {
                            await _load();
                            setSheetState(() {});
                          },
                          icon: _loading
                              ? const SizedBox(
                                  width: 17,
                                  height: 17,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.refresh),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (_error != null) ErrorNote(_error!, onRetry: _load),
                    if (_insights.isEmpty && !_loading)
                      const EmptyState(
                        title: 'Yeni bildirim yok',
                        message: 'Koç, harcamalarında dikkat çeken bir durum olduğunda burada haber verir.',
                        icon: Icons.notifications_none,
                      )
                    else
                      ..._insights.map(
                        (insight) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _InsightCard(
                            insight: insight,
                            onDismiss: () async {
                              await _dismiss(insight);
                              setSheetState(() {});
                            },
                            onOpen: () {
                              Navigator.of(context).pop();
                              _navigate(insight);
                            },
                          ),
                        ),
                      ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  Future<void> _dismiss(ProactiveInsight insight) async {
    final state = context.read<AppState>();
    setState(
      () => _insights = _insights.where((i) => i.id != insight.id).toList(),
    );
    try {
      await state.api.dismissInsight(insight.id);
      if (!mounted) return;
      showAppSnack(
        context,
        'Bildirim kapatıldı.',
        action: SnackBarAction(
          label: 'Geri al',
          onPressed: () async {
            await state.api.refreshInsights();
            await _load();
          },
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _insights = [..._insights, insight]);
      showAppSnack(context, error.message);
    }
  }

  void _navigate(ProactiveInsight insight) {
    final type = insight.insightType;
    if (type == 'upcoming_recurring' || type == 'receipt_activity') {
      widget.onOpenTransactions();
    } else if (type.contains('goal') ||
        type == 'savings_opportunity' ||
        type == 'category_overspending' ||
        type == 'spending_spike') {
      widget.onOpenGoals();
    } else {
      widget.onOpenDashboard();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final count = _insights.length;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: 'Bildirim merkezi',
          onPressed: _openSheet,
          icon: const Icon(Icons.notifications_none),
        ),
        if (count > 0)
          Positioned(
            right: 4,
            top: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: palette.destructive,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                count > 9 ? '9+' : '$count',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: palette.destructiveForeground,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({
    required this.insight,
    required this.onDismiss,
    required this.onOpen,
  });

  final ProactiveInsight insight;
  final Future<void> Function() onDismiss;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final color = switch (insight.severity) {
      'critical' => palette.destructive,
      'warning' => palette.warning,
      _ => palette.primary,
    };
    return Container(
      padding: const EdgeInsets.all(13),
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
              StatusPill(label: insight.severityShortLabel, color: color),
              const SizedBox(width: 6),
              Text(
                TlFormat.dateTime(insight.createdAt),
                style: Theme.of(context).textTheme.labelSmall,
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Bildirimi kapat',
                visualDensity: VisualDensity.compact,
                onPressed: onDismiss,
                icon: const Icon(Icons.close, size: 17),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(insight.title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 3),
          Text(
            insight.content,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onOpen,
            icon: const Icon(Icons.arrow_forward, size: 14),
            label: Text(insight.actionLabel ?? 'Detaya bak'),
          ),
        ],
      ),
    );
  }
}
