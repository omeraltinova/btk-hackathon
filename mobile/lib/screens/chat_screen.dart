import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/api_client.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../widgets/ledger_widgets.dart';

const List<String> _adultSuggestions = <String>[
  'Bu ay markete ne kadar harcadım?',
  'Market harcamam ay ay nasıl değişti?',
  'Hedeflerimi göster',
  'Aboneliklerim nasıl gidiyor?',
  'Çocuğuma faiz nedir kumbarayla anlat',
  'Bu ay için aylık koç raporu hazırla',
];

const List<String> _kidSuggestions = <String>[
  'Harçlığımı nasıl biriktiririm?',
  'Faiz nedir, kumbarayla anlatır mısın?',
  'Bu ay nereye para harcamışım?',
  'Bayram paramı nasıl saklamalıyım?',
];

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    this.initialShowHistory = false,
  });

  final bool initialShowHistory;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _draftCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final ImagePicker _picker = ImagePicker();

  String _activePanel = 'chat'; // "chat" | "tools" | "history"
  List<ChatMessageItem> _messages = <ChatMessageItem>[];
  List<ToolTraceItem> _toolTrace = <ToolTraceItem>[];
  String? _conversationId;
  bool _isHydrating = false;
  bool _isStreaming = false;
  String? _error;

  // Receipt attachment in chat
  String? _receiptFilename;
  String? _receiptMimeType;
  String? _receiptBase64;

  // Voice Coach state
  bool _voiceReplies = false;
  bool _voiceInitialized = false;
  String _voiceChatMode = 'off'; // "off" | "cascade" | "gemini-live"
  String _voiceStatus = 'idle'; // "idle" | "connecting" | "listening" | "thinking" | "speaking"
  bool _voicePaused = false;
  String? _readingMessageId;
  final Map<String, Uint8List> _ttsCache = <String, Uint8List>{};

  // History view state
  List<ConversationListItem> _historyList = <ConversationListItem>[];
  ConversationMessages? _selectedHistoryThread;
  String? _selectedHistoryId;
  bool _isLoadingHistory = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialShowHistory) {
      _activePanel = 'history';
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = AppStateScope.of(context);
    if (!_voiceInitialized) {
      _voiceReplies = appState.isKid;
      _voiceInitialized = true;
      _hydrateConversation();
    }
    if (appState.currentTab == AppTab.chatHistory &&
        _activePanel != 'history') {
      _activePanel = 'history';
      _loadHistoryConversations();
    } else if (appState.currentTab == AppTab.chat &&
        _activePanel == 'history' &&
        !widget.initialShowHistory) {
      _activePanel = 'chat';
    }

    final pending = appState.consumePendingChatMessage();
    if (pending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _sendMessage(
          pending.message,
          resetConversation: pending.startNew,
        );
      });
    }
  }

  @override
  void dispose() {
    _draftCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _hydrateConversation() async {
    final appState = AppStateScope.of(context);
    setState(() {
      _isHydrating = true;
      _error = null;
    });
    try {
      var targetId = appState.activeConversationId;
      if (targetId == null || targetId.isEmpty) {
        final rawList = await appState.api.requestJson(
          '/api/conversations?limit=1',
        );
        if (rawList is List &&
            rawList.isNotEmpty &&
            rawList.first is Map<String, dynamic>) {
          targetId = (rawList.first as Map<String, dynamic>)['id']?.toString();
        }
      }
      if (targetId == null || targetId.isEmpty) {
        if (mounted) {
          setState(() {
            _conversationId = null;
            _messages = <ChatMessageItem>[];
            _toolTrace = <ToolTraceItem>[];
          });
        }
        return;
      }

      final rawThread = await appState.api.requestJson(
        '/api/conversations/$targetId/messages',
      );
      if (rawThread is Map<String, dynamic> && mounted) {
        final thread = ConversationMessages.fromJson(rawThread);
        setState(() {
          _conversationId = thread.conversationId;
          _messages = _messagesFromThread(thread);
          _toolTrace = <ToolTraceItem>[];
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _conversationId = null;
          _messages = <ChatMessageItem>[];
        });
      }
    } finally {
      if (mounted) setState(() => _isHydrating = false);
    }
  }

  List<ChatMessageItem> _messagesFromThread(ConversationMessages thread) {
    final pendingAttachments = <ChatAttachmentItem>[];
    final items = <ChatMessageItem>[];
    for (final msg in thread.messages) {
      if (msg.role == 'tool') {
        pendingAttachments.addAll(msg.attachments);
        continue;
      }
      if (msg.role != 'user' && msg.role != 'assistant') continue;
      final merged = <ChatAttachmentItem>[
        if (msg.role == 'assistant') ...pendingAttachments,
        ...msg.attachments,
      ];
      if (msg.role == 'assistant') pendingAttachments.clear();
      items.add(
        ChatMessageItem(
          id: msg.id,
          role: msg.role,
          content: msg.content,
          attachments: merged,
        ),
      );
    }
    return items;
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _describeToolInput(Map<String, dynamic>? input) {
    if (input == null) return 'Güvenli oturum kapsamı';
    if (input.containsKey('chart_type')) {
      final ct = input['chart_type']?.toString();
      final label = ct == 'pie'
          ? 'Pasta grafik'
          : ct == 'monthly'
              ? 'Aylık trend'
              : 'Çubuk grafik';
      return '$label / son ${input['days'] ?? 30} gün';
    }
    if (input.containsKey('category') || input.containsKey('days')) {
      return '${input['category'] ?? 'Tüm kategoriler'} / son ${input['days'] ?? 30} gün';
    }
    if (input.containsKey('concept')) return input['concept'].toString();
    return 'Güvenli oturum kapsamı';
  }

  String _describeToolResult(String toolName, Map<String, dynamic>? result) {
    if (result == null) return 'Sonuç alındı';
    if (toolName == 'get_spending') {
      return '${result['total_amount_formatted'] ?? '0,00 ₺'} / ${result['transaction_count'] ?? 0} işlem';
    }
    if (toolName == 'get_subscriptions') {
      return '${result['monthly_net_total_formatted'] ?? result['monthly_total_formatted'] ?? '0,00 ₺'} net / ${result['count'] ?? 0} kayıt';
    }
    if (toolName == 'visualize_spending') {
      return 'Grafik hazır / ${result['total_amount_formatted'] ?? '0,00 ₺'}';
    }
    if (toolName == 'generate_monthly_report') {
      return result['download_url'] != null
          ? 'DOCX rapor hazır'
          : 'Rapor oluşturulamadı';
    }
    return 'Sonuç alındı';
  }

  Future<void> _sendMessage(
    String rawText, {
    bool resetConversation = false,
    String? approvalId,
    String? approvalDecision,
  }) async {
    final text = rawText.trim();
    if (text.isEmpty || _isStreaming) return;
    final appState = AppStateScope.of(context);

    final assistantId = 'asst-${DateTime.now().microsecondsSinceEpoch}';
    final userMsg = ChatMessageItem(
      id: 'usr-${DateTime.now().microsecondsSinceEpoch}',
      role: 'user',
      content: text,
    );
    final assistantPlaceholder = ChatMessageItem(
      id: assistantId,
      role: 'assistant',
      content: '',
      isStreaming: true,
    );

    final sendReceiptBase64 = _receiptBase64;
    final sendReceiptFilename = _receiptFilename;
    final sendReceiptMime = _receiptMimeType;

    setState(() {
      _activePanel = 'chat';
      _isStreaming = true;
      _error = null;
      _draftCtrl.clear();
      _receiptBase64 = null;
      _receiptFilename = null;
      _receiptMimeType = null;
      if (resetConversation) {
        _conversationId = null;
        _toolTrace = <ToolTraceItem>[];
        _messages = <ChatMessageItem>[userMsg, assistantPlaceholder];
      } else {
        _messages = <ChatMessageItem>[
          ..._messages,
          userMsg,
          assistantPlaceholder,
        ];
      }
    });
    _scrollToBottom();

    var fullAssistantText = '';
    var hadMutation = false;

    try {
      final stream = appState.api.streamChat(
        message: text,
        conversationId: resetConversation ? null : _conversationId,
        receiptImageBase64: sendReceiptBase64,
        receiptFilename: sendReceiptFilename,
        receiptContentType: sendReceiptMime,
        approvalId: approvalId,
        approvalDecision: approvalDecision,
      );

      await for (final event in stream) {
        if (!mounted) break;
        switch (event.type) {
          case 'message_start':
            _conversationId = event.conversationId;
            await appState.setActiveConversationId(event.conversationId);
            break;
          case 'tool_call':
            setState(() {
              _toolTrace = <ToolTraceItem>[
                ToolTraceItem(
                  id: 'tc-${DateTime.now().microsecondsSinceEpoch}',
                  name: event.toolName ?? 'arac',
                  status: 'running',
                  detail: _describeToolInput(event.input),
                ),
                ..._toolTrace,
              ];
            });
            break;
          case 'tool_result':
            hadMutation = true;
            final chart = ChatAttachmentItem.extractChart(event.result);
            final report = ChatAttachmentItem.extractReport(
              event.result,
              'rep-${DateTime.now().microsecondsSinceEpoch}',
            );
            setState(() {
              _messages = _messages.map((m) {
                if (m.id != assistantId) return m;
                final nextAttachments = <ChatAttachmentItem>[
                  ...m.attachments,
                  if (chart != null)
                    ChatAttachmentItem(
                      id: 'chart-${DateTime.now().microsecondsSinceEpoch}',
                      type: 'chart',
                      chartSpec: chart,
                    ),
                  ?report,
                ];
                return m.copyWith(attachments: nextAttachments);
              }).toList();

              final idx = _toolTrace.indexWhere(
                (t) => t.name == event.toolName && t.status == 'running',
              );
              final detail =
                  _describeToolResult(event.toolName ?? '', event.result);
              if (idx != -1) {
                _toolTrace[idx] =
                    _toolTrace[idx].copyWith(status: 'done', detail: detail);
              }
            });
            break;
          case 'image':
            if (event.imageUrl != null) {
              setState(() {
                _messages = _messages.map((m) {
                  if (m.id != assistantId) return m;
                  return m.copyWith(
                    attachments: <ChatAttachmentItem>[
                      ...m.attachments,
                      ChatAttachmentItem(
                        id: 'img-${DateTime.now().microsecondsSinceEpoch}',
                        type: 'image',
                        imageUrl: event.imageUrl,
                        altText: event.altText ?? 'Finans kavramı görseli',
                      ),
                    ],
                  );
                }).toList();
              });
            }
            break;
          case 'approval_required':
            final approval = ApprovalRequestItem(
              approvalId: event.approvalId ?? '',
              toolName: event.toolName ?? '',
              actionLabel: event.actionLabel ?? 'İşlem onayı',
              summary: event.summary ?? '',
              details: event.details ?? const <String>[],
              input: event.input ?? const <String, dynamic>{},
              status: 'pending',
            );
            setState(() {
              _messages = _messages.map((m) {
                if (m.id != assistantId) return m;
                return m.copyWith(approval: approval);
              }).toList();
            });
            break;
          case 'delta':
            fullAssistantText += event.content ?? '';
            setState(() {
              _messages = _messages.map((m) {
                if (m.id != assistantId) return m;
                return m.copyWith(content: fullAssistantText);
              }).toList();
            });
            _scrollToBottom();
            break;
          case 'done':
            setState(() {
              _messages = _messages.map((m) {
                if (m.id != assistantId) return m;
                return m.copyWith(isStreaming: false);
              }).toList();
            });
            break;
        }
      }

      if (hadMutation || approvalDecision == 'approved') {
        await appState.reloadAllData();
      }

      if (_voiceReplies && fullAssistantText.trim().isNotEmpty) {
        await _readAloud(assistantId, fullAssistantText);
      }
    } catch (err) {
      if (mounted) {
        final errText = err is ApiError
            ? err.detail
            : 'Koç akışı kesildi, tekrar dener misin?';
        setState(() {
          _messages = _messages.map((m) {
            if (m.id != assistantId) return m;
            return m.copyWith(
              content: fullAssistantText.isEmpty ? errText : fullAssistantText,
              isStreaming: false,
            );
          }).toList();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isStreaming = false;
          if (_voiceChatMode != 'off' && !_voicePaused) {
            _voiceStatus = 'listening';
          }
        });
      }
    }
  }

  Future<void> _handleApprovalDecision(
    ApprovalRequestItem approval,
    String decision,
  ) async {
    if (_isStreaming) return;
    setState(() {
      _messages = _messages.map((m) {
        if (m.approval?.approvalId != approval.approvalId) return m;
        return m.copyWith(approval: approval.copyWith(status: decision));
      }).toList();
    });
    final decisionText = decision == 'approved'
        ? 'Bu işlemi onaylıyorum.'
        : 'Bu işlemi reddediyorum.';
    await _sendMessage(
      decisionText,
      approvalId: approval.approvalId,
      approvalDecision: decision,
    );
  }

  Future<void> _readAloud(String messageId, String content) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty || _readingMessageId != null) return;
    final appState = AppStateScope.of(context);
    setState(() {
      _readingMessageId = messageId;
      if (_voiceChatMode != 'off') _voiceStatus = 'speaking';
    });

    try {
      if (!_ttsCache.containsKey(trimmed)) {
        final audioBytes = await appState.api.downloadBytes(
          '/api/tts',
          method: 'POST',
          body: <String, dynamic>{'text': trimmed},
        );
        _ttsCache[trimmed] = audioBytes;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            duration: Duration(seconds: 2),
            content: Text('🔊 Koç yanıtı sesli okunuyor...'),
          ),
        );
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              err is ApiError
                  ? err.detail
                  : 'Sesli okuma servisi yanıt vermedi.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _readingMessageId = null;
          if (_voiceChatMode != 'off' && !_voicePaused) {
            _voiceStatus = 'listening';
          }
        });
      }
    }
  }

  Future<void> _toggleVoiceSession() async {
    final appState = AppStateScope.of(context);
    if (_voiceChatMode != 'off') {
      setState(() {
        _voiceChatMode = 'off';
        _voiceStatus = 'idle';
        _voicePaused = false;
      });
      return;
    }

    setState(() {
      _voiceChatMode = 'cascade';
      _voiceStatus = 'connecting';
      _voicePaused = false;
      _voiceReplies = true;
    });

    try {
      final raw = await appState.api.requestJson(
        '/api/voice/session',
        method: 'POST',
      );
      if (raw is Map<String, dynamic>) {
        final session = VoiceSessionResponse.fromJson(raw);
        if (mounted) {
          setState(() {
            _voiceChatMode = session.provider == 'gemini' &&
                    session.mode == 'realtime'
                ? 'gemini-live'
                : 'cascade';
            _voiceStatus = 'listening';
          });
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _voiceChatMode = 'cascade';
          _voiceStatus = 'listening';
        });
      }
    }
  }

  Future<void> _openVoicePromptModal() async {
    final ctrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const StampLabel(
                text: 'Sesli koç girişi (STT)',
                icon: Icons.mic_outlined,
              ),
              const SizedBox(height: 10),
              const Text(
                'Söylemek istediğin cümleyi dikte et veya hızlı sesli komut seç:',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: ctrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Sesli mesaj metni',
                  hintText: 'Örn. Bu ay markete ne kadar harcadım?',
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () {
                  final text = ctrl.text.trim();
                  Navigator.of(ctx).pop();
                  if (text.isNotEmpty) {
                    _sendMessage(text);
                  }
                },
                icon: const Icon(Icons.send, size: 17),
                label: const Text('Sesli mesaj olarak gönder'),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _attachReceiptImage() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (bytes.lengthInBytes > 5 * 1024 * 1024) {
      setState(() => _error = 'Fiş dosyası en fazla 5 MB olmalı.');
      return;
    }
    setState(() {
      _receiptFilename = picked.name.isNotEmpty ? picked.name : 'fis.jpg';
      _receiptMimeType = 'image/jpeg';
      _receiptBase64 = base64Encode(bytes);
      if (_draftCtrl.text.trim().isEmpty) {
        _draftCtrl.text = 'Bu fişi analiz eder misin?';
      }
    });
  }

  Future<void> _loadHistoryConversations() async {
    final appState = AppStateScope.of(context);
    setState(() {
      _isLoadingHistory = true;
      _error = null;
    });
    try {
      final raw = await appState.api.requestJson('/api/conversations');
      if (raw is List) {
        final list = raw
            .whereType<Map<String, dynamic>>()
            .map(ConversationListItem.fromJson)
            .toList();
        setState(() {
          _historyList = list;
          _selectedHistoryId ??= list.isNotEmpty ? list.first.id : null;
        });
        if (_selectedHistoryId != null) {
          await _loadHistoryThread(_selectedHistoryId!);
        }
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _error = err is ApiError
              ? err.detail
              : 'Sohbet geçmişi yüklenemedi.';
        });
      }
    } finally {
      if (mounted) setState(() => _isLoadingHistory = false);
    }
  }

  Future<void> _loadHistoryThread(String id) async {
    final appState = AppStateScope.of(context);
    setState(() => _selectedHistoryId = id);
    try {
      final raw =
          await appState.api.requestJson('/api/conversations/$id/messages');
      if (raw is Map<String, dynamic> && mounted) {
        setState(() {
          _selectedHistoryThread = ConversationMessages.fromJson(raw);
        });
      }
    } catch (_) {}
  }

  Future<void> _deleteHistoryConversation(String id) async {
    final appState = AppStateScope.of(context);
    try {
      await appState.api.requestJson(
        '/api/conversations/$id',
        method: 'DELETE',
      );
      setState(() {
        _historyList = _historyList.where((c) => c.id != id).toList();
        if (_selectedHistoryId == id) {
          _selectedHistoryId =
              _historyList.isNotEmpty ? _historyList.first.id : null;
          _selectedHistoryThread = null;
        }
      });
    } catch (err) {
      if (mounted) {
        setState(() {
          _error = err is ApiError ? err.detail : 'Sohbet silinemedi.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final palette = LedgerPalette.of(context);
    final isKid = appState.isKid;
    final suggestions = isKid ? _kidSuggestions : _adultSuggestions;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(
        children: <Widget>[
          // Top toolbar: Sohbet | Araç izi | Geçmiş | Yeni sohbet
          Row(
            children: <Widget>[
              ChoiceChip(
                label: const Text('Sohbet'),
                selected: _activePanel == 'chat',
                onSelected: (_) => setState(() {
                  _activePanel = 'chat';
                  appState.currentTab = AppTab.chat;
                }),
              ),
              if (!isKid) ...<Widget>[
                const SizedBox(width: 6),
                ChoiceChip(
                  label: Text(
                    _toolTrace.isEmpty
                        ? 'Araç izi'
                        : 'Araç izi (${_toolTrace.length})',
                  ),
                  selected: _activePanel == 'tools',
                  onSelected: (_) => setState(() => _activePanel = 'tools'),
                ),
              ],
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('Geçmiş'),
                selected: _activePanel == 'history',
                onSelected: (_) {
                  setState(() => _activePanel = 'history');
                  _loadHistoryConversations();
                },
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _isStreaming
                    ? null
                    : () {
                        setState(() {
                          _conversationId = null;
                          _messages = <ChatMessageItem>[];
                          _toolTrace = <ToolTraceItem>[];
                          _activePanel = 'chat';
                        });
                        appState.setActiveConversationId(null);
                      },
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Yeni'),
              ),
            ],
          ),

          if (_error != null) ...<Widget>[
            const SizedBox(height: 8),
            ErrorBanner(
              message: _error!,
              onDismiss: () => setState(() => _error = null),
            ),
          ],

          const SizedBox(height: 8),

          // Main workspace panel
          Expanded(
            child: _activePanel == 'history'
                ? _buildHistoryPanel(context, appState, palette)
                : _activePanel == 'tools' && !isKid
                    ? _buildToolsPanel(context, palette)
                    : _buildChatMessagesPanel(
                        context,
                        appState,
                        palette,
                        isKid,
                        suggestions,
                      ),
          ),

          // Voice Session Strip & Composer (when on chat panel)
          if (_activePanel == 'chat') ...<Widget>[
            if (_voiceChatMode != 'off') ...<Widget>[
              const SizedBox(height: 8),
              _buildVoiceSessionBanner(palette),
            ],
            const SizedBox(height: 8),
            _buildComposer(context, palette),
          ],
        ],
      ),
    );
  }

  Widget _buildChatMessagesPanel(
    BuildContext context,
    AppState appState,
    LedgerPalette palette,
    bool isKid,
    List<String> suggestions,
  ) {
    if (_isHydrating) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_messages.isEmpty) {
      return ListView(
        children: <Widget>[
          ReceiptTape(
            highlighted: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                StampLabel(
                  text: isKid ? 'Koçun seni dinliyor' : 'Proaktif Cüzdan Koçu',
                  icon: Icons.smart_toy_outlined,
                ),
                const SizedBox(height: 10),
                Text(
                  isKid
                      ? 'Harçlığın, kumbaran veya merak ettiğin bir kavram hakkında soru sorabilirsin!'
                      : 'Harcamalarını, zarf limitlerini, aboneliklerini ve tasarruf hedeflerini sorabilir veya aylık DOCX rapor isteyebilirsin.',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                const SectionEyebrow('Deneyebileceğin sorular'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: suggestions.map((s) {
                    return ActionChip(
                      label: Text(
                        s,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () => _sendMessage(s),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView.builder(
      controller: _scrollCtrl,
      itemCount: _messages.length,
      itemBuilder: (ctx, i) {
        final msg = _messages[i];
        final isAssistant = msg.role == 'assistant';
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Align(
            alignment:
                isAssistant ? Alignment.centerLeft : Alignment.centerRight,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width *
                    (isAssistant ? 0.92 : 0.82),
              ),
              child: isAssistant
                  ? ReceiptTape(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Icon(
                                    Icons.smart_toy_outlined,
                                    size: 16,
                                    color: palette.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  const Text(
                                    'Cüzdan Koçu',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                              if (msg.content.trim().isNotEmpty)
                                IconButton(
                                  tooltip: 'Yanıtı sesli oku',
                                  onPressed: _readingMessageId == msg.id
                                      ? null
                                      : () => _readAloud(msg.id, msg.content),
                                  icon: _readingMessageId == msg.id
                                      ? const SizedBox(
                                          width: 15,
                                          height: 15,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.volume_up_outlined,
                                          size: 17,
                                        ),
                                  visualDensity: VisualDensity.compact,
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          SelectableText(
                            msg.content.isEmpty && msg.isStreaming
                                ? 'Yanıt hazırlanıyor...'
                                : msg.content,
                            style: const TextStyle(
                              fontSize: 14,
                              height: 1.48,
                            ),
                          ),
                          if (msg.attachments.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 10),
                            ...msg.attachments.map(
                              (att) => _AttachmentWidget(attachment: att),
                            ),
                          ],
                          if (msg.approval != null) ...<Widget>[
                            const SizedBox(height: 10),
                            _ApprovalRequestWidget(
                              approval: msg.approval!,
                              disabled: _isStreaming,
                              onDecision: (decision) =>
                                  _handleApprovalDecision(
                                msg.approval!,
                                decision,
                              ),
                            ),
                          ],
                        ],
                      ),
                    )
                  : Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: palette.primary,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(18),
                          topRight: Radius.circular(18),
                          bottomLeft: Radius.circular(18),
                          bottomRight: Radius.circular(6),
                        ),
                      ),
                      child: Text(
                        msg.content,
                        style: TextStyle(
                          color: palette.primaryForeground,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                        ),
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildToolsPanel(BuildContext context, LedgerPalette palette) {
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionEyebrow('Kanıt defteri'),
          const SizedBox(height: 4),
          const Text(
            'Araç izi',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          if (_toolTrace.isEmpty)
            Text(
              'İlk araç çağrısı burada görünecek. Yanıtın hangi veriye dayandığını buradan izleyebilirsin.',
              style: TextStyle(color: palette.mutedForeground, fontSize: 13),
            )
          else
            Expanded(
              child: ListView.builder(
                itemCount: _toolTrace.length,
                itemBuilder: (ctx, i) {
                  final item = _toolTrace[i];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: palette.background.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: palette.border),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          item.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            item.detail,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              color: palette.mutedForeground,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHistoryPanel(
    BuildContext context,
    AppState appState,
    LedgerPalette palette,
  ) {
    if (_isLoadingHistory) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LedgerSheet(
          padding: const EdgeInsets.all(14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const SectionEyebrow('Koç ile arşiv'),
                  Text(
                    'Sohbet geçmişin (${_historyList.length})',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              if (_selectedHistoryId != null)
                ElevatedButton.icon(
                  onPressed: () async {
                    await appState.setActiveConversationId(_selectedHistoryId);
                    setState(() => _activePanel = 'chat');
                    await _hydrateConversation();
                  },
                  icon: const Icon(Icons.play_arrow, size: 16),
                  label: const Text('Bu sohbeti sürdür'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (_historyList.isEmpty)
          const ReceiptTape(
            child: Text('Henüz arşivlenmiş bir sohbet bulunmuyor.'),
          )
        else ...<Widget>[
          SizedBox(
            height: 92,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _historyList.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final item = _historyList[i];
                final isSelected = item.id == _selectedHistoryId;
                return InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _loadHistoryThread(item.id),
                  child: Container(
                    width: 220,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? palette.primary.withValues(alpha: 0.12)
                          : palette.card,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected ? palette.primary : palette.border,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                formatDateTimeTR(
                                  item.lastMessageAt ?? item.startedAt,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.mutedForeground,
                                  fontSize: 10.5,
                                ),
                              ),
                            ),
                            InkWell(
                              onTap: () => _deleteHistoryConversation(item.id),
                              child: Icon(
                                Icons.delete_outline,
                                size: 15,
                                color: palette.destructive,
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        Text(
                          item.preview.isEmpty
                              ? 'Sohbet başlığı yok'
                              : item.preview,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: LedgerSheet(
              child: _selectedHistoryThread == null
                  ? const Center(child: Text('Bir sohbet seç.'))
                  : ListView.builder(
                      itemCount: _selectedHistoryThread!.messages.length,
                      itemBuilder: (ctx, i) {
                        final m = _selectedHistoryThread!.messages[i];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: palette.background.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: palette.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: <Widget>[
                                    StampLabel(
                                      text: m.role == 'user'
                                          ? 'Sen'
                                          : m.role == 'assistant'
                                              ? 'Koç'
                                              : 'Araç · ${m.toolName ?? ''}',
                                      tilted: false,
                                    ),
                                    Text(
                                      formatDateTimeTR(m.createdAt),
                                      style: TextStyle(
                                        color: palette.mutedForeground,
                                        fontSize: 10.5,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  m.content,
                                  style: const TextStyle(fontSize: 13),
                                ),
                                if (m.attachments.isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 8),
                                  ...m.attachments.map(
                                    (att) =>
                                        _AttachmentWidget(attachment: att),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildVoiceSessionBanner(LedgerPalette palette) {
    final title = _voiceChatMode == 'gemini-live'
        ? 'Canlı ses hattı açık'
        : _voicePaused
            ? 'Mikrofon duraklatıldı'
            : _voiceStatus == 'speaking'
                ? 'Yanıt sesli okunuyor'
                : 'Seni dinliyorum';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.primary.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.headphones, color: palette.primary, size: 19),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
                Text(
                  'Sesli koç oturumu aktif · konuşmak için mikrofona dokun',
                  style: TextStyle(
                    color: palette.mutedForeground,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: _voicePaused ? 'Mikrofonu aç' : 'Mikrofonu kapat',
            onPressed: () => setState(() => _voicePaused = !_voicePaused),
            icon: Icon(
              _voicePaused ? Icons.mic : Icons.mic_off,
              size: 18,
            ),
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            tooltip: 'Sesli oturumu kapat',
            onPressed: _toggleVoiceSession,
            icon: const Icon(Icons.close, size: 18),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  Widget _buildComposer(BuildContext context, LedgerPalette palette) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: () => setState(() => _voiceReplies = !_voiceReplies),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        _voiceReplies
                            ? Icons.volume_up_outlined
                            : Icons.volume_off_outlined,
                        size: 14,
                        color: palette.mutedForeground,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _voiceReplies ? 'Sesli oku açık' : 'Sesli oku kapalı',
                        style: TextStyle(
                          color: palette.mutedForeground,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_receiptFilename != null) ...<Widget>[
                const Spacer(),
                StampLabel(
                  text: _receiptFilename!,
                  icon: Icons.image_outlined,
                  tilted: false,
                ),
                IconButton(
                  onPressed: () => setState(() {
                    _receiptFilename = null;
                    _receiptBase64 = null;
                    _receiptMimeType = null;
                  }),
                  icon: const Icon(Icons.close, size: 14),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              IconButton(
                tooltip: 'Fiş görseli ekle',
                onPressed: _isStreaming ? null : _attachReceiptImage,
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 20),
              ),
              IconButton(
                tooltip: 'Sesli yaz (STT)',
                onPressed: _isStreaming ? null : _openVoicePromptModal,
                icon: const Icon(Icons.mic_none_outlined, size: 20),
              ),
              IconButton(
                tooltip: 'Sesli koç oturumu',
                onPressed: _toggleVoiceSession,
                icon: Icon(
                  Icons.headphones_outlined,
                  size: 20,
                  color: _voiceChatMode != 'off' ? palette.primary : null,
                ),
              ),
              Expanded(
                child: TextField(
                  controller: _draftCtrl,
                  enabled: !_isStreaming,
                  onSubmitted: (val) => _sendMessage(val),
                  decoration: const InputDecoration(
                    hintText: 'Koça sor...',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                onPressed: _isStreaming
                    ? null
                    : () => _sendMessage(_draftCtrl.text),
                icon: _isStreaming
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send, size: 18),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AttachmentWidget extends StatelessWidget {
  const _AttachmentWidget({required this.attachment});
  final ChatAttachmentItem attachment;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    final appState = AppStateScope.of(context);

    if (attachment.type == 'chart' && attachment.chartSpec != null) {
      final spec = attachment.chartSpec!;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: palette.background.withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                spec.title,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                ),
              ),
              if (spec.subtitle != null)
                Text(
                  spec.subtitle!,
                  style: TextStyle(
                    color: palette.mutedForeground,
                    fontSize: 11.5,
                  ),
                ),
              const SizedBox(height: 8),
              if (spec.type == 'pie')
                InteractiveDonutChart(
                  size: 150,
                  slices: List<DonutChartSlice>.generate(
                    spec.data.length,
                    (i) => DonutChartSlice(
                      label: spec.data[i].label,
                      value: spec.data[i].value,
                      formattedValue: spec.data[i].valueFormatted,
                      color: palette
                          .chartPalette[i % palette.chartPalette.length],
                    ),
                  ),
                  centerTitle: 'Dağılım',
                  centerValue: spec.data.isNotEmpty
                      ? spec.data.first.valueFormatted
                      : '',
                )
              else
                ...spec.data.map((pt) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            pt.series != null
                                ? '${pt.label} · ${pt.series}'
                                : pt.label,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          pt.valueFormatted,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      );
    }

    if (attachment.type == 'report') {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: CashEnvelope(
          child: Row(
            children: <Widget>[
              Icon(Icons.description_outlined, color: palette.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const SectionEyebrow('DOCX Rapor'),
                    Text(
                      attachment.title ?? 'Aylık Koç Raporu',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      attachment.filename ?? 'rapor.docx',
                      style: TextStyle(
                        color: palette.mutedForeground,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: () async {
                  if (attachment.downloadUrl == null) return;
                  try {
                    final bytes = await appState.api
                        .downloadBytes(attachment.downloadUrl!);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            '${attachment.filename} indirildi (${(bytes.lengthInBytes / 1024).toStringAsFixed(1)} KB).',
                          ),
                        ),
                      );
                    }
                  } catch (err) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            err is ApiError
                                ? err.detail
                                : 'Rapor indirilemedi.',
                          ),
                        ),
                      );
                    }
                  }
                },
                icon: const Icon(Icons.download, size: 15),
                label: const Text('İndir'),
              ),
            ],
          ),
        ),
      );
    }

    if (attachment.type == 'image' && attachment.imageUrl != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: palette.background.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const StampLabel(
                text: 'Koç görsel anlatımı',
                icon: Icons.image_outlined,
                tilted: false,
              ),
              const SizedBox(height: 6),
              Text(
                attachment.altText ?? 'Finans kavramı görseli',
                style: TextStyle(
                  color: palette.mutedForeground,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

class _ApprovalRequestWidget extends StatelessWidget {
  const _ApprovalRequestWidget({
    required this.approval,
    required this.disabled,
    required this.onDecision,
  });

  final ApprovalRequestItem approval;
  final bool disabled;
  final ValueChanged<String> onDecision;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    final statusLabel = approval.status == 'approved'
        ? 'Onaylandı'
        : approval.status == 'rejected'
            ? 'Reddedildi'
            : 'Onay bekliyor';

    return CashEnvelope(
      selected: approval.status == 'pending',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              const SectionEyebrow('Onay fişi'),
              StampLabel(
                text: statusLabel,
                color: approval.status == 'pending'
                    ? palette.accentForeground
                    : palette.primary,
                tilted: false,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            approval.actionLabel,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(
            approval.summary,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          if (approval.details.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            ...approval.details.map(
              (d) => Text(
                '• $d',
                style: TextStyle(
                  color: palette.mutedForeground,
                  fontSize: 12,
                ),
              ),
            ),
          ],
          if (approval.status == 'pending') ...<Widget>[
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                ElevatedButton.icon(
                  onPressed: disabled ? null : () => onDecision('approved'),
                  icon: const Icon(Icons.check, size: 16),
                  label: const Text('Onayla'),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: disabled ? null : () => onDecision('rejected'),
                  icon: const Icon(Icons.close, size: 16),
                  label: const Text('Reddet'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
