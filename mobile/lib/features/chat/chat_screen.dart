import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/audio/voice_chat_service.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/file_export.dart';
import '../../state/app_state.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';
import '../../widgets/charts/chat_chart_widget.dart';

const List<String> _standardSuggestions = <String>[
  'Bu ay markete ne kadar harcadım?',
  'Aboneliklerimi özetle',
  'Hedeflerime nasıl ulaşırım?',
  'Bileşik faiz nedir? Görselle anlat',
];

const List<String> _kidSuggestions = <String>[
  'Kumbarama ne kadar kaldı?',
  'İhtiyaç mı istek mi anlatır mısın?',
  'Harçlığımı nasıl bölebilirim?',
  'Kumbaram görselle nasıl büyür?',
];

String _describeTool(String toolName) {
  return switch (toolName) {
    'get_transaction_summary' => 'Aylık özet hesaplanıyor',
    'list_transactions' => 'İşlem defteri taranıyor',
    'get_saving_goals' => 'Hedefler kontrol ediliyor',
    'list_subscriptions' => 'Tekrarlayan ödemelere bakılıyor',
    'generate_financial_visual' => 'Eğitici görsel hazırlanıyor',
    'generate_monthly_report' => 'Aylık DOCX rapor oluşturuluyor',
    'create_saving_goal' || 'add_transaction' || 'set_category_budget' => 'Onay kartı hazırlanıyor',
    _ => '$toolName çalıştırılıyor',
  };
}

class _UiChatMessage {
  _UiChatMessage({
    required this.id,
    required this.role,
    required this.content,
    this.attachments = const [],
    this.receiptFilename,
  });

  final String id;
  final String role; // user | assistant
  String content;
  List<ChatAttachmentItem> attachments;
  ApprovalRequestItem? approval;
  final String? receiptFilename;
}

class _ToolTraceEntry {
  const _ToolTraceEntry({
    required this.id,
    required this.kind,
    required this.toolName,
    required this.payload,
  });

  final String id;
  final String kind; // call | result
  final String toolName;
  final Map<String, dynamic> payload;
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _picker = ImagePicker();
  final _voiceCapture = VoiceAudioCapture();

  String _activeTab = 'chat'; // chat | tools
  String? _conversationId;
  final List<_UiChatMessage> _messages = <_UiChatMessage>[];
  final List<_ToolTraceEntry> _toolTrace = <_ToolTraceEntry>[];

  bool _loadingHistory = false;
  bool _streaming = false;
  String? _activeToolStatus;
  String? _error;
  bool _autoSpeak = false;
  String? _speakingMessageId;

  // Pending receipt attachment
  Uint8List? _pendingReceiptBytes;
  String? _pendingReceiptName;
  String? _pendingReceiptMime;

  // Voice states
  bool _micRecording = false;
  bool _transcribingMic = false;
  String _voiceMode = 'idle'; // idle | connecting | listening | thinking | speaking | muted
  bool _voiceLoopRunning = false;
  GeminiLiveVoiceSession? _liveSession;
  String? _downloadingReportId;

  int _lastRevision = -1;
  bool _hintDismissed = false;

  @override
  void dispose() {
    _stopAllVoice();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = context.watch<AppState>();
    _hintDismissed = appState.store.readVoiceHintDismissed();

    final pending = appState.consumePendingChat();
    if (pending != null) {
      if (pending.startNew) {
        _resetConversationState(clearStore: false);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _sendMessage(overrideText: pending.message);
      });
    } else if (_lastRevision != appState.dataRevision) {
      _lastRevision = appState.dataRevision;
      final savedId = appState.store.readActiveConversationId();
      if (savedId != null && savedId.isNotEmpty && savedId != _conversationId) {
        unawaited(_loadConversation(savedId));
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _resetConversationState({bool clearStore = true}) {
    setState(() {
      _conversationId = null;
      _messages.clear();
      _toolTrace.clear();
      _error = null;
      _activeToolStatus = null;
    });
    if (clearStore) {
      unawaited(context.read<AppState>().store.writeActiveConversationId(null));
    }
  }

  Future<void> _loadConversation(String convId) async {
    final appState = context.read<AppState>();
    setState(() {
      _loadingHistory = true;
      _error = null;
    });
    try {
      final data = await appState.api.get<ConversationMessages>(
        '/api/conversations/$convId/messages?limit=200',
        (json) => ConversationMessages.fromJson(Map<String, dynamic>.from(json as Map)),
      );
      if (!mounted) return;
      final loadedMessages = <_UiChatMessage>[];
      final loadedTools = <_ToolTraceEntry>[];
      for (final dto in data.messages) {
        if (dto.role == 'tool') {
          loadedTools.add(
            _ToolTraceEntry(
              id: dto.id,
              kind: 'result',
              toolName: dto.toolName ?? 'tool',
              payload: <String, dynamic>{'output': dto.content},
            ),
          );
          continue;
        }
        loadedMessages.add(
          _UiChatMessage(
            id: dto.id,
            role: dto.role == 'user' ? 'user' : 'assistant',
            content: dto.content,
            attachments: chatAttachmentsFromHistory(dto.attachments, idPrefix: '${dto.id}-'),
          ),
        );
      }
      setState(() {
        _conversationId = data.conversationId;
        _messages
          ..clear()
          ..addAll(loadedMessages);
        _toolTrace
          ..clear()
          ..addAll(loadedTools);
        _loadingHistory = false;
      });
      _scrollToBottom();
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _loadingHistory = false;
        _error = err is ApiError ? err.detail : 'Sohbet geçmişi yüklenemedi.';
      });
    }
  }

  Future<String> _sendMessage({
    String? overrideText,
    String? approvalId,
    String? approvalDecision,
  }) async {
    final text = (overrideText ?? _inputCtrl.text).trim();
    if (text.isEmpty && _pendingReceiptBytes == null && approvalId == null) {
      return '';
    }
    if (_streaming) return '';

    final appState = context.read<AppState>();
    final receiptBytes = _pendingReceiptBytes;
    final receiptName = _pendingReceiptName;
    final receiptMime = _pendingReceiptMime;

    if (overrideText == null) _inputCtrl.clear();

    final userMsg = _UiChatMessage(
      id: 'user-${DateTime.now().microsecondsSinceEpoch}',
      role: 'user',
      content: text.isNotEmpty ? text : 'Fiş görselini analiz et.',
      receiptFilename: receiptName,
    );
    final assistantMsg = _UiChatMessage(
      id: 'asst-${DateTime.now().microsecondsSinceEpoch}',
      role: 'assistant',
      content: '',
      attachments: <_UiChatMessage>[].isEmpty ? <ChatAttachmentItem>[] : const [],
    );

    setState(() {
      _messages.add(userMsg);
      _messages.add(assistantMsg);
      _streaming = true;
      _error = null;
      _activeToolStatus = null;
      _pendingReceiptBytes = null;
      _pendingReceiptName = null;
      _pendingReceiptMime = null;
    });
    _scrollToBottom();

    try {
      final body = <String, dynamic>{
        'message': userMsg.content,
        if (_conversationId != null) 'conversation_id': _conversationId,
        if (receiptBytes != null) 'receipt_image_base64': base64Encode(receiptBytes),
        'receipt_filename': ?receiptName,
        'receipt_content_type': ?receiptMime,
        'approval_id': ?approvalId,
        'approval_decision': ?approvalDecision,
      };

      await for (final event in appState.api.streamChat(body)) {
        if (!mounted) break;
        switch (event) {
          case ChatMessageStartEvent(:final conversationId):
            if (conversationId.isNotEmpty) {
              _conversationId = conversationId;
              unawaited(appState.store.writeActiveConversationId(conversationId));
            }
          case ChatToolCallEvent(:final toolName, :final input):
            setState(() {
              _activeToolStatus = _describeTool(toolName);
              _toolTrace.add(
                _ToolTraceEntry(
                  id: 'call-${DateTime.now().microsecondsSinceEpoch}',
                  kind: 'call',
                  toolName: toolName,
                  payload: input,
                ),
              );
            });
          case ChatToolResultEvent(:final toolName, :final result):
            setState(() {
              _activeToolStatus = null;
              _toolTrace.add(
                _ToolTraceEntry(
                  id: 'res-${DateTime.now().microsecondsSinceEpoch}',
                  kind: 'result',
                  toolName: toolName,
                  payload: result,
                ),
              );
              final chart = extractChartFromPayload(result);
              if (chart != null) {
                assistantMsg.attachments = [
                  ...assistantMsg.attachments,
                  ChatChartAttachment(
                    id: 'chart-${assistantMsg.attachments.length}',
                    spec: chart,
                  ),
                ];
              }
              if (toolName == 'generate_monthly_report' && result['download_url'] != null) {
                assistantMsg.attachments = [
                  ...assistantMsg.attachments,
                  ChatReportAttachment(
                    id: 'rep-${assistantMsg.attachments.length}',
                    reportId: result['report_id']?.toString() ?? 'report',
                    downloadUrl: result['download_url'].toString(),
                    filename: result['filename']?.toString() ?? 'cuzdan-kocu-raporu.docx',
                    title: result['title']?.toString() ?? 'Aylık Koç Raporu',
                    format: result['format']?.toString() ?? 'docx',
                  ),
                ];
              }
            });
            _scrollToBottom();
          case ChatImageEvent(:final imageUrl, :final altText):
            if (imageUrl.isNotEmpty) {
              setState(() {
                assistantMsg.attachments = [
                  ...assistantMsg.attachments,
                  ChatImageAttachment(
                    id: 'img-${assistantMsg.attachments.length}',
                    imageUrl: imageUrl,
                    altText: altText,
                  ),
                ];
              });
              _scrollToBottom();
            }
          case ChatApprovalRequiredEvent(
              :final approvalId,
              :final toolName,
              :final actionLabel,
              :final summary,
              :final details,
              :final input,
            ):
            setState(() {
              assistantMsg.approval = ApprovalRequestItem(
                approvalId: approvalId,
                toolName: toolName,
                actionLabel: actionLabel,
                summary: summary,
                details: details,
                input: input,
              );
            });
            _scrollToBottom();
          case ChatDeltaEvent(:final content):
            setState(() {
              assistantMsg.content += content;
            });
            _scrollToBottom();
          case ChatDoneEvent(:final conversationId):
            if (conversationId.isNotEmpty) {
              _conversationId = conversationId;
              unawaited(appState.store.writeActiveConversationId(conversationId));
            }
            appState.notifyDataChanged();
        }
      }

      if (mounted) {
        setState(() {
          _streaming = false;
          _activeToolStatus = null;
        });
        if (_autoSpeak && assistantMsg.content.trim().isNotEmpty && _voiceMode == 'idle') {
          unawaited(_speakMessage(assistantMsg));
        }
      }
      return assistantMsg.content;
    } catch (err) {
      if (mounted) {
        setState(() {
          _streaming = false;
          _activeToolStatus = null;
          _error = err is ApiError ? err.detail : 'Koç yanıtı alınamadı.';
        });
      }
      return assistantMsg.content;
    }
  }

  Future<void> _handleApproval(_UiChatMessage msg, ApprovalRequestItem req, bool approve) async {
    setState(() {
      msg.approval = req.copyWith(status: approve ? 'approved' : 'rejected');
    });
    await _sendMessage(
      overrideText: approve
          ? 'Onaylıyorum: ${req.actionLabel} işlemini uygula.'
          : 'Vazgeçtim, ${req.actionLabel} işlemini yapma.',
      approvalId: req.approvalId,
      approvalDecision: approve ? 'approved' : 'rejected',
    );
  }

  Future<void> _speakMessage(_UiChatMessage msg) async {
    final appState = context.read<AppState>();
    if (_speakingMessageId == msg.id) {
      await appState.tts.stop();
      if (mounted) setState(() => _speakingMessageId = null);
      return;
    }
    setState(() => _speakingMessageId = msg.id);
    try {
      await appState.tts.speak(msg.content);
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err is ApiError ? err.detail : 'Sesli okuma başarısız.')),
        );
      }
    } finally {
      if (mounted && _speakingMessageId == msg.id) {
        setState(() => _speakingMessageId = null);
      }
    }
  }

  Future<void> _pickReceiptImage(ImageSource source) async {
    try {
      final file = await _picker.pickImage(source: source, maxWidth: 1600, imageQuality: 84);
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) {
        setState(() => _error = 'Görsel boyutu en fazla 5 MB olabilir.');
        return;
      }
      final name = file.name.toLowerCase();
      setState(() {
        _pendingReceiptBytes = bytes;
        _pendingReceiptName = file.name;
        _pendingReceiptMime = name.endsWith('.png')
            ? 'image/png'
            : (name.endsWith('.webp') ? 'image/webp' : 'image/jpeg');
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Görsel seçilemedi.');
    }
  }

  Future<void> _downloadReport(ChatReportAttachment report) async {
    final appState = context.read<AppState>();
    setState(() => _downloadingReportId = report.reportId);
    try {
      final bytes = await appState.api.downloadBytes(report.downloadUrl);
      await saveAndShareBytes(
        bytes: bytes,
        filename: report.filename,
        mimeType: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        subject: report.title,
      );
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err is ApiError ? err.detail : 'Rapor indirilemedi.')),
        );
      }
    } finally {
      if (mounted) setState(() => _downloadingReportId = null);
    }
  }

  Future<void> _toggleMic() async {
    if (_micRecording) {
      setState(() {
        _micRecording = false;
        _transcribingMic = true;
      });
      try {
        final appState = context.read<AppState>();
        final wav = await _voiceCapture.stopAndBuildWav();
        if (wav == null) {
          if (mounted) setState(() => _transcribingMic = false);
          return;
        }
        final res = await appState.api.uploadMultipart<Map<String, dynamic>>(
          '/api/stt',
          (json) => Map<String, dynamic>.from(json as Map),
          fieldName: 'audio',
          bytes: wav,
          filename: 'recording.wav',
          contentType: 'audio/wav',
        );
        final transcript = res['text']?.toString().trim() ?? '';
        if (mounted) {
          setState(() {
            _transcribingMic = false;
            if (transcript.isNotEmpty) {
              _inputCtrl.text = _inputCtrl.text.isEmpty ? transcript : '${_inputCtrl.text} $transcript';
            }
          });
        }
      } catch (err) {
        if (mounted) {
          setState(() {
            _transcribingMic = false;
            _error = err is ApiError ? err.detail : 'Ses metne çevrilemedi.';
          });
        }
      }
      return;
    }

    try {
      await _stopAllVoice();
      await _voiceCapture.startManualCapture();
      if (mounted) setState(() => _micRecording = true);
    } catch (err) {
      if (mounted) {
        setState(() => _error = err.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  Future<void> _startLiveVoice() async {
    if (_voiceMode != 'idle') {
      await _stopAllVoice();
      return;
    }
    final appState = context.read<AppState>();
    setState(() {
      _voiceMode = 'connecting';
      _error = null;
    });

    try {
      final session = await appState.api.post<VoiceSessionResponse>(
        '/api/voice/session',
        (json) => VoiceSessionResponse.fromJson(Map<String, dynamic>.from(json as Map)),
      );
      if (!mounted) return;

      if (session.mode == 'realtime' &&
          session.ephemeralToken != null &&
          session.model != null) {
        final live = GeminiLiveVoiceSession(
          token: session.ephemeralToken!,
          model: session.model!,
          voiceName: session.voiceName ?? 'Aoede',
          onStatus: (st) {
            if (!mounted) return;
            setState(() => _voiceMode = st == 'closed' ? 'idle' : st);
          },
          onError: (msg) {
            if (!mounted) return;
            setState(() => _error = msg);
          },
          runCoachTurn: (prompt) => _sendMessage(overrideText: prompt),
        );
        _liveSession = live;
        await live.start();
      } else {
        _voiceLoopRunning = true;
        unawaited(_runCascadeVoiceLoop());
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _voiceMode = 'idle';
          _error = err is ApiError ? err.detail : 'Canlı ses oturumu başlatılamadı.';
        });
      }
    }
  }

  Future<void> _runCascadeVoiceLoop() async {
    final appState = context.read<AppState>();
    while (_voiceLoopRunning && mounted) {
      if (_voiceMode == 'muted') {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        continue;
      }
      setState(() => _voiceMode = 'listening');
      final completer = Completer<Uint8List?>();

      await _voiceCapture.startCascadeTurn(
        onSpeechStart: () {
          unawaited(appState.tts.stop());
        },
        onTurnCaptured: (wavBytes) {
          if (!completer.isCompleted) completer.complete(wavBytes);
        },
        onError: (err) {
          if (mounted) setState(() => _error = err);
          if (!completer.isCompleted) completer.complete(null);
        },
      );

      final wav = await completer.future;
      if (!_voiceLoopRunning || !mounted) break;
      if (wav == null) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        continue;
      }

      setState(() => _voiceMode = 'thinking');
      try {
        final stt = await appState.api.uploadMultipart<Map<String, dynamic>>(
          '/api/stt',
          (json) => Map<String, dynamic>.from(json as Map),
          fieldName: 'audio',
          bytes: wav,
          filename: 'turn.wav',
          contentType: 'audio/wav',
        );
        final text = stt['text']?.toString().trim() ?? '';
        if (text.isEmpty || !_voiceLoopRunning || !mounted) continue;

        final reply = await _sendMessage(overrideText: text);
        if (reply.trim().isNotEmpty && _voiceLoopRunning && mounted) {
          setState(() => _voiceMode = 'speaking');
          await appState.tts.speak(reply);
        }
      } catch (err) {
        if (mounted) {
          setState(() => _error = err is ApiError ? err.detail : 'Sesli tur başarısız.');
        }
      }
    }
    if (mounted) setState(() => _voiceMode = 'idle');
  }

  Future<void> _stopAllVoice() async {
    _voiceLoopRunning = false;
    _micRecording = false;
    await _voiceCapture.cancel();
    await _liveSession?.stop();
    _liveSession = null;
    if (mounted) {
      await context.read<AppState>().tts.stop();
      setState(() => _voiceMode = 'idle');
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final isKid = appState.isKidMode;
    final palette = context.ledger;
    final suggestions = isKid ? _kidSuggestions : _standardSuggestions;

    if (isKid && _activeTab == 'tools') _activeTab = 'chat';

    return Column(
      children: [
        // Compact header strip
        Container(
          color: palette.card,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              if (!isKid)
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'chat', label: Text('Sohbet')),
                        ButtonSegment(value: 'tools', label: Text('Araç izi')),
                      ],
                      selected: {_activeTab},
                      onSelectionChanged: (s) => setState(() => _activeTab = s.first),
                    ),
                  ),
                )
              else
                const StampLabel(text: 'Çocuk Koçu'),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: _autoSpeak ? 'Sesli oku açık' : 'Sesli oku kapalı',
                onPressed: () => setState(() => _autoSpeak = !_autoSpeak),
                icon: Icon(
                  _autoSpeak ? Icons.volume_up_rounded : Icons.volume_off_outlined,
                  color: _autoSpeak ? palette.primary : palette.mutedForeground,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Sohbet geçmişi',
                onPressed: () => appState.navigateTo(AppRoute.chatHistory),
                icon: const Icon(Icons.history_rounded),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Yeni sohbet',
                onPressed: _streaming ? null : () => _resetConversationState(),
                icon: const Icon(Icons.add_comment_outlined),
              ),
            ],
          ),
        ),
        if (_voiceMode != 'idle')
          _VoiceSessionStrip(
            voiceMode: _voiceMode,
            onToggleMute: () => setState(() {
              _voiceMode = _voiceMode == 'muted' ? 'listening' : 'muted';
            }),
            onStop: _stopAllVoice,
          ),
        if (!_hintDismissed && _voiceMode == 'idle')
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: palette.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: palette.primary.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  Icon(Icons.mic_none_rounded, size: 17, color: palette.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'İpucu: Mikrofonla dikte edebilir veya kulaklık simgesiyle canlı sesli konuşabilirsin.',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () async {
                      await appState.store.writeVoiceHintDismissed(true);
                      if (mounted) setState(() => _hintDismissed = true);
                    },
                    icon: const Icon(Icons.close_rounded, size: 16),
                  ),
                ],
              ),
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: ErrorBanner(message: _error!, onDismiss: () => setState(() => _error = null)),
          ),
        Expanded(
          child: _activeTab == 'tools'
              ? _buildToolTraceList(context, palette)
              : _buildChatBody(context, palette, suggestions, appState),
        ),
        _buildComposer(context, palette),
      ],
    );
  }

  Widget _buildToolTraceList(BuildContext context, LedgerPalette palette) {
    if (_toolTrace.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Bu sohbette henüz çalışan koç aracı yok.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: _toolTrace.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final item = _toolTrace[index];
        return LedgerSheet(
          showMarginRule: false,
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  StampLabel(text: item.kind == 'call' ? 'Çağrı' : 'Sonuç'),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(item.toolName, style: context.displayStyle(size: 14)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                const JsonEncoder.withIndent('  ').convert(item.payload),
                maxLines: 8,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(fontFamily: 'monospace'),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildChatBody(
    BuildContext context,
    LedgerPalette palette,
    List<String> suggestions,
    AppState appState,
  ) {
    if (_loadingHistory) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_messages.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          LedgerSheet(
            showBinderHoles: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow('Proaktif Finans Koçu'),
                const SizedBox(height: 6),
                Text(
                  appState.isKidMode ? 'Selam! Kumbaran için ne soralım?' : 'Cüzdan Koçu ile sohbet',
                  style: context.displayStyle(size: 22),
                ),
                const SizedBox(height: 6),
                Text(
                  'Kendi harcama kayıtların, hedeflerin, aboneliklerin ve finans kavramları hakkında soru sorabilir, fiş görseli paylaşabilirsin.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in suggestions)
                      ActionChip(
                        label: Text(s),
                        onPressed: () => _sendMessage(overrideText: s),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView.builder(
      controller: _scrollCtrl,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
      itemCount: _messages.length + (_activeToolStatus != null ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _messages.length) {
          return Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: 10),
                Text(
                  '$_activeToolStatus...',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(color: palette.mutedForeground),
                ),
              ],
            ),
          );
        }

        final msg = _messages[index];
        final isUser = msg.role == 'user';
        if (isUser) {
          return Align(
            alignment: Alignment.centerRight,
            child: Container(
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: palette.primary,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (msg.receiptFilename != null) ...[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.receipt_long_rounded, size: 14, color: palette.onPrimary),
                        const SizedBox(width: 5),
                        Text(
                          msg.receiptFilename!,
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.onPrimary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                  ],
                  SelectableText(
                    msg.content,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: palette.onPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: ReceiptTape(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.account_balance_wallet_outlined, size: 16, color: palette.primary),
                    const SizedBox(width: 6),
                    Text('Cüzdan Koçu', style: context.displayStyle(size: 14, color: palette.primary)),
                    const Spacer(),
                    if (msg.content.trim().isNotEmpty && !_streaming)
                      TextButton.icon(
                        onPressed: () => _speakMessage(msg),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        icon: Icon(
                          _speakingMessageId == msg.id
                              ? Icons.stop_circle_outlined
                              : Icons.volume_up_outlined,
                          size: 16,
                        ),
                        label: Text(_speakingMessageId == msg.id ? 'Durdur' : 'Sesli oku'),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                if (msg.content.isEmpty && _streaming)
                  Text(
                    'Düşünüyor...',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
                  )
                else
                  _SimpleMarkdownText(text: msg.content),
                for (final att in msg.attachments) ...[
                  if (att is ChatChartAttachment)
                    ChatChartWidget(spec: att.spec)
                  else if (att is ChatImageAttachment)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.network(
                          appState.api.resolveMediaUrl(att.imageUrl),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            padding: const EdgeInsets.all(12),
                            color: palette.muted.withValues(alpha: 0.4),
                            child: Text(att.altText, style: Theme.of(context).textTheme.labelSmall),
                          ),
                        ),
                      ),
                    )
                  else if (att is ChatReportAttachment)
                    Container(
                      margin: const EdgeInsets.only(top: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: palette.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: palette.primary.withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.description_outlined, color: palette.primary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(att.title, style: context.displayStyle(size: 14)),
                                Text(att.filename, style: Theme.of(context).textTheme.labelSmall),
                              ],
                            ),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: _downloadingReportId == att.reportId
                                ? null
                                : () => _downloadReport(att),
                            icon: _downloadingReportId == att.reportId
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.download_rounded, size: 16),
                            label: const Text('İndir'),
                          ),
                        ],
                      ),
                    ),
                ],
                if (msg.approval != null) _buildApprovalCard(context, palette, msg, msg.approval!),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildApprovalCard(
    BuildContext context,
    LedgerPalette palette,
    _UiChatMessage msg,
    ApprovalRequestItem req,
  ) {
    final pending = req.status == 'pending';
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.primary.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Eyebrow('Onay gerekli'),
              const Spacer(),
              StampLabel(
                text: req.status == 'approved'
                    ? 'Onaylandı'
                    : (req.status == 'rejected' ? 'Reddedildi' : 'Bekliyor'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(req.actionLabel, style: context.displayStyle(size: 16)),
          const SizedBox(height: 4),
          Text(req.summary, style: Theme.of(context).textTheme.bodySmall),
          for (final d in req.details)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text('• $d', style: Theme.of(context).textTheme.labelSmall),
            ),
          if (pending) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _streaming ? null : () => _handleApproval(msg, req, false),
                    child: const Text('Reddet'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: _streaming ? null : () => _handleApproval(msg, req, true),
                    child: const Text('Onayla'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildComposer(BuildContext context, LedgerPalette palette) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: BoxDecoration(
        color: palette.card,
        border: Border(top: BorderSide(color: palette.border.withValues(alpha: 0.7))),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_pendingReceiptName != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: InputChip(
                  avatar: const Icon(Icons.receipt_long_rounded, size: 16),
                  label: Text(_pendingReceiptName!),
                  onDeleted: () => setState(() {
                    _pendingReceiptBytes = null;
                    _pendingReceiptName = null;
                    _pendingReceiptMime = null;
                  }),
                ),
              ),
            Row(
              children: [
                PopupMenuButton<ImageSource>(
                  tooltip: 'Fiş fotoğrafı ekle',
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  onSelected: _pickReceiptImage,
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: ImageSource.camera, child: Text('Kamera ile çek')),
                    PopupMenuItem(value: ImageSource.gallery, child: Text('Galeriden seç')),
                  ],
                ),
                IconButton(
                  tooltip: _voiceMode == 'idle' ? 'Canlı sesli sohbet' : 'Canlı sesi kapat',
                  onPressed: _startLiveVoice,
                  icon: Icon(
                    _voiceMode == 'idle' ? Icons.headphones_outlined : Icons.headset_off_rounded,
                    color: _voiceMode == 'idle' ? palette.foreground : palette.primary,
                  ),
                ),
                IconButton(
                  tooltip: _micRecording ? 'Kaydı durdur' : 'Sesli dikte',
                  onPressed: _transcribingMic ? null : _toggleMic,
                  icon: _transcribingMic
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          _micRecording ? Icons.stop_circle_rounded : Icons.mic_none_rounded,
                          color: _micRecording ? palette.destructive : palette.foreground,
                        ),
                ),
                Expanded(
                  child: TextField(
                    controller: _inputCtrl,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendMessage(),
                    decoration: const InputDecoration(
                      hintText: 'Koça bir şey sor...',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filled(
                  tooltip: 'Gönder',
                  onPressed: _streaming ? null : () => _sendMessage(),
                  icon: _streaming
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: palette.onPrimary),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _VoiceSessionStrip extends StatelessWidget {
  const _VoiceSessionStrip({
    required this.voiceMode,
    required this.onToggleMute,
    required this.onStop,
  });

  final String voiceMode;
  final VoidCallback onToggleMute;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    final label = switch (voiceMode) {
      'connecting' => 'Canlı ses bağlanıyor...',
      'listening' => 'Dinliyorum — konuşabilirsin',
      'thinking' => 'Koç düşünüyor...',
      'speaking' => 'Koç konuşuyor...',
      'muted' => 'Mikrofon sessize alındı',
      _ => 'Canlı ses açık',
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      color: palette.primary.withValues(alpha: 0.14),
      child: Row(
        children: [
          Icon(Icons.graphic_eq_rounded, size: 18, color: palette.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: palette.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: voiceMode == 'muted' ? 'Sesi aç' : 'Sessize al',
            onPressed: onToggleMute,
            icon: Icon(voiceMode == 'muted' ? Icons.mic_off_rounded : Icons.mic_rounded, size: 18),
          ),
          TextButton(onPressed: onStop, child: const Text('Bitir')),
        ],
      ),
    );
  }
}

class _SimpleMarkdownText extends StatelessWidget {
  const _SimpleMarkdownText({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    final lines = text.split('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final line in lines)
          if (line.trim().isEmpty)
            const SizedBox(height: 6)
          else if (line.startsWith('### ') || line.startsWith('## ') || line.startsWith('# '))
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 3),
              child: Text(
                line.replaceFirst(RegExp(r'^#{1,3}\s+'), ''),
                style: context.displayStyle(size: 16),
              ),
            )
          else if (line.trimLeft().startsWith('- ') || line.trimLeft().startsWith('• '))
            Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('• ', style: TextStyle(fontWeight: FontWeight.w900, color: palette.primary)),
                  Expanded(
                    child: _RichBoldSpan(
                      raw: line.trimLeft().replaceFirst(RegExp(r'^[-•]\s+'), ''),
                    ),
                  ),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: _RichBoldSpan(raw: line),
            ),
      ],
    );
  }
}

class _RichBoldSpan extends StatelessWidget {
  const _RichBoldSpan({required this.raw});
  final String raw;

  @override
  Widget build(BuildContext context) {
    final parts = raw.split('**');
    return SelectableText.rich(
      TextSpan(
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.45),
        children: [
          for (var i = 0; i < parts.length; i++)
            TextSpan(
              text: parts[i],
              style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w800) : null,
            ),
        ],
      ),
    );
  }
}
