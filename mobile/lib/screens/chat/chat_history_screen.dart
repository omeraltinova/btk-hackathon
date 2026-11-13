// ignore_for_file: use_build_context_synchronously

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/api_exception.dart';
import '../../core/format/tl_format.dart';
import '../../core/theme/app_palette.dart';
import '../../models/chat.dart';
import '../../state/app_state.dart';
import '../../widgets/chat_chart.dart';
import '../../widgets/chat_markdown.dart';
import '../../widgets/ledger.dart';

class ChatHistoryScreen extends StatefulWidget {
  const ChatHistoryScreen({super.key});

  @override
  State<ChatHistoryScreen> createState() => _ChatHistoryScreenState();
}

class _ChatHistoryScreenState extends State<ChatHistoryScreen> {
  bool _loading = true;
  String? _error;
  List<ConversationListItem> _conversations = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final conversations = await context.read<AppState>().api.conversations(
        limit: 50,
      );
      if (!mounted) return;
      setState(() {
        _conversations = conversations;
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
        _error = 'Sohbet geçmişi yüklenemedi.';
        _loading = false;
      });
    }
  }

  Future<void> _delete(ConversationListItem item) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Sohbeti sil',
      message: 'Bu sohbeti kalıcı olarak silmek istediğine emin misin?',
      confirmLabel: 'Sil',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await context.read<AppState>().api.deleteConversation(item.id);
      if (!mounted) return;
      setState(
        () => _conversations = _conversations
            .where((c) => c.id != item.id)
            .toList(),
      );
      showAppSnack(context, 'Sohbet silindi.');
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message);
    }
  }

  Future<void> _open(ConversationListItem item) async {
    final resumeId = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => ConversationDetailScreen(conversation: item),
      ),
    );
    if (resumeId != null && mounted) {
      Navigator.of(context).pop(resumeId);
    }
  }

  void _resume(ConversationListItem item) {
    Navigator.of(context).pop(item.id);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sohbet geçmişi'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: LedgerBackground(
        child: SafeArea(
          child: _loading
              ? const LoadingBlock(label: 'Sohbetler yükleniyor...')
              : RefreshIndicator(
                  onRefresh: _load,
                  color: palette.primary,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                    children: [
                      const StampLabel('Koç ile arşiv', icon: Icons.history),
                      const SizedBox(height: 8),
                      Text(
                        'Sohbet geçmişin',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Arşiv aktif profile özeldir; bir sohbeti seçip kaldığın yerden sürdürebilirsin.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      if (_error != null) ...[
                        ErrorNote(_error!, onRetry: _load),
                        const SizedBox(height: 10),
                      ],
                      if (_conversations.isEmpty)
                        const EmptyState(
                          title: 'Henüz sohbet yok',
                          message: 'Koçla ilk konuşmanı başlat; burada arşivlenecek.',
                          icon: Icons.forum_outlined,
                        )
                      else
                        ..._conversations.map(
                          (item) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Container(
                              padding: const EdgeInsets.all(12),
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
                                      StatusPill(
                                        label: '${item.messageCount} mesaj',
                                        color: palette.primary,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        TlFormat.dateTime(
                                          item.lastMessageAt ?? item.startedAt,
                                        ),
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall,
                                      ),
                                      const Spacer(),
                                      IconButton(
                                        tooltip: 'Sohbeti sil',
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () => _delete(item),
                                        icon: Icon(
                                          Icons.delete_outline,
                                          size: 18,
                                          color: palette.destructive,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  InkWell(
                                    onTap: () => _open(item),
                                    child: Text(
                                      item.preview ?? 'Sohbet başlığı yok',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      TextButton.icon(
                                        onPressed: () => _open(item),
                                        icon: const Icon(
                                          Icons.visibility_outlined,
                                          size: 15,
                                        ),
                                        label: const Text('Aç'),
                                      ),
                                      const Spacer(),
                                      FilledButton.icon(
                                        onPressed: () => _resume(item),
                                        icon: const Icon(
                                          Icons.play_arrow,
                                          size: 16,
                                        ),
                                        label: const Text('Sürdür'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class ConversationDetailScreen extends StatefulWidget {
  const ConversationDetailScreen({super.key, required this.conversation});

  final ConversationListItem conversation;

  @override
  State<ConversationDetailScreen> createState() =>
      _ConversationDetailScreenState();
}

class _ConversationDetailScreenState extends State<ConversationDetailScreen> {
  bool _loading = true;
  String? _error;
  ConversationMessages? _messages;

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
      final messages = await context.read<AppState>().api.conversationMessages(
        widget.conversation.id,
      );
      if (!mounted) return;
      setState(() {
        _messages = messages;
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
        _error = 'Mesajlar yüklenemedi, tekrar dener misin?';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sohbet'),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(context).pop(widget.conversation.id),
            icon: const Icon(Icons.play_arrow, size: 16),
            label: const Text('Sürdür'),
          ),
        ],
      ),
      body: LedgerBackground(
        child: _loading
            ? const LoadingBlock(label: 'Mesajlar yükleniyor...')
            : _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: ErrorNote(_error!, onRetry: _load),
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  Text(
                    TlFormat.dateTime(widget.conversation.startedAt),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  const SizedBox(height: 8),
                  ...?_messages?.messages.map(
                    (message) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _HistoryMessage(message: message),
                    ),
                  ),
                  if ((_messages?.messages.isEmpty ?? true))
                    Text(
                      'Bu sohbette mesaj yok.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  const SizedBox(height: 8),
                  Text(
                    'Arşiv görünümü; yeni mesaj göndermek için Sürdür’e dokun.',
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: palette.mutedForeground),
                  ),
                ],
              ),
      ),
    );
  }
}

class _HistoryMessage extends StatelessWidget {
  const _HistoryMessage({required this.message});

  final ConversationMessage message;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final isUser = message.role == 'user';
    final isTool = message.role == 'tool';
    if (isTool) {
      return Text(
        'Araç · ${message.toolName ?? 'koç'}',
        style: Theme.of(context).textTheme.labelSmall,
      );
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isUser ? palette.primary : palette.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isUser ? palette.primary : palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                isUser ? 'Sen' : 'Cüzdan Koçu',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: isUser
                      ? palette.primaryForeground
                      : palette.mutedForeground,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                TlFormat.time(message.createdAt),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: isUser
                      ? palette.primaryForeground.withValues(alpha: 0.7)
                      : palette.mutedForeground,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ChatMarkdown(
            message.content,
            color: isUser ? palette.primaryForeground : palette.foreground,
            compact: true,
          ),
          ...message.attachments.map(
            (attachment) => _HistoryAttachment(attachment: attachment),
          ),
        ],
      ),
    );
  }
}

class _HistoryAttachment extends StatelessWidget {
  const _HistoryAttachment({required this.attachment});

  final ConversationAttachment attachment;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    if (attachment.type == 'chart' && attachment.chart != null) {
      return ChatChartView(spec: attachment.chart!);
    }
    if (attachment.type == 'image' && attachment.imageUrl != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.network(
            attachment.imageUrl!,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stack) => Text(
              'Görsel yüklenemedi.',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
        ),
      );
    }
    if (attachment.type == 'report') {
      return Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: palette.secondary,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              Icons.description_outlined,
              size: 18,
              color: palette.secondaryForeground,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                attachment.title ?? attachment.filename ?? 'Aylık rapor',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            TextButton(
              onPressed: () => _downloadReport(context, attachment),
              child: const Text('İndir'),
            ),
          ],
        ),
      );
    }
    return const SizedBox.shrink();
  }

  Future<void> _downloadReport(
    BuildContext context,
    ConversationAttachment attachment,
  ) async {
    final reportId = attachment.reportId;
    if (reportId == null) return;
    try {
      final bytes = await context.read<AppState>().api.downloadReport(reportId);
      final directory = await getTemporaryDirectory();
      final file = File(
        '${directory.path}/${attachment.filename ?? 'cuzdan-kocu-raporu.docx'}',
      );
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: attachment.title ?? 'Cüzdan Koçu raporu',
        ),
      );
    } on ApiException catch (error) {
      if (context.mounted) showAppSnack(context, error.message);
    } catch (_) {
      if (context.mounted) showAppSnack(context, 'Rapor indirilemedi.');
    }
  }
}
