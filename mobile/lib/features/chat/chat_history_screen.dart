import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/widgets/app_toast.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/features/chat/widgets/chat_chart_card.dart';
import 'package:cuzdan_kocu/features/chat/widgets/chat_message_bubble.dart';
import 'package:cuzdan_kocu/features/chat/widgets/report_download_card.dart';
import 'package:cuzdan_kocu/models/chat_models.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:cuzdan_kocu/state/chat_controller.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Conversation History screen (`/chat/history`) matching `ChatHistoryClient.tsx`.
class ChatHistoryScreen extends ConsumerStatefulWidget {
  const ChatHistoryScreen({super.key});

  @override
  ConsumerState<ChatHistoryScreen> createState() => _ChatHistoryScreenState();
}

class _ChatHistoryScreenState extends ConsumerState<ChatHistoryScreen> {
  List<ConversationListItem> _conversations = const <ConversationListItem>[];
  String? _selectedId;
  ConversationMessagesModel? _thread;
  bool _loadingList = true;
  bool _loadingMessages = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_loadList);
  }

  Future<void> _loadList() async {
    setState(() {
      _loadingList = true;
      _error = null;
    });
    try {
      final raw = await ref
          .read(apiClientProvider)
          .getJson('/api/conversations');
      final list = (raw as List<dynamic>? ?? const <dynamic>[])
          .map((e) => ConversationListItem.fromJson(e as Map<String, dynamic>))
          .toList();
      setState(() {
        _conversations = list;
        _selectedId = list.isNotEmpty ? list.first.id : null;
        _loadingList = false;
      });
      if (_selectedId != null) {
        await _loadMessages(_selectedId!);
      } else {
        setState(() => _thread = null);
      }
    } catch (_) {
      setState(() {
        _loadingList = false;
        _error = 'Geçmiş sohbetler yüklenemedi.';
      });
    }
  }

  Future<void> _loadMessages(String id) async {
    setState(() {
      _selectedId = id;
      _loadingMessages = true;
      _error = null;
    });
    try {
      final raw = await ref
          .read(apiClientProvider)
          .getJson('/api/conversations/$id/messages');
      final thread = ConversationMessagesModel.fromJson(
        raw as Map<String, dynamic>,
      );
      if (mounted) {
        setState(() {
          _thread = thread;
          _loadingMessages = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadingMessages = false;
          _error = 'Sohbet mesajları yüklenemedi.';
        });
      }
    }
  }

  Future<void> _resume(String id) async {
    await ref.read(chatProvider.notifier).resumeConversation(id);
    if (mounted) context.go('/chat');
  }

  Future<void> _deleteConversation(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sohbeti sil'),
        content: const Text(
          'Bu sohbeti kalıcı olarak silmek istediğine emin misin?',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ctx.colors.destructive,
              foregroundColor: ctx.colors.destructiveForeground,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref.read(apiClientProvider).deleteJson('/api/conversations/$id');
      final store = ref.read(localStoreProvider);
      if (store.readActiveConversationId() == id) {
        await store.clearActiveConversationId();
      }
      final next = _conversations.where((c) => c.id != id).toList();
      setState(() {
        _conversations = next;
        if (_selectedId == id) {
          _selectedId = next.isNotEmpty ? next.first.id : null;
          _thread = null;
        }
      });
      if (_selectedId != null) {
        await _loadMessages(_selectedId!);
      }
      if (mounted) showAppToast(context, 'Sohbet silindi.');
    } catch (_) {
      if (mounted) {
        showAppToast(context, 'Sohbet silinemedi.', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    ref.listen<int>(authProvider.select((s) => s.profileVersion), (_, _) {
      _loadList();
    });

    final selectedConv = _conversations
        .where((item) => item.id == _selectedId)
        .firstOrNull;

    return RefreshIndicator(
      onRefresh: _loadList,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: <Widget>[
          LedgerSheet(
            padding: const EdgeInsets.fromLTRB(32, 18, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      'KOÇ İLE ARŞİV',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const Spacer(),
                    ActiveBadge(text: '${_conversations.length} sohbet'),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Sohbet geçmişin',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'Bu arşiv yalnızca aktif profilindir. Çocuk sohbetleri için önce aile sayfasından o profile geç.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    if (_selectedId != null)
                      FilledButton.icon(
                        onPressed: () => _resume(_selectedId!),
                        icon: const Icon(LucideIcons.play, size: 15),
                        label: const Text('Bu sohbeti sürdür'),
                      ),
                    OutlinedButton.icon(
                      onPressed: () => context.go('/chat'),
                      icon: const Icon(LucideIcons.arrowLeft, size: 15),
                      label: const Text('Sohbete dön'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 12),
            ErrorCallout(message: _error!),
          ],
          const SizedBox(height: 16),
          Text('SOHBETLER', style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 8),
          if (_loadingList)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_conversations.isEmpty)
            LedgerCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Henüz sohbet yok',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Koçla ilk konuştuğunda burada kısa bir satır olarak görünür.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            )
          else ...<Widget>[
            for (final conv in _conversations) ...<Widget>[
              LedgerCard(
                onTap: () => _loadMessages(conv.id),
                padding: const EdgeInsets.all(13),
                backgroundColor: _selectedId == conv.id
                    ? c.primary.withValues(alpha: 0.08)
                    : c.card,
                borderColor: _selectedId == conv.id ? c.primary : c.border,
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Text(
                                formatDateTimeTR(
                                  conv.lastMessageAt ?? conv.startedAt,
                                ),
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(fontSize: 11.5),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: c.muted,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${conv.messageCount}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            (conv.preview?.trim().isNotEmpty ?? false)
                                ? conv.preview!.trim()
                                : 'Sohbet başlığı yok',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Bu sohbeti sürdür',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _resume(conv.id),
                      icon: Icon(LucideIcons.play, size: 16, color: c.primary),
                    ),
                    IconButton(
                      tooltip: 'Sohbeti sil',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _deleteConversation(conv.id),
                      icon: Icon(
                        LucideIcons.trash2,
                        size: 16,
                        color: c.destructive,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 14),
            ReceiptTapeCard(
              serrated: false,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'SEÇİLİ KAYIT',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                            Text(
                              (selectedConv?.preview?.trim().isNotEmpty ??
                                      false)
                                  ? selectedConv!.preview!.trim()
                                  : 'Sohbet detayı',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
                      if (_thread != null)
                        ActiveBadge(text: '${_thread!.messageCount} mesaj'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_loadingMessages)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (_thread == null)
                    Text(
                      'Bir sohbet seç.',
                      style: Theme.of(context).textTheme.bodySmall,
                    )
                  else if (_thread!.messages.isEmpty)
                    Text(
                      'Bu sohbette mesaj yok.',
                      style: Theme.of(context).textTheme.bodySmall,
                    )
                  else
                    for (final msg in _thread!.messages) ...<Widget>[
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: msg.role == 'user'
                              ? c.primary.withValues(alpha: 0.08)
                              : c.muted.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: c.border.withValues(alpha: 0.7),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                ActiveBadge(
                                  text: msg.role == 'user'
                                      ? 'Sen'
                                      : msg.role == 'assistant'
                                      ? 'Koç'
                                      : (msg.toolName != null
                                            ? 'Araç · ${msg.toolName}'
                                            : 'Araç'),
                                  backgroundColor: c.card,
                                  foregroundColor: c.foreground,
                                  borderColor: c.border,
                                ),
                                const Spacer(),
                                Text(
                                  formatDateTimeTR(msg.createdAt),
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(fontSize: 11),
                                ),
                              ],
                            ),
                            if (msg.content.trim().isNotEmpty) ...<Widget>[
                              const SizedBox(height: 8),
                              FormattedMessageContent(content: msg.content),
                            ],
                            for (final att in msg.attachments) ...<Widget>[
                              const SizedBox(height: 10),
                              switch (att) {
                                ChatChartAttachment() => ChatChartCard(
                                  spec: att.spec,
                                ),
                                ChatImageAttachment() => ChatImageCard(
                                  attachment: att,
                                ),
                                ChatReportAttachment() => ReportDownloadCard(
                                  attachment: att,
                                ),
                              },
                            ],
                          ],
                        ),
                      ),
                    ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
