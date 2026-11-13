import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/ledger_widgets.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';

/// Proactive-insights panel — mobile counterpart of the web notification
/// drawer. Bell opens this sheet; supports refresh + per-insight dismiss.
class InsightsSheet extends StatefulWidget {
  const InsightsSheet({super.key});

  @override
  State<InsightsSheet> createState() => _InsightsSheetState();
}

class _InsightsSheetState extends State<InsightsSheet> {
  List<ProactiveInsight>? _insights;
  String? _error;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final list = await context.read<AppState>().api.requestJson(
            '/api/insights',
            fromJson: (j) => (j as List)
                .map((e) =>
                    ProactiveInsight.fromJson(Map<String, dynamic>.from(e)))
                .toList(),
          );
      if (mounted) setState(() => _insights = list);
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.detail);
    }
  }

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    try {
      await context.read<AppState>().api.requestJson<void>(
            '/api/insights/refresh',
            method: 'POST',
            fromJson: (_) {},
          );
      await _load();
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.detail);
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _dismiss(ProactiveInsight insight) async {
    try {
      await context.read<AppState>().api.requestJson<void>(
            '/api/insights/${insight.id}/dismiss',
            method: 'PATCH',
            fromJson: (_) {},
          );
      await _load();
    } on ApiError {
      // Keep the row on failure.
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final items = _insights ?? const <ProactiveInsight>[];
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scrollController) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Bildirimler',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                IconButton(
                  onPressed: _refreshing ? null : _refresh,
                  icon: _refreshing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded),
                  tooltip: 'Analizleri yenile',
                ),
              ],
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                _error!,
                style: TextStyle(color: palette.destructive, fontSize: 12.5),
              ),
            ),
          Expanded(
            child: _insights == null
                ? const Center(child: CircularProgressIndicator())
                : items.isEmpty
                    ? const EmptyLedger(
                        icon: Icons.notifications_none_rounded,
                        title: 'Şimdilik bildirim yok',
                        message:
                            'Koç, verilerinde dikkat çeken bir şey bulduğunda burada listeler.',
                      )
                    : ListView.separated(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: items.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: 10),
                        itemBuilder: (context, i) {
                          final insight = items[i];
                          return LedgerCard(
                            ledgerLines: false,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    StatusChip(
                                      switch (insight.severity) {
                                        'critical' => 'Kritik',
                                        'warning' => 'Uyarı',
                                        _ => 'Bilgi',
                                      },
                                      severity: insight.severity,
                                    ),
                                    const Spacer(),
                                    if (insight.isDismissed)
                                      Text(
                                        'Kapatıldı',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: palette.mutedForeground,
                                        ),
                                      )
                                    else
                                      IconButton(
                                        visualDensity:
                                            VisualDensity.compact,
                                        icon: const Icon(Icons.close,
                                            size: 16),
                                        onPressed: () =>
                                            _dismiss(insight),
                                        tooltip: 'Kapat',
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  insight.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  insight.content,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: palette.mutedForeground,
                                    height: 1.4,
                                  ),
                                ),
                                if (insight.actionLabel != null) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    '→ ${insight.actionLabel}',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: palette.primary,
                                    ),
                                  ),
                                ],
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
