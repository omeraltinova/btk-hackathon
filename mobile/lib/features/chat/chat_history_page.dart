import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../data/api_client.dart';
import '../../data/local_state.dart';
import '../../data/models.dart';
import '../../data/services.dart';
import '../../data/session.dart';
import '../../shared/widgets.dart';
import 'chat_message.dart';

/// Sohbet geçmişi — list past conversations, read their messages (incl. tool
/// rows), continue a conversation in /chat, delete conversations.
class ChatHistoryPage extends ConsumerStatefulWidget {
  const ChatHistoryPage({super.key});

  @override
  ConsumerState<ChatHistoryPage> createState() => _ChatHistoryPageState();
}

class _ChatHistoryPageState extends ConsumerState<ChatHistoryPage> {
  List<ConversationListItem> _conversations = [];
  bool _loading = true;
  String? _error;
  String? _selectedId;
  ConversationMessages? _detail;
  bool _detailLoading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ref.read(conversationServiceProvider).list();
      if (!mounted) return;
      setState(() {
        _conversations = list;
        _loading = false;
        if (_selectedId == null && list.isNotEmpty) {
          _selectedId = list.first.id;
          _loadDetail(list.first.id);
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e is ApiException
              ? e.detail
              : 'Geçmiş sohbetler yüklenemedi.';
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadDetail(String id) async {
    setState(() {
      _detailLoading = true;
      _detail = null;
    });
    try {
      final thread = await ref.read(conversationServiceProvider).messages(id);
      if (mounted) {
        setState(() {
          _detail = thread;
          _detailLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _detailLoading = false);
    }
  }

  Future<void> _delete(ConversationListItem conversation) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sohbeti sil'),
        content: const Text(
            'Bu sohbeti kalıcı olarak silmek istediğine emin misin?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref
          .read(conversationServiceProvider)
          .delete(conversation.id);
      if (!mounted) return;
      final activeId = ref.read(activeConversationIdProvider);
      if (activeId == conversation.id) {
        ref.read(activeConversationIdProvider.notifier).clear();
      }
      setState(() {
        _conversations.removeWhere((c) => c.id == conversation.id);
        if (_selectedId == conversation.id) {
          _selectedId = _conversations.isEmpty ? null : _conversations.first.id;
          _detail = null;
          if (_selectedId != null) _loadDetail(_selectedId!);
        }
      });
    } catch (e) {
      if (mounted) {
        showAppToast(
            context, e is ApiException ? e.detail : 'Sohbet silinemedi.');
      }
    }
  }

  void _continueConversation(ConversationListItem conversation) {
    ref
        .read(activeConversationIdProvider.notifier)
        .rememberActiveConversationId(conversation.id);
    context.push('/chat');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    ref.listen(sessionProvider.select((s) => s.effectiveUser.id),
        (_, __) => _load());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Eyebrow('Koç ile arşiv'),
                    Text(
                      'Sohbet geçmişin',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              StampChip('${_conversations.length} sohbet'),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: _selectedId == null
                    ? null
                    : () {
                        final conversation = _conversations
                            .where((c) => c.id == _selectedId)
                            .firstOrNull;
                        if (conversation != null) {
                          _continueConversation(conversation);
                        }
                      },
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: const Text('Bu sohbeti sürdür'),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            'Bu arşiv yalnızca aktif profilindir. Çocuk sohbetleri için önce aile sayfasından o profile geç.',
            style: TextStyle(
              fontSize: 11.5,
              color: scheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: Text('Yükleniyor...'))
              : _error != null
                  ? Center(
                      child: ErrorBanner(message: _error!, onRetry: _load))
                  : _conversations.isEmpty
                      ? const Center(
                          child: EmptyState(
                            title: 'Henüz sohbet yok',
                            description:
                                'Koçla ilk konuştuğunda burada kısa bir satır olarak görünür.',
                          ),
                        )
                      : Row(
                          children: [
                            SizedBox(
                              width: 190,
                              child: ListView.builder(
                                itemCount: _conversations.length,
                                itemBuilder: (context, index) {
                                  final conversation = _conversations[index];
                                  final selected =
                                      conversation.id == _selectedId;
                                  return ListTile(
                                    selected: selected,
                                    dense: true,
                                    title: Text(
                                      formatDateTimeTr(
                                          conversation.lastMessageAt ??
                                              conversation.startedAt),
                                      style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700),
                                    ),
                                    subtitle: Text(
                                      '${conversation.messageCount} mesaj · ${conversation.preview ?? 'Sohbet başlığı yok'}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                    trailing: IconButton(
                                      tooltip: 'Sohbeti sil',
                                      icon: const Icon(Icons.delete_outline,
                                          size: 18),
                                      onPressed: () => _delete(conversation),
                                    ),
                                    onTap: () {
                                      setState(() => _selectedId = conversation.id);
                                      _loadDetail(conversation.id);
                                    },
                                  );
                                },
                              ),
                            ),
                            const VerticalDivider(width: 1),
                            Expanded(child: _detailView(scheme)),
                          ],
                        ),
        ),
      ],
    );
  }

  Widget _detailView(ColorScheme scheme) {
    if (_detailLoading) {
      return const Center(child: Text('Mesajlar yükleniyor...'));
    }
    if (_selectedId == null) {
      return const Center(child: Text('Soldaki bir sohbeti seç.'));
    }
    final detail = _detail;
    if (detail == null || detail.messages.isEmpty) {
      return const Center(child: Text('Bu sohbette mesaj yok.'));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  detail.messages
                          .where((m) => m.role == 'user')
                          .firstOrNull
                          ?.content ??
                      'Sohbet detayı',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              StampChip('${detail.messageCount} mesaj'),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            itemCount: detail.messages.length,
            itemBuilder: (context, index) {
              final message = detail.messages[index];
              // History view shows tool rows explicitly (unlike live chat).
              if (message.role == 'tool') {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Icon(Icons.build_outlined,
                          size: 14,
                          color: scheme.onSurface.withValues(alpha: 0.5)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Araç · ${message.toolName ?? ''}',
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                      Text(
                        formatDateTimeTr(message.createdAt),
                        style: TextStyle(
                          fontSize: 10.5,
                          color: scheme.onSurface.withValues(alpha: 0.45),
                        ),
                      ),
                    ],
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: ChatBubble(
                  message: ChatUiMessage(
                    id: message.id,
                    role: message.role == 'user' ? 'user' : 'assistant',
                    content: message.content,
                    attachments: message.attachments,
                  ),
                  onReadAloud: (_) {},
                  onDownloadReport: (_) async {},
                  onApprove: (_) {},
                  onReject: (_) {},
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
