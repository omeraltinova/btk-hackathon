import 'package:flutter/material.dart';

import '../core/api_service.dart';
import '../core/models.dart';
import '../widgets/common.dart';

class ChatHistoryScreen extends StatefulWidget {
  const ChatHistoryScreen({super.key, required this.api});
  final ApiService api;
  @override
  State<ChatHistoryScreen> createState() => _ChatHistoryScreenState();
}

class _ChatHistoryScreenState extends State<ChatHistoryScreen> {
  Future<List<ConversationItem>>? _future;

  @override
  void initState() {
    super.initState();
    _future = widget.api.conversations();
  }

  void _reload() => setState(() => _future = widget.api.conversations());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sohbet geçmişi')),
      body: FutureBuilder<List<ConversationItem>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const LoadingView();
          if (snap.hasError) return const ErrorView(message: 'Geçmiş sohbetler yüklenemedi.');
          final items = snap.data ?? [];
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView(padding: const EdgeInsets.all(16), children: [
              if (items.isEmpty) const EmptyView(title: 'Sohbet yok', body: 'Sohbet sekmesinden ilk mesajını yaz.'),
              for (final c in items)
                Card(
                  child: ListTile(
                    title: Text(c.preview ?? 'Sohbet'),
                    subtitle: Text('${c.messageCount} mesaj'),
                    onTap: () => _open(context, c.id),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete),
                      onPressed: () async {
                        final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(title: const Text('Bu sohbeti kalıcı olarak silmek ister misin?'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil'))]));
                        if (ok == true) {
                          await widget.api.deleteConversation(c.id);
                          _reload();
                        }
                      },
                    ),
                  ),
                ),
            ]),
          );
        },
      ),
    );
  }

  Future<void> _open(BuildContext context, String id) async {
    final msgs = await widget.api.conversationMessages(id);
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.9,
        builder: (_, ctrl) => ListView(controller: ctrl, padding: const EdgeInsets.all(16), children: [
          for (final m in msgs)
            ListTile(title: Text(m.content.isEmpty ? '…' : m.content), subtitle: Text(m.role)),
        ]),
      ),
    );
  }
}
