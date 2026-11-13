import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_client.dart';
import '../../core/format/tl_format.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/ledger_widgets.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import 'chat_screen.dart';

/// Sohbet geçmişi — `/chat/history` counterpart: list, resume, delete.
class ChatHistoryScreen extends StatefulWidget {
  const ChatHistoryScreen({super.key});

  @override
  State<ChatHistoryScreen> createState() => _ChatHistoryScreenState();
}

class _ChatHistoryScreenState extends State<ChatHistoryScreen> {
  List<ConversationListItem>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await context.read<AppState>().api.requestJson(
            '/api/conversations',
            fromJson: (j) => (j as List)
                .map((e) => ConversationListItem.fromJson(
                    Map<String, dynamic>.from(e)))
                .toList(),
          );
      if (mounted) setState(() => _items = items);
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.detail);
    }
  }

  Future<void> _delete(ConversationListItem c) async {
    try {
      await context.read<AppState>().api.requestJson<void>(
          '/api/conversations/${c.id}',
          method: 'DELETE',
          fromJson: (_) {});
      _load();
    } on ApiError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.detail)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Sohbet Geçmişi')),
      body: _items == null
          ? Center(
              child: _error != null
                  ? Text(_error!,
                      style: TextStyle(color: palette.destructive))
                  : const CircularProgressIndicator(),
            )
          : _items!.isEmpty
              ? const EmptyLedger(
                  icon: Icons.chat_bubble_outline_rounded,
                  title: 'Geçmiş sohbet yok',
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _items!.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final c = _items![i];
                      return LedgerCard(
                        ledgerLines: false,
                        onTap: () => Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) =>
                                ChatScreen(conversationId: c.id),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.chat_bubble_outline,
                                color: palette.primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c.preview ?? 'Sohbet',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5),
                                  ),
                                  Text(
                                    '${c.messageCount} mesaj'
                                    '${c.lastMessageAt != null ? ' · ${formatDateTimeTR(c.lastMessageAt)}' : ''}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: palette.mutedForeground,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.delete_outline,
                                  size: 19, color: palette.destructive),
                              onPressed: () => _delete(c),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
