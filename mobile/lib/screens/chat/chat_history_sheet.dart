// Conversation history bottom sheet mirroring `ChatHistoryClient.tsx`:
// - Lists past conversations (`GET /api/conversations`)
// - Previews full thread messages + replayed charts/images/reports
// - Supports `Bu sohbeti sürdür` and `Sil` (`DELETE /api/conversations/{id}`)

import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/ledger_charts.dart';
import '../../widgets/ledger_primitives.dart';
import '../../widgets/markdown_text.dart';

Future<String?> showChatHistorySheet(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (BuildContext ctx) => const _ChatHistorySheet(),
  );
}

class _ChatHistorySheet extends StatefulWidget {
  const _ChatHistorySheet();

  @override
  State<_ChatHistorySheet> createState() => _ChatHistorySheetState();
}

class _ChatHistorySheetState extends State<_ChatHistorySheet> {
  List<ConversationListItem> _items = <ConversationListItem>[];
  ConversationMessages? _selectedDetail;
  String? _selectedId;
  bool _loadingList = true;
  bool _loadingDetail = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadConversations());
  }

  Future<void> _loadConversations() async {
    final state = AppStateScope.of(context);
    setState(() {
      _loadingList = true;
      _error = null;
    });
    try {
      final list = await state.api.listConversations(limit: 50);
      if (!mounted) return;
      setState(() {
        _items = list;
        _loadingList = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _loadingList = false;
        _error = err.toString();
      });
    }
  }

  Future<void> _openPreview(String id) async {
    final state = AppStateScope.of(context);
    setState(() {
      _selectedId = id;
      _loadingDetail = true;
    });
    try {
      final detail = await state.api.getConversationMessages(id);
      if (!mounted) return;
      setState(() {
        _selectedDetail = detail;
        _loadingDetail = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() => _loadingDetail = false);
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(err.toString())));
    }
  }

  Future<void> _deleteThread(String id) async {
    final state = AppStateScope.of(context);
    try {
      await state.api.deleteConversation(id);
      if (state.activeConversationId == id) {
        await state.rememberActiveConversationId(null);
      }
      if (!mounted) return;
      setState(() {
        _items = _items.where((ConversationListItem i) => i.id != id).toList();
        if (_selectedId == id) {
          _selectedId = null;
          _selectedDetail = null;
        }
      });
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Sohbet geçmişten silindi.')),
      );
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(err.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (BuildContext context, ScrollController scrollCtrl) {
        if (_selectedId != null) {
          return _buildDetailView(context, tokens, scrollCtrl);
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('KOÇ ARŞİVİ', style: context.eyebrowStyle()),
                        const SizedBox(height: 2),
                        Text(
                          'Sohbet geçmişi',
                          style: context.displayStyle(fontSize: 23),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    tooltip: 'Kapat',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_loadingList)
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                ErrorBanner(message: _error!, onRetry: _loadConversations)
              else if (_items.isEmpty)
                const Expanded(
                  child: Center(
                    child: EmptyStateCard(
                      icon: Icons.history_rounded,
                      title: 'Henüz kayıtlı sohbet yok',
                      description: 'Koçla yaptığın konuşmalar burada saklanır; istediğin an geri dönüp sürdürebilirsin.',
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.separated(
                    controller: scrollCtrl,
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (BuildContext context, int index) {
                      final item = _items[index];
                      return InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _openPreview(item.id),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: tokens.muted.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: tokens.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  StampBadge(
                                    label: '${item.messageCount} mesaj',
                                    tilted: false,
                                  ),
                                  const Spacer(),
                                  Text(
                                    formatDateTimeTR(
                                      item.lastMessageAt ?? item.startedAt,
                                    ),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: tokens.mutedForeground,
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'Sohbeti sil',
                                    onPressed: () => _deleteThread(item.id),
                                    icon: Icon(
                                      Icons.delete_outline_rounded,
                                      size: 18,
                                      color: tokens.destructive,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                item.preview?.isNotEmpty == true
                                    ? item.preview!
                                    : 'Koç sohbeti',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.centerRight,
                                child: FilledButton.tonalIcon(
                                  onPressed: () =>
                                      Navigator.of(context).pop(item.id),
                                  icon: const Icon(
                                    Icons.play_arrow_rounded,
                                    size: 17,
                                  ),
                                  label: const Text('Bu sohbeti sürdür'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDetailView(
    BuildContext context,
    LedgerTokens tokens,
    ScrollController scrollCtrl,
  ) {
    final detail = _selectedDetail;
    final state = AppStateScope.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              TextButton.icon(
                onPressed: () => setState(() {
                  _selectedId = null;
                  _selectedDetail = null;
                }),
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
                label: const Text('Listeye dön'),
              ),
              const Spacer(),
              if (_selectedId != null)
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).pop(_selectedId),
                  icon: const Icon(Icons.forum_outlined, size: 16),
                  label: const Text('Bu sohbeti sürdür'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _loadingDetail || detail == null
                ? const Center(child: CircularProgressIndicator())
                : ListView.separated(
                    controller: scrollCtrl,
                    itemCount: detail.messages
                        .where((ConversationMessage m) => m.role != 'tool')
                        .length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (BuildContext context, int idx) {
                      final visible = detail.messages
                          .where((ConversationMessage m) => m.role != 'tool')
                          .toList();
                      final msg = visible[idx];
                      final isUser = msg.role == 'user';

                      return Align(
                        alignment: isUser
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 420),
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            color: isUser
                                ? tokens.primary.withValues(alpha: 0.14)
                                : tokens.card,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: tokens.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              FormattedMarkdownContent(content: msg.content),
                              ...msg.attachments.map((ChatAttachmentItem att) {
                                return switch (att) {
                                  ChartChatAttachment(:final spec) =>
                                    ChatChartCard(spec: spec),
                                  ImageChatAttachment(
                                    :final imageUrl,
                                    :final altText,
                                  ) =>
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(14),
                                        child: Image.network(
                                          state.api.resolveMediaUrl(imageUrl),
                                          errorBuilder: (_, _, _) => Text(
                                            altText,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: tokens.mutedForeground,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ReportChatAttachment(:final title) => Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: StampBadge(
                                      label: 'Rapor: $title',
                                      icon: Icons.description_outlined,
                                      tilted: false,
                                    ),
                                  ),
                                };
                              }),
                            ],
                          ),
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
