import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/tr_format.dart';
import '../../core/theme/app_colors.dart';
import '../../data/api_client.dart';
import '../../data/models/domain.dart';
import '../../providers/data_providers.dart';
import '../../providers/providers.dart';
import '../../widgets/common.dart';

/// Sohbet geçmişi: list conversations, open one in /chat, delete.
class ChatHistoryScreen extends ConsumerWidget {
  const ChatHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LedgerPalette p = context.palette;
    final AsyncValue<List<ConversationListItem>> conversations =
        ref.watch(conversationsProvider);

    return Scaffold(
      backgroundColor: p.background,
      body: RefreshIndicator(
        color: p.primary,
        backgroundColor: p.card,
        onRefresh: () async => bumpDataVersion(ref),
        child: conversations.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object e, StackTrace st) => ListView(
            children: [
              const SizedBox(height: 80),
              ErrorState(
                message: e is ApiException ? e.detail : 'Sohbet geçmişi yüklenemedi.',
                onRetry: () => bumpDataVersion(ref),
              ),
            ],
          ),
          data: (List<ConversationListItem> list) {
            if (list.isEmpty) {
              return ListView(
                children: [
                  const SizedBox(height: 80),
                  EmptyState(
                    icon: Icons.history,
                    title: 'Henüz sohbet yok',
                    message: 'Koçunla ilk sohbetini başlat; geçmişin burada birikecek.',
                    actionLabel: 'Sohbete git',
                    onAction: () => context.go('/chat'),
                  ),
                ],
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                for (final ConversationListItem item in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: HardShadowCard(
                      padding: EdgeInsets.zero,
                      shadowColor: p.border,
                      onTap: () => context.go('/chat?sohbet=${item.id}'),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: p.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(Icons.chat_bubble_outline, size: 18, color: p.primary),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.preview ?? 'Sohbet',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: p.foreground,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${TrFormat.date(item.startedAt)} • '
                                    '${item.messageCount} mesaj',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: p.mutedForeground,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuButton<String>(
                              icon: Icon(Icons.more_vert, size: 20, color: p.mutedForeground),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              onSelected: (String action) async {
                                if (action == 'open') {
                                  context.go('/chat?sohbet=${item.id}');
                                } else if (action == 'delete') {
                                  await _confirmDelete(context, ref, item);
                                }
                              },
                              itemBuilder: (BuildContext context) => const [
                                PopupMenuItem(value: 'open', child: Text('Sohbete devam et')),
                                PopupMenuItem(value: 'delete', child: Text('Sohbeti sil')),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    ConversationListItem item,
  ) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Sohbeti sil'),
        content: const Text('Bu sohbet ve tüm mesajları kalıcı olarak silinecek. Devam edelim mi?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Vazgeç')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: context.palette.destructive),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(conversationRepoProvider).delete(item.id);
      bumpDataVersion(ref);
      if (context.mounted) showToast(context, 'Sohbet silindi');
    } on ApiException catch (e) {
      if (context.mounted) showToast(context, e.detail, error: true);
    }
  }
}
