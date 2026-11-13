import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../data/api_client.dart';
import '../../data/models/domain.dart';
import '../../providers/data_providers.dart';
import '../../providers/providers.dart';
import '../../widgets/common.dart';

/// Bildirim merkezi: zil ikonu, okunmamış insight sayısı ve açılır panel.
/// Kapatma mevcut PATCH /api/insights/{id}/dismiss'i kullanır.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LedgerPalette p = context.palette;
    final AsyncValue<List<ProactiveInsight>> insights = ref.watch(insightsProvider);
    final int unread = (insights.valueOrNull ?? const <ProactiveInsight>[])
        .where((ProactiveInsight i) => !i.isDismissed)
        .length;

    return IconButton(
      tooltip: 'Bildirimler',
      onPressed: () => _openPanel(context, ref),
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text('$unread'),
        backgroundColor: p.destructive,
        textStyle: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white),
        child: Icon(
          unread > 0 ? Icons.notifications : Icons.notifications_none,
          size: 22,
        ),
      ),
    );
  }

  void _openPanel(BuildContext context, WidgetRef ref) {
    final LedgerPalette p = context.palette;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.55,
        minChildSize: 0.35,
        maxChildSize: 0.9,
        builder: (BuildContext context, ScrollController scrollController) => Container(
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: p.border)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 10),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: p.border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.notifications_outlined, size: 20, color: p.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Bildirimler',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: p.foreground,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        try {
                          await ref.read(insightRepoProvider).refresh();
                          bumpDataVersion(ref);
                        } on ApiException {
                          // refresh errors surface on next load
                        }
                      },
                      child: const Text('Yenile'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ref.watch(insightsProvider).when(
                      loading: () => const Center(child: CircularProgressIndicator()),
                      error: (Object e, StackTrace st) => ErrorState(
                        message: e is ApiException ? e.detail : 'Bildirimler yüklenemedi.',
                        onRetry: () => bumpDataVersion(ref),
                      ),
                      data: (List<ProactiveInsight> list) {
                        final List<ProactiveInsight> active =
                            list.where((ProactiveInsight i) => !i.isDismissed).toList();
                        if (active.isEmpty) {
                          return ListView(
                            controller: scrollController,
                            children: const [
                              SizedBox(height: 40),
                              EmptyState(
                                icon: Icons.notifications_off_outlined,
                                title: 'Yeni bildirim yok',
                                message: 'Koçun önemli bir şey gördüğünde burada haber verir.',
                              ),
                            ],
                          );
                        }
                        return ListView.builder(
                          controller: scrollController,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: active.length,
                          itemBuilder: (BuildContext context, int index) {
                            final ProactiveInsight insight = active[index];
                            final Color severityColor = switch (insight.severity) {
                              'warning' => p.accent,
                              'critical' => p.destructive,
                              _ => p.primary,
                            };
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: p.muted.withValues(alpha: 0.3),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: p.border.withValues(alpha: 0.7)),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: Icon(
                                        switch (insight.severity) {
                                          'warning' => Icons.warning_amber_rounded,
                                          'critical' => Icons.error_outline,
                                          _ => Icons.auto_awesome,
                                        },
                                        size: 16,
                                        color: severityColor,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            insight.title,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: p.foreground,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            insight.content,
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: p.mutedForeground,
                                              height: 1.4,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    InkWell(
                                      onTap: () async {
                                        try {
                                          await ref.read(insightRepoProvider).dismiss(insight.id);
                                          bumpDataVersion(ref);
                                        } on ApiException catch (e) {
                                          if (context.mounted) {
                                            showToast(context, e.detail, error: true);
                                          }
                                        }
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.all(4),
                                        child: Icon(Icons.close, size: 15, color: p.mutedForeground),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
