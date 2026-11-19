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
import 'report_share.dart';
import 'tts_player.dart';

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
  bool _showDetail = false;
  String? _detailError;

  int _reportGeneration = 0;
  int _profileGeneration = 0;
  int _listGeneration = 0;
  int _detailGeneration = 0;
  NavigatorState? _deleteNavigator;
  ModalRoute<dynamic>? _deleteRoute;

  @override
  void dispose() {
    ttsPlayer.stop();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      sessionProvider.select((s) => s.isLoggedIn ? s.effectiveUser.id : null),
      (_, next) {
        _reportGeneration++;
        _profileGeneration++;
        _listGeneration++;
        _detailGeneration++;
        final navigator = _deleteNavigator;
        final route = _deleteRoute;
        _deleteNavigator = null;
        _deleteRoute = null;
        if (navigator != null && route != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (navigator.mounted && route.isActive) {
              navigator.removeRoute(route);
            }
          });
        }
        setState(() {
          _conversations = [];
          _selectedId = null;
          _detail = null;
          _detailError = null;
          _showDetail = false;
          _detailLoading = false;
          _error = null;
          _loading = next != null;
        });
        if (next != null) _load();
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_listGeneration == 0) _load();
    });
  }

  bool _sameProfile(String userId, int generation) {
    if (!mounted || generation != _profileGeneration) return false;
    final session = ref.read(sessionProvider);
    return session.isLoggedIn && session.effectiveUser.id == userId;
  }

  Future<void> _load() async {
    if (!mounted || !ref.read(sessionProvider).isLoggedIn) return;
    final userId = ref.read(sessionProvider).effectiveUser.id;
    final profileGeneration = _profileGeneration;
    final listGeneration = ++_listGeneration;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ref.read(conversationServiceProvider).list();
      if (!_sameProfile(userId, profileGeneration) ||
          listGeneration != _listGeneration) {
        return;
      }
      final selected = list.any((item) => item.id == _selectedId)
          ? _selectedId
          : (list.isEmpty ? null : list.first.id);
      setState(() {
        _conversations = list;
        _loading = false;
        _selectedId = selected;
        if (selected == null) {
          _showDetail = false;
          _detail = null;
          _detailGeneration++;
        }
      });
      if (selected != null) await _loadDetail(selected);
    } catch (e) {
      if (_sameProfile(userId, profileGeneration) &&
          listGeneration == _listGeneration) {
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
    if (!mounted || !ref.read(sessionProvider).isLoggedIn) return;
    final userId = ref.read(sessionProvider).effectiveUser.id;
    final profileGeneration = _profileGeneration;
    final detailGeneration = ++_detailGeneration;
    setState(() {
      _detailLoading = true;
      _detailError = null;
      _detail = null;
    });
    try {
      final thread = await ref.read(conversationServiceProvider).messages(id);
      if (_sameProfile(userId, profileGeneration) &&
          detailGeneration == _detailGeneration &&
          _selectedId == id) {
        setState(() {
          _detail = thread;
          _detailLoading = false;
        });
      }
    } catch (_) {
      if (_sameProfile(userId, profileGeneration) &&
          detailGeneration == _detailGeneration &&
          _selectedId == id) {
        setState(() {
          _detailLoading = false;
          _detailError = 'Sohbet yüklenemedi, tekrar dener misin?';
        });
      }
    }
  }

  Future<void> _delete(ConversationListItem conversation) async {
    final userId = ref.read(sessionProvider).effectiveUser.id;
    final profileGeneration = _profileGeneration;
    ModalRoute<dynamic>? openedRoute;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        _deleteNavigator = Navigator.of(dialogContext);
        _deleteRoute = ModalRoute.of(dialogContext);
        openedRoute = _deleteRoute;
        return AlertDialog(
          title: const Text('Sohbeti sil'),
          content: const Text(
            'Bu sohbeti kalıcı olarak silmek istediğine emin misin?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Sil'),
            ),
          ],
        );
      },
    );
    if (_deleteRoute == openedRoute) {
      _deleteNavigator = null;
      _deleteRoute = null;
    }
    if (confirmed != true || !_sameProfile(userId, profileGeneration)) return;
    try {
      await ref.read(conversationServiceProvider).delete(conversation.id);
      if (!_sameProfile(userId, profileGeneration)) return;
      _listGeneration++;
      final activeId = ref.read(activeConversationIdProvider);
      if (activeId == conversation.id) {
        ref.read(activeConversationIdProvider.notifier).clear();
      }
      String? nextId;
      setState(() {
        _conversations.removeWhere((c) => c.id == conversation.id);
        if (_selectedId == conversation.id) {
          _selectedId = _conversations.isEmpty ? null : _conversations.first.id;
          _detail = null;
          _detailGeneration++;
          nextId = _selectedId;
          if (_selectedId == null) {
            _showDetail = false;
          }
        }
      });
      if (nextId != null) await _loadDetail(nextId!);
    } catch (e) {
      if (mounted && _sameProfile(userId, profileGeneration)) {
        showAppToast(
          context,
          e is ApiException ? e.detail : 'Sohbet silinemedi.',
        );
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

    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 600;
        final showingDetail = narrow && _showDetail;
        final selected = _conversations
            .where((c) => c.id == _selectedId)
            .firstOrNull;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(
                children: [
                  if (showingDetail)
                    IconButton(
                      tooltip: 'Sohbet listesine dön',
                      onPressed: () => setState(() => _showDetail = false),
                      icon: const Icon(Icons.arrow_back),
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Eyebrow('Koç ile arşiv'),
                        Text(
                          showingDetail ? 'Sohbet detayı' : 'Sohbet geçmişin',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if ((!narrow || showingDetail) && selected != null)
                    IconButton(
                      tooltip: 'Bu sohbeti sürdür',
                      onPressed: () => _continueConversation(selected),
                      icon: const Icon(Icons.play_arrow_rounded),
                    ),
                ],
              ),
            ),
            if (!showingDetail)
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
                      child: ErrorBanner(message: _error!, onRetry: _load),
                    )
                  : _conversations.isEmpty
                  ? const Center(
                      child: EmptyState(
                        title: 'Henüz sohbet yok',
                        description:
                            'Koçla ilk konuştuğunda burada kısa bir satır olarak görünür.',
                      ),
                    )
                  : narrow
                  ? (showingDetail
                        ? _detailView(scheme)
                        : _conversationList(openDetail: true))
                  : Row(
                      children: [
                        SizedBox(
                          width: 240,
                          child: _conversationList(openDetail: false),
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(child: _detailView(scheme)),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _conversationList({required bool openDetail}) => ListView.builder(
    itemCount: _conversations.length,
    itemBuilder: (context, index) {
      final conversation = _conversations[index];
      return ListTile(
        selected: conversation.id == _selectedId,
        title: Text(
          formatDateTimeTr(
            conversation.lastMessageAt ?? conversation.startedAt,
          ),
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${conversation.messageCount} mesaj · ${conversation.preview ?? 'Sohbet başlığı yok'}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11.5),
        ),
        trailing: IconButton(
          tooltip: 'Sohbeti sil',
          icon: const Icon(Icons.delete_outline),
          onPressed: () => _delete(conversation),
        ),
        onTap: () {
          setState(() {
            _selectedId = conversation.id;
            _showDetail = openDetail;
          });
          _loadDetail(conversation.id);
        },
      );
    },
  );

  Future<void> _downloadReport(
    ConversationAttachment attachment,
    Rect origin,
  ) async {
    final session = ref.read(sessionProvider);
    if (!session.isLoggedIn) return;
    final userId = session.effectiveUser.id;
    final token = session.activeProfileToken ?? session.token;
    final generation = _reportGeneration;
    bool canShare() {
      if (!mounted || generation != _reportGeneration) return false;
      final current = ref.read(sessionProvider);
      return current.isLoggedIn &&
          current.effectiveUser.id == userId &&
          (current.activeProfileToken ?? current.token) == token;
    }

    try {
      await shareChatReport(
        ref.read(exportServiceProvider),
        attachment,
        origin: origin,
        canShare: canShare,
      );
    } catch (_) {
      if (mounted && canShare()) {
        showAppToast(context, 'Rapor indirilemedi.');
      }
    }
  }

  Future<void> _readAloud(String text) async {
    try {
      await ttsPlayer.play(
        text,
        fetch: (value) => ref.read(voiceServiceProvider).synthesize(value),
      );
    } catch (_) {
      if (mounted) showAppToast(context, 'Sesli yanıt başlatılamadı.');
    }
  }

  Widget _detailView(ColorScheme scheme) {
    if (_detailLoading) {
      return const Center(child: Text('Mesajlar yükleniyor...'));
    }
    if (_selectedId == null) {
      return const Center(child: Text('Bir sohbet seç.'));
    }
    if (_detailError != null) {
      return Center(
        child: ErrorBanner(
          message: _detailError!,
          onRetry: () => _loadDetail(_selectedId!),
        ),
      );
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.build_outlined,
                            size: 14,
                            color: scheme.onSurface.withValues(alpha: 0.5),
                          ),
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
                        ],
                      ),
                      for (final attachment in message.attachments)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: buildAttachment(
                            context,
                            attachment,
                            onDownloadReport: _downloadReport,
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
                  onReadAloud: _readAloud,
                  onDownloadReport: _downloadReport,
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
