import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/app_state.dart';
import '../core/auth_store.dart';
import '../core/formatters.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import 'shell.dart';

/// Browse / resume / delete past conversations (active profile only).
/// Web parity: `ChatHistoryClient` on `/chat/history`.
class ChatHistoryScreen extends StatefulWidget {
  const ChatHistoryScreen({super.key});

  @override
  State<ChatHistoryScreen> createState() => _ChatHistoryScreenState();
}

class _ChatHistoryScreenState extends State<ChatHistoryScreen> {
  bool _loading = true;
  String? _error;
  List<ConversationListItem> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await context
          .read<AuthStore>()
          .guard(() => context.read<AuthStore>().api.conversations());
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _delete(ConversationListItem item) async {
    final confirmed = await confirmDelete(
      context,
      title: 'Sohbet silinsin mi?',
      body: item.preview ?? 'Bu konuşma kalıcı olarak silinecek.',
    );
    if (!confirmed) return;
    try {
      // ignore: use_build_context_synchronously
      await context
          .read<AuthStore>()
          .api
          .deleteConversation(item.id);
      final active = await AppState.activeThreadId();
      if (active == item.id) {
        await AppState.saveActiveThreadId(null);
      }
      await _load();
    } on ApiError catch (e) {
      // ignore: use_build_context_synchronously
      showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const CkAppBar(title: 'Sohbet geçmişi'),
      body: _loading
          ? const LoadingView(label: 'Geçmiş yükleniyor…')
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : _items.isEmpty
                  ? const EmptyView(
                      icon: Icons.history,
                      title: 'Henüz sohbet yok',
                      body: 'Koçunla ilk sohbetini başlat!',
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _items.length,
                        itemBuilder: (context, index) {
                          final item = _items[index];
                          return Card(
                            margin:
                                const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: const Icon(
                                  Icons.chat_bubble_outline),
                              title: Text(
                                item.preview?.isNotEmpty == true
                                    ? item.preview!
                                    : 'Sohbet',
                                maxLines: 2,
                                overflow:
                                    TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight:
                                        FontWeight.w600),
                              ),
                              subtitle: Text(
                                  '${formatDateTR(item.startedAt)} · ${item.messageCount} mesaj'),
                              trailing: IconButton(
                                tooltip: 'Sohbeti sil',
                                icon: Icon(
                                    Icons.delete_outline,
                                    color:
                                        Theme.of(context)
                                            .colorScheme
                                            .error),
                                onPressed: () =>
                                    _delete(item),
                              ),
                              onTap: () => Navigator.of(context)
                                  .push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      _ThreadScreen(
                                          item: item),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}

class _ThreadScreen extends StatefulWidget {
  const _ThreadScreen({required this.item});

  final ConversationListItem item;

  @override
  State<_ThreadScreen> createState() => _ThreadScreenState();
}

class _ThreadScreenState extends State<_ThreadScreen> {
  bool _loading = true;
  String? _error;
  List<ConversationMessage> _messages = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final messages = await context
          .read<AuthStore>()
          .guard(() => context
              .read<AuthStore>()
              .api
              .conversationMessages(widget.item.id));
      if (!mounted) return;
      setState(() {
        _messages = messages;
        _loading = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  void _resume() {
    AppState.saveActiveThreadId(widget.item.id);
    Navigator.of(context).pop();
    Navigator.of(context).pop();
    context.read<AppState>().requestTab(3);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: CkAppBar(
        title: 'Sohbet detayı',
        actions: [
          FilledButton.tonal(
            onPressed: _resume,
            child: const Text('Bu sohbeti sürdür'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _loading
          ? const LoadingView(label: 'Mesajlar yükleniyor…')
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final message = _messages[index];
                    final isUser = message.role == 'user';
                    final badge = isUser
                        ? 'Sen'
                        : message.role == 'tool'
                            ? 'Araç · ${message.toolName ?? ''}'
                            : 'Koç';
                    return Container(
                      margin: EdgeInsets.only(
                        bottom: 10,
                        left: isUser ? 40 : 0,
                        right: isUser ? 0 : 12,
                      ),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isUser
                            ? scheme.primary
                            : scheme.surface,
                        borderRadius:
                            BorderRadius.circular(16),
                        border: isUser
                            ? null
                            : Border.all(
                                color: scheme.outline
                                    .withValues(alpha: 0.5)),
                      ),
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$badge · ${formatDateTimeTR(message.createdAt)}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isUser
                                  ? scheme.onPrimary
                                  : scheme.primary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            message.content,
                            style: TextStyle(
                              color: isUser
                                  ? scheme.onPrimary
                                  : null,
                              height: 1.45,
                            ),
                          ),
                          for (final attachment
                              in message.attachments)
                            Padding(
                              padding:
                                  const EdgeInsets.only(top: 6),
                              child: _HistoryAttachment(
                                  attachment: attachment),
                            ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}

class _HistoryAttachment extends StatelessWidget {
  const _HistoryAttachment({required this.attachment});

  final ConversationAttachment attachment;

  @override
  Widget build(BuildContext context) {
    switch (attachment.type) {
      case 'chart':
        final chart = attachment.chart;
        final data = chart?['data'];
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Theme.of(context)
                .colorScheme
                .surfaceContainerHighest
                .withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                (chart?['title'] as String?) ?? 'Grafik',
                style: const TextStyle(
                    fontWeight: FontWeight.w700),
              ),
              if (data is List)
                for (final point in data.take(8))
                  if (point is Map)
                    Text(
                        '• ${point['label']}: ${point['value_formatted'] ?? point['value']}'),
            ],
          ),
        );
      case 'image':
        if (attachment.imageUrl == null) {
          return const SizedBox.shrink();
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.network(
            attachment.imageUrl!,
            errorBuilder: (_, __, ___) =>
                const Text('Görsel yüklenemedi.'),
          ),
        );
      case 'report':
      default:
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Theme.of(context)
                .colorScheme
                .secondary
                .withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(Icons.description_outlined),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  attachment.title ??
                      attachment.filename ??
                      'Rapor',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        );
    }
  }
}
