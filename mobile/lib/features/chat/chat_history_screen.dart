import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format/datetime_tr.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../state/app_state.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';
import '../../widgets/charts/chat_chart_widget.dart';

class ChatHistoryScreen extends StatefulWidget {
  const ChatHistoryScreen({super.key});

  @override
  State<ChatHistoryScreen> createState() => _ChatHistoryScreenState();
}

class _ChatHistoryScreenState extends State<ChatHistoryScreen> {
  List<ConversationListItem> _conversations = const [];
  bool _loading = true;
  String? _error;
  int _lastRevision = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = context.watch<AppState>();
    if (_lastRevision != appState.dataRevision) {
      _lastRevision = appState.dataRevision;
      unawaited(_loadConversations());
    }
  }

  Future<void> _loadConversations() async {
    final appState = context.read<AppState>();
    if (!appState.isAuthenticated) return;
    if (_conversations.isEmpty && mounted) setState(() => _loading = true);

    try {
      final list = await appState.api.get<List<ConversationListItem>>(
        '/api/conversations?limit=50',
        (json) => (json as List)
            .map((e) => ConversationListItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
      if (!mounted) return;
      setState(() {
        _conversations = list;
        _loading = false;
        _error = null;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err is ApiError ? err.detail : 'Sohbet geçmişi yüklenemedi.';
        _loading = false;
      });
    }
  }

  Future<void> _deleteConversation(ConversationListItem conv) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sohbeti sil?'),
        content: const Text('Bu konuşma geçmişten kalıcı olarak silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final appState = context.read<AppState>();
    try {
      await appState.api.delete('/api/conversations/${conv.id}');
      if (appState.store.readActiveConversationId() == conv.id) {
        await appState.store.writeActiveConversationId(null);
      }
      await _loadConversations();
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err is ApiError ? err.detail : 'Sohbet silinemedi.')),
        );
      }
    }
  }

  Future<void> _resumeConversation(String id) async {
    final appState = context.read<AppState>();
    await appState.store.writeActiveConversationId(id);
    appState.notifyDataChanged();
    appState.navigateTo(AppRoute.chat);
  }

  Future<void> _openConversationSheet(ConversationListItem conv) async {
    final appState = context.read<AppState>();
    ConversationMessages? detail;
    String? err;
    bool busy = true;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: context.ledger.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) {
          if (busy && detail == null && err == null) {
            unawaited(() async {
              try {
                final d = await appState.api.get<ConversationMessages>(
                  '/api/conversations/${conv.id}/messages?limit=200',
                  (json) => ConversationMessages.fromJson(Map<String, dynamic>.from(json as Map)),
                );
                if (sheetCtx.mounted) {
                  setModalState(() {
                    detail = d;
                    busy = false;
                  });
                }
              } catch (e) {
                if (sheetCtx.mounted) {
                  setModalState(() {
                    err = e is ApiError ? e.detail : 'Mesajlar alınamadı.';
                    busy = false;
                  });
                }
              }
            }());
          }

          final palette = context.ledger;
          final messages = (detail?.messages ?? const <ConversationMessageDto>[])
              .where((m) => m.role != 'tool')
              .toList();

          return DraggableScrollableSheet(
            initialChildSize: 0.78,
            minChildSize: 0.45,
            maxChildSize: 0.94,
            expand: false,
            builder: (_, scrollCtrl) => Padding(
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
                            const Eyebrow('Arşiv sohbet'),
                            const SizedBox(height: 3),
                            Text(
                              formatDateTimeTR(conv.lastMessageAt ?? conv.startedAt),
                              style: context.displayStyle(size: 18),
                            ),
                          ],
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () {
                          Navigator.of(sheetCtx).pop();
                          unawaited(_resumeConversation(conv.id));
                        },
                        icon: const Icon(Icons.play_arrow_rounded, size: 17),
                        label: const Text('Devam et'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: busy
                        ? const Center(child: CircularProgressIndicator())
                        : err != null
                            ? ErrorBanner(message: err!)
                            : ListView.separated(
                                controller: scrollCtrl,
                                itemCount: messages.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 10),
                                itemBuilder: (_, i) {
                                  final m = messages[i];
                                  final isUser = m.role == 'user';
                                  final attachments = chatAttachmentsFromHistory(
                                    m.attachments,
                                    idPrefix: '${m.id}-',
                                  );
                                  return Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: isUser
                                          ? palette.primary.withValues(alpha: 0.12)
                                          : palette.background.withValues(alpha: 0.75),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: palette.border.withValues(alpha: 0.6)),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          isUser ? 'Sen' : 'Cüzdan Koçu',
                                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            color: isUser ? palette.primary : palette.mutedForeground,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        SelectableText(m.content),
                                        for (final att in attachments)
                                          if (att is ChatChartAttachment) ChatChartWidget(spec: att.spec),
                                      ],
                                    ),
                                  );
                                },
                              ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final palette = context.ledger;

    return RefreshIndicator(
      onRefresh: _loadConversations,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          if (_error != null) ...[
            ErrorBanner(message: _error!, onDismiss: () => setState(() => _error = null)),
            const SizedBox(height: 12),
          ],
          LedgerSheet(
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Eyebrow('Konuşma arşivi'),
                      SizedBox(height: 4),
                      Text('Önceki koç sohbetlerin'),
                    ],
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: () {
                    unawaited(appState.store.writeActiveConversationId(null));
                    appState.navigateTo(AppRoute.chat);
                  },
                  icon: const Icon(Icons.add_comment_outlined, size: 17),
                  label: const Text('Yeni sohbet'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_loading && _conversations.isEmpty)
            const Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())
          else if (_conversations.isEmpty)
            LedgerSheet(
              child: Text(
                'Henüz kayıtlı sohbet geçmişi yok.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
              ),
            )
          else
            for (final conv in _conversations) ...[
              LedgerSheet(
                child: InkWell(
                  onTap: () => _openConversationSheet(conv),
                  borderRadius: BorderRadius.circular(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              formatDateTimeTR(conv.lastMessageAt ?? conv.startedAt),
                              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                color: palette.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          StampLabel(text: '${conv.messageCount} mesaj'),
                          IconButton(
                            tooltip: 'Sil',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _deleteConversation(conv),
                            icon: const Icon(Icons.delete_outline_rounded, size: 18),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        conv.preview?.trim().isNotEmpty == true ? conv.preview! : 'Sohbet kaydı',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            onPressed: () => _resumeConversation(conv.id),
                            icon: const Icon(Icons.forum_outlined, size: 16),
                            label: const Text('Sohbete devam et'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}
