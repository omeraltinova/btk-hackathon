// Live Coach Chat screen mirroring `ChatStream.tsx` with 100% feature parity:
// - SSE streaming (`POST /api/chat/stream`), conversation hydration & handoffs
// - `Sohbet` / `Araç izi` panels (`Araç izi` hidden in KidLite)
// - Inline charts (`ChatChartCard`), concept images, authenticated DOCX report
//   download & share, and inline `Onay fişi` (`Onayla` / `Reddet`)
// - Receipt photo upload in chat (`<= 5 MB` JPG/PNG/WEBP)
// - Auto-TTS toggle (default ON in KidLite) + per-message speaker button
// - One-shot STT mic + continuous Live/Cascade voice session (`Headphones`)

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_state.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../core/voice_service.dart';
import '../../models/models.dart';
import '../../widgets/ledger_charts.dart';
import '../../widgets/ledger_primitives.dart';
import '../../widgets/markdown_text.dart';
import '../../widgets/receipt_scanner_widgets.dart';
import 'chat_history_sheet.dart';

const List<String> _kAdultSuggestions = <String>[
  'Bu ay markete ne kadar harcadım?',
  'Market harcamam ay ay nasıl değişti?',
  'Hedeflerimi göster',
  'Aboneliklerim nasıl gidiyor?',
  'Çocuğuma faiz nedir kumbarayla anlat',
];

const List<String> _kKidSuggestions = <String>[
  'Harçlığımı nasıl biriktiririm?',
  'Faiz nedir, kumbarayla anlatır mısın?',
  'Bu ay nereye para harcamışım?',
  'Bayram paramı nasıl saklamalıyım?',
];

class _UiChatMessage {
  _UiChatMessage({
    required this.id,
    required this.role,
    required this.content,
    this.isStreaming = false,
    List<ChatAttachmentItem>? attachments,
  }) : attachments = attachments ?? <ChatAttachmentItem>[];

  final String id;
  final String role; // 'user' | 'assistant'
  String content;
  bool isStreaming;
  final List<ChatAttachmentItem> attachments;
  ApprovalRequestItem? approval;
}

class _ToolTraceEntry {
  _ToolTraceEntry({
    required this.id,
    required this.name,
    required this.status,
    required this.detail,
  });

  final String id;
  final String name;
  String status; // 'running' | 'done'
  String detail;
}

class _PendingReceipt {
  const _PendingReceipt({
    required this.filename,
    required this.contentType,
    required this.base64Data,
  });

  final String filename;
  final String contentType;
  final String base64Data;
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final ImagePicker _picker = ImagePicker();

  final List<_UiChatMessage> _messages = <_UiChatMessage>[];
  final List<_ToolTraceEntry> _toolTraces = <_ToolTraceEntry>[];

  String _panel = 'chat'; // 'chat' | 'tools'
  String? _conversationId;
  _PendingReceipt? _attachedReceipt;
  bool _streaming = false;
  bool _hydrating = false;
  bool _cancelRequested = false;
  String? _error;

  // Voice & TTS state.
  TtsManager? _tts;
  OneShotVoiceRecorder? _oneShotRecorder;
  GeminiLiveMobileSession? _liveSession;
  CascadeUtteranceDetector? _cascadeDetector;
  bool _autoReadAloud = false;
  bool _autoReadInitialized = false;
  String? _speakingMsgId;
  bool _recordingOneShot = false;
  bool _transcribingOneShot = false;

  String _voiceSessionMode = 'off'; // 'off' | 'cascade' | 'gemini-live'
  String _voiceStatus = 'idle';
  String? _voicePauseReason; // 'user' | 'approval' | null
  String? _downloadingReportId;

  int? _loadedRevision;
  int _idCounter = 0;

  String _nextLocalId(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}-${_idCounter++}';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppStateScope.of(context);
    _tts ??= TtsManager(api: state.api);
    _oneShotRecorder ??= OneShotVoiceRecorder(api: state.api);

    if (!_autoReadInitialized) {
      _autoReadInitialized = true;
      _autoReadAloud = state.isKidMode;
    }

    if (_loadedRevision != state.profileRevision) {
      _loadedRevision = state.profileRevision;
      _bootstrapChat();
    } else {
      final handoff = state.consumePendingChatHandoff();
      if (handoff != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _runHandoff(handoff);
        });
      }
    }
  }

  @override
  void dispose() {
    _cancelRequested = true;
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    _tts?.dispose();
    _oneShotRecorder?.dispose();
    _liveSession?.stop();
    _cascadeDetector?.dispose();
    super.dispose();
  }

  Future<void> _bootstrapChat() async {
    final state = AppStateScope.of(context);
    await _stopVoiceSession();
    final pending = state.consumePendingChatHandoff();
    if (pending != null) {
      await _runHandoff(pending);
      return;
    }

    final savedConvId = state.activeConversationId;
    if (savedConvId != null && savedConvId.isNotEmpty) {
      await _hydrateConversation(savedConvId);
      return;
    }

    setState(() {
      _hydrating = true;
      _error = null;
    });
    try {
      final list = await state.api.listConversations(limit: 1);
      if (!mounted) return;
      if (list.isNotEmpty) {
        await _hydrateConversation(list.first.id);
      } else {
        setState(() {
          _messages.clear();
          _toolTraces.clear();
          _conversationId = null;
          _hydrating = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _hydrating = false);
    }
  }

  Future<void> _runHandoff(PendingChatHandoff handoff) async {
    if (handoff.startNew) {
      setState(() {
        _messages.clear();
        _toolTraces.clear();
        _conversationId = null;
      });
    }
    await _sendMessage(handoff.message, resetConversation: handoff.startNew);
  }

  Future<void> _hydrateConversation(String convId) async {
    final state = AppStateScope.of(context);
    setState(() {
      _hydrating = true;
      _error = null;
    });
    try {
      final thread = await state.api.getConversationMessages(convId);
      if (!mounted) return;
      final restored = <_UiChatMessage>[];
      for (final m in thread.messages) {
        if (m.role == 'tool') continue;
        restored.add(
          _UiChatMessage(
            id: m.id,
            role: m.role == 'user' ? 'user' : 'assistant',
            content: m.content,
            attachments: List<ChatAttachmentItem>.from(m.attachments),
          ),
        );
      }
      await state.rememberActiveConversationId(convId);
      if (!mounted) return;
      setState(() {
        _conversationId = convId;
        _messages
          ..clear()
          ..addAll(restored);
        _toolTraces.clear();
        _hydrating = false;
      });
      _scrollToBottom();
    } catch (_) {
      if (!mounted) return;
      await state.rememberActiveConversationId(null);
      setState(() {
        _conversationId = null;
        _hydrating = false;
      });
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  String _describeToolInput(Map<String, Object?> input) {
    if (input.containsKey('chart_type')) {
      final ct = switch (input['chart_type']) {
        'pie' => 'Pasta grafik',
        'monthly' => 'Aylık trend',
        _ => 'Çubuk grafik',
      };
      final days = input['days'] is num ? (input['days'] as num).toInt() : 30;
      return '$ct / son $days gün';
    }
    if (input.containsKey('category') || input.containsKey('days')) {
      final cat = input['category'] is String
          ? input['category'] as String
          : 'Tüm kategoriler';
      final days = input['days'] is num ? (input['days'] as num).toInt() : 30;
      return '$cat / son $days gün';
    }
    if (input.containsKey('only_active')) return 'Aktif kayıtlar';
    if (input.containsKey('status')) {
      return input['status'] == 'all' ? 'Tüm hedefler' : 'Aktif hedefler';
    }
    if (input['filename'] != null) return input['filename'].toString();
    if (input['concept'] != null) return input['concept'].toString();
    if (input.containsKey('scenario')) return 'Senaryo simülasyonu';
    return 'Güvenli oturum kapsamı';
  }

  String _describeToolResult(ToolResultEvent event) {
    final r = event.result;
    if (event.toolName == 'get_spending') {
      final total = r['total_amount_formatted']?.toString() ?? '0,00 ₺';
      final count = r['transaction_count'] ?? 0;
      return '$total / $count işlem';
    }
    if (event.toolName == 'get_subscriptions') {
      final net = r['monthly_net_total_formatted']?.toString() ?? '0,00 ₺';
      final count = r['count'] ?? 0;
      return '$net net / $count kayıt';
    }
    if (event.toolName == 'analyze_receipt') {
      final m = r['merchant']?.toString() ?? 'Fiş';
      final a = r['amount']?.toString();
      return a != null && a.isNotEmpty ? '$m / ${formatAmountString(a)}' : m;
    }
    if (event.toolName == 'visualize_spending') {
      return 'Grafik hazır / ${r['total_amount_formatted'] ?? '0,00 ₺'}';
    }
    if (event.toolName == 'generate_monthly_report') {
      return r['download_url'] != null ? 'Rapor hazır' : 'Rapor oluşturulamadı';
    }
    if (event.toolName == 'illustrate_concept') {
      return r['image_url'] != null ? 'Görsel hazır' : 'Görsel hazırlanamadı';
    }
    return 'Sonuç alındı';
  }

  Future<String> _sendMessage(
    String rawText, {
    bool resetConversation = false,
    String? approvalId,
    String? approvalDecision,
    bool speakOverride = false,
  }) async {
    final text = rawText.trim();
    if (text.isEmpty || _streaming) return '';

    final state = AppStateScope.of(context);
    final receiptToSend = approvalId == null ? _attachedReceipt : null;

    if (resetConversation) {
      await state.rememberActiveConversationId(null);
      _conversationId = null;
    }

    final userMsg = _UiChatMessage(
      id: _nextLocalId('user'),
      role: 'user',
      content: receiptToSend != null
          ? '$text\n\n*(Ekli fiş: ${receiptToSend.filename})*'
          : text,
    );
    final assistantMsg = _UiChatMessage(
      id: _nextLocalId('assistant'),
      role: 'assistant',
      content: '',
      isStreaming: true,
    );

    setState(() {
      _error = null;
      _streaming = true;
      _cancelRequested = false;
      if (receiptToSend != null) _attachedReceipt = null;
      _messages.add(userMsg);
      _messages.add(assistantMsg);
    });
    _inputCtrl.clear();
    _scrollToBottom();

    var hasPendingApproval = false;

    try {
      await state.api.streamChat(
        message: text,
        conversationId: resetConversation ? null : _conversationId,
        receiptImageBase64: receiptToSend?.base64Data,
        receiptFilename: receiptToSend?.filename,
        receiptContentType: receiptToSend?.contentType,
        approvalId: approvalId,
        approvalDecision: approvalDecision,
        isCancelled: () => _cancelRequested || !mounted,
        onEvent: (ChatStreamEvent event) {
          if (!mounted) return;
          if (_conversationId != event.conversationId) {
            _conversationId = event.conversationId;
            state.rememberActiveConversationId(event.conversationId);
          }

          setState(() {
            switch (event) {
              case MessageStartEvent():
                break;
              case ToolCallEvent():
                _toolTraces.add(
                  _ToolTraceEntry(
                    id: _nextLocalId('tool'),
                    name: event.toolName,
                    status: 'running',
                    detail: _describeToolInput(event.input),
                  ),
                );
              case ToolResultEvent():
                final runningIdx = _toolTraces.lastIndexWhere(
                  (_ToolTraceEntry t) =>
                      t.name == event.toolName && t.status == 'running',
                );
                if (runningIdx >= 0) {
                  _toolTraces[runningIdx]
                    ..status = 'done'
                    ..detail = _describeToolResult(event);
                }
                final chartSpec = ChatChartSpec.tryExtract(event.result);
                if (chartSpec != null) {
                  assistantMsg.attachments.add(
                    ChartChatAttachment(
                      id: _nextLocalId('chart'),
                      spec: chartSpec,
                    ),
                  );
                }
                if (event.toolName == 'generate_monthly_report') {
                  final rep = ReportChatAttachment.tryFromToolResult(
                    _nextLocalId('report'),
                    event.result,
                  );
                  if (rep != null) {
                    assistantMsg.attachments.add(rep);
                  }
                }
              case ImageStreamEvent():
                assistantMsg.attachments.add(
                  ImageChatAttachment(
                    id: _nextLocalId('img'),
                    imageUrl: event.imageUrl,
                    altText: event.altText,
                  ),
                );
              case ApprovalRequiredEvent():
                hasPendingApproval = true;
                assistantMsg.approval = event.approval;
              case DeltaStreamEvent():
                assistantMsg.content += event.content;
              case DoneStreamEvent():
                assistantMsg.isStreaming = false;
            }
          });
          _scrollToBottom();
        },
      );
    } catch (err) {
      if (mounted) {
        setState(() {
          assistantMsg.isStreaming = false;
          _error = err.toString();
          if (assistantMsg.content.isEmpty) {
            assistantMsg.content = 'Yanıt alınamadı: $err';
          }
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          assistantMsg.isStreaming = false;
          _streaming = false;
        });
      }
    }

    if (hasPendingApproval && _voiceSessionMode != 'off') {
      _pauseVoiceForApproval();
    }

    final shouldSpeak =
        (speakOverride || _autoReadAloud) && _voiceSessionMode != 'gemini-live';
    if (shouldSpeak && assistantMsg.content.trim().isNotEmpty && mounted) {
      await _speakMessage(assistantMsg);
    }

    return assistantMsg.content;
  }

  Future<void> _handleApprovalDecision(
    _UiChatMessage msg,
    ApprovalRequestItem approval,
    String decision,
  ) async {
    setState(() {
      msg.approval = approval.copyWith(status: decision);
    });
    final promptText = decision == 'approved'
        ? 'Bu işlemi onaylıyorum.'
        : 'Bu işlemi reddediyorum.';
    await _sendMessage(
      promptText,
      approvalId: approval.approvalId,
      approvalDecision: decision,
    );
    if (_voiceSessionMode == 'cascade' && _voicePauseReason == 'approval') {
      _voicePauseReason = null;
      await _startNextCascadeListen();
    }
  }

  Future<void> _speakMessage(_UiChatMessage msg) async {
    if (_speakingMsgId == msg.id) {
      await _tts?.stop();
      if (mounted) setState(() => _speakingMsgId = null);
      return;
    }
    setState(() => _speakingMsgId = msg.id);
    try {
      await _tts?.speak(msg.content);
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(
          context,
        )?.showSnackBar(SnackBar(content: Text('Sesli okuma başarısız: $err')));
      }
    } finally {
      if (mounted && _speakingMsgId == msg.id) {
        setState(() => _speakingMsgId = null);
      }
    }
  }

  Future<void> _attachReceiptImage() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 2000,
        imageQuality: 86,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) {
        if (!mounted) return;
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('Fiş görseli en fazla 5 MB olabilir.')),
        );
        return;
      }
      final name = picked.name.isEmpty ? 'sohbet-fisi.jpg' : picked.name;
      final mime = picked.mimeType ?? inferImageMimeType(name);
      setState(() {
        _attachedReceipt = _PendingReceipt(
          filename: name,
          contentType: mime,
          base64Data: base64Encode(bytes),
        );
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(const SnackBar(content: Text('Görsel seçilemedi.')));
    }
  }

  Future<void> _toggleOneShotRecording() async {
    final state = AppStateScope.of(context);
    if (!state.voiceHintShown) {
      await state.markVoiceHintShown();
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text(
              'Konuşmanı bitirince mikrofona tekrar dokun; metin kutusuna yazılır.',
            ),
          ),
        );
      }
    }

    if (_recordingOneShot) {
      setState(() {
        _recordingOneShot = false;
        _transcribingOneShot = true;
      });
      try {
        final transcript = await _oneShotRecorder!.stopAndTranscribe();
        if (!mounted) return;
        if (transcript.isNotEmpty) {
          _inputCtrl.text = _inputCtrl.text.trim().isEmpty
              ? transcript
              : '${_inputCtrl.text.trim()} $transcript';
        }
      } catch (err) {
        if (!mounted) return;
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text(err.toString())));
      } finally {
        if (mounted) setState(() => _transcribingOneShot = false);
      }
      return;
    }

    try {
      await _tts?.stop();
      await _oneShotRecorder!.start();
      if (mounted) setState(() => _recordingOneShot = true);
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(err.toString())));
    }
  }

  // ===== Continuous Voice Session (Gemini Live + Cascade fallback) =====

  Future<void> _toggleVoiceSession() async {
    if (_voiceSessionMode != 'off') {
      await _stopVoiceSession();
      return;
    }

    final state = AppStateScope.of(context);
    setState(() {
      _voiceStatus = 'connecting';
      _voicePauseReason = null;
    });

    try {
      final session = await state.api.createVoiceSession();
      if (!mounted) return;

      if (session.mode == 'realtime' &&
          session.ephemeralToken != null &&
          session.ephemeralToken!.isNotEmpty) {
        final live = GeminiLiveMobileSession(
          token: session.ephemeralToken!,
          model:
              session.model ?? 'gemini-2.5-flash-native-audio-preview-12-2025',
          voiceName: session.voiceName ?? 'Kore',
          delegateCoachTurn: (String spoken) async {
            return _sendMessage(spoken);
          },
          onStatusChanged: (String st) {
            if (!mounted) return;
            if (st == 'closed') {
              setState(() {
                _voiceSessionMode = 'off';
                _voiceStatus = 'idle';
              });
            } else {
              setState(() => _voiceStatus = st);
            }
          },
          onError: (String msg) {
            if (!mounted) return;
            ScaffoldMessenger.maybeOf(context)
                ?.showSnackBar(SnackBar(content: Text(msg)));
          },
        );
        _liveSession = live;
        setState(() => _voiceSessionMode = 'gemini-live');
        await live.start();
      } else {
        // Cascade continuous loop (`VAD -> /api/stt -> coach -> /api/tts`).
        setState(() {
          _voiceSessionMode = 'cascade';
          _voiceStatus = 'listening';
        });
        await _startNextCascadeListen();
      }
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _voiceSessionMode = 'off';
        _voiceStatus = 'idle';
      });
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(err.toString())));
    }
  }

  Future<void> _startNextCascadeListen() async {
    if (!mounted ||
        _voiceSessionMode != 'cascade' ||
        _voicePauseReason != null) {
      return;
    }
    _cascadeDetector ??= CascadeUtteranceDetector(
      onSpeechStarted: () {
        if (mounted) setState(() => _voiceStatus = 'recording');
      },
      onUtteranceFileReady: (Uint8List wavBytes) async {
        if (!mounted || _voiceSessionMode != 'cascade') return;
        setState(() => _voiceStatus = 'thinking');
        try {
          final state = AppStateScope.of(context);
          final transcript = await state.api.transcribeAudio(
            bytes: wavBytes,
            filename: 'cascade-turn.wav',
            contentType: 'audio/wav',
          );
          if (!mounted || _voiceSessionMode != 'cascade') return;
          if (transcript.trim().isNotEmpty) {
            final reply = await _sendMessage(transcript);
            if (!mounted ||
                _voiceSessionMode != 'cascade' ||
                _voicePauseReason != null) {
              return;
            }
            if (reply.trim().isNotEmpty) {
              setState(() => _voiceStatus = 'speaking');
              await _tts?.speak(reply);
            }
          }
        } catch (_) {}
        if (mounted &&
            _voiceSessionMode == 'cascade' &&
            _voicePauseReason == null) {
          setState(() => _voiceStatus = 'listening');
          await _startNextCascadeListen();
        }
      },
      onEmptyOrError: () {
        if (mounted &&
            _voiceSessionMode == 'cascade' &&
            _voicePauseReason == null) {
          Future<void>.delayed(const Duration(milliseconds: 500), () {
            _startNextCascadeListen();
          });
        }
      },
    );

    try {
      setState(() => _voiceStatus = 'listening');
      await _cascadeDetector!.startListeningTurn();
    } catch (err) {
      if (!mounted) return;
      await _stopVoiceSession();
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(err.toString())));
    }
  }

  void _pauseVoiceForApproval() {
    _voicePauseReason = 'approval';
    _cascadeDetector?.stopCurrentCapture();
    setState(() => _voiceStatus = 'idle');
  }

  Future<void> _stopVoiceSession() async {
    _voiceSessionMode = 'off';
    _voiceStatus = 'idle';
    _voicePauseReason = null;
    await _liveSession?.stop();
    _liveSession = null;
    await _cascadeDetector?.stopCurrentCapture();
    await _tts?.stop();
    if (mounted) setState(() {});
  }

  Future<void> _downloadAndShareReport(ReportChatAttachment report) async {
    final state = AppStateScope.of(context);
    setState(() => _downloadingReportId = report.id);
    try {
      final bytes = await state.api.downloadReport(report.downloadUrl);
      if (!mounted) return;
      if (!kIsWeb) {
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/${report.filename}');
        await file.writeAsBytes(bytes, flush: true);
        await SharePlus.instance.share(
          ShareParams(files: <XFile>[XFile(file.path)], title: report.title),
        );
      } else {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text('${report.filename} indirildi.')),
        );
      }
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(err.toString())));
    } finally {
      if (mounted) setState(() => _downloadingReportId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final state = AppStateScope.of(context);
    final isKid = state.isKidMode;
    final suggestions = isKid ? _kKidSuggestions : _kAdultSuggestions;

    return Column(
      children: <Widget>[
        // Top coach toolbar.
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(
            color: tokens.card,
            border: Border(bottom: BorderSide(color: tokens.border)),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: !isKid
                        ? SegmentedButton<String>(
                            showSelectedIcon: false,
                            style: const ButtonStyle(
                              visualDensity: VisualDensity.compact,
                            ),
                            segments: <ButtonSegment<String>>[
                              const ButtonSegment<String>(
                                value: 'chat',
                                label: Text('Sohbet'),
                              ),
                              ButtonSegment<String>(
                                value: 'tools',
                                label: Text('Araç izi (${_toolTraces.length})'),
                              ),
                            ],
                            selected: <String>{_panel},
                            onSelectionChanged: (Set<String> s) =>
                                setState(() => _panel = s.first),
                          )
                        : const StampBadge(
                            label: 'Canlı Koç',
                            icon: Icons.smart_toy_rounded,
                            tilted: false,
                          ),
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: _autoReadAloud ? 'Sesli oku açık' : 'Sesli oku kapalı',
                onPressed: () {
                  setState(() => _autoReadAloud = !_autoReadAloud);
                  if (!_autoReadAloud) _tts?.stop();
                },
                icon: Icon(
                  _autoReadAloud
                      ? Icons.volume_up_rounded
                      : Icons.volume_off_outlined,
                  color: _autoReadAloud ? tokens.primary : null,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Sohbet geçmişi',
                onPressed: () async {
                  final pickedId = await showChatHistorySheet(context);
                  if (pickedId != null && mounted) {
                    await _hydrateConversation(pickedId);
                  }
                },
                icon: const Icon(Icons.history_rounded),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Yeni sohbet',
                onPressed: _streaming
                    ? null
                    : () async {
                        await state.rememberActiveConversationId(null);
                        setState(() {
                          _conversationId = null;
                          _messages.clear();
                          _toolTraces.clear();
                        });
                      },
                icon: const Icon(Icons.add_comment_outlined),
              ),
            ],
          ),
        ),
        if (_voiceSessionMode != 'off') _buildVoiceStatusStrip(context, tokens),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
            child: ErrorBanner(message: _error!),
          ),
        Expanded(
          child: _hydrating
              ? const Center(child: CircularProgressIndicator())
              : (!isKid && _panel == 'tools')
              ? _buildToolsPanel(context, tokens)
              : _buildChatMessagesList(context, tokens, suggestions),
        ),
        _buildComposer(context, tokens),
      ],
    );
  }

  Widget _buildVoiceStatusStrip(BuildContext context, LedgerTokens tokens) {
    final label = switch (_voiceStatus) {
      'connecting' => 'Sesli oturum bağlanıyor...',
      'listening' => 'Dinliyor — konuşabilirsin',
      'recording' => 'Sesin alınıyor...',
      'thinking' => 'Koç düşünüyor...',
      'speaking' => 'Koç yanıtlıyor...',
      _ =>
        _voicePauseReason == 'approval'
            ? 'Onay bekleniyor — sesli oturum duraklatıldı'
            : 'Sesli oturum duraklatıldı',
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: tokens.primary.withValues(alpha: 0.12),
        border: Border(bottom: BorderSide(color: tokens.border)),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.headphones_rounded, size: 18, color: tokens.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: tokens.foreground,
              ),
            ),
          ),
          if (_voiceSessionMode == 'cascade')
            TextButton(
              onPressed: () async {
                if (_voicePauseReason == 'user') {
                  setState(() => _voicePauseReason = null);
                  await _startNextCascadeListen();
                } else {
                  setState(() {
                    _voicePauseReason = 'user';
                    _voiceStatus = 'idle';
                  });
                  await _cascadeDetector?.stopCurrentCapture();
                  await _tts?.stop();
                }
              },
              child: Text(
                _voicePauseReason == 'user' ? 'Devam et' : 'Duraklat',
              ),
            ),
          TextButton(
            onPressed: _stopVoiceSession,
            child: Text('Bitir', style: TextStyle(color: tokens.destructive)),
          ),
        ],
      ),
    );
  }

  Widget _buildToolsPanel(BuildContext context, LedgerTokens tokens) {
    if (_toolTraces.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(
          child: EmptyStateCard(
            icon: Icons.build_circle_outlined,
            title: 'Henüz araç çağrısı yok',
            description: 'Koç harcamalarını, hedeflerini veya grafiklerini sorguladığında çalışan araçlar burada şeffafça listelenir.',
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _toolTraces.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (BuildContext context, int index) {
        final trace = _toolTraces[index];
        final done = trace.status == 'done';
        return Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: tokens.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: tokens.border),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                done ? Icons.check_circle_rounded : Icons.sync_rounded,
                color: done ? tokens.primary : tokens.accent,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      trace.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    Text(
                      trace.detail,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: tokens.mutedForeground,
                      ),
                    ),
                  ],
                ),
              ),
              StampBadge(
                label: done ? 'Tamam' : 'Çalışıyor',
                color: done ? tokens.primary : tokens.accentForeground,
                tilted: false,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildChatMessagesList(
    BuildContext context,
    LedgerTokens tokens,
    List<String> suggestions,
  ) {
    if (_messages.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(18),
        children: <Widget>[
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const StampBadge(
                  label: 'Konuşma Masası',
                  icon: Icons.auto_awesome_rounded,
                ),
                const SizedBox(height: 8),
                Text(
                  'Cüzdan Koçu seni dinliyor',
                  style: context.displayStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Harcamalarını sorabilir, grafik veya DOCX aylık rapor isteyebilir, fiş gönderebilir ya da kulaklık simgesiyle eller serbest konuşabilirsin.',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: tokens.mutedForeground,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 14),
                Text('ÖRNEK SORULAR', style: context.eyebrowStyle()),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: suggestions.map((String s) {
                    return ActionChip(
                      label: Text(s),
                      onPressed: _streaming ? null : () => _sendMessage(s),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final state = AppStateScope.of(context);
    return ListView.separated(
      controller: _scrollCtrl,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
      itemCount: _messages.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (BuildContext context, int index) {
        final msg = _messages[index];
        final isUser = msg.role == 'user';

        return Align(
          alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 440),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isUser
                  ? tokens.primary.withValues(alpha: 0.14)
                  : tokens.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isUser
                    ? tokens.primary.withValues(alpha: 0.4)
                    : tokens.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (msg.content.isEmpty && msg.isStreaming)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Koç yanıt hazırlıyor...',
                        style: TextStyle(
                          fontSize: 13,
                          color: tokens.mutedForeground,
                        ),
                      ),
                    ],
                  )
                else if (msg.content.isNotEmpty)
                  FormattedMarkdownContent(content: msg.content),
                ...msg.attachments.map((ChatAttachmentItem att) {
                  return switch (att) {
                    ChartChatAttachment(:final spec) => ChatChartCard(
                      spec: spec,
                    ),
                    ImageChatAttachment(:final imageUrl, :final altText) =>
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.network(
                                state.api.resolveMediaUrl(imageUrl),
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(
                                  padding: const EdgeInsets.all(12),
                                  color: tokens.muted,
                                  child: Text(altText),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              altText,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: tokens.mutedForeground,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ReportChatAttachment() => Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: tokens.muted.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: tokens.border),
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              Icons.description_rounded,
                              color: tokens.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    att.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  Text(
                                    att.filename,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: tokens.mutedForeground,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: _downloadingReportId == att.id
                                  ? null
                                  : () => _downloadAndShareReport(att),
                              icon: const Icon(
                                Icons.download_rounded,
                                size: 16,
                              ),
                              label: Text(
                                _downloadingReportId == att.id
                                    ? 'İndiriliyor...'
                                    : 'İndir',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  };
                }),
                if (msg.approval != null)
                  _buildApprovalCard(context, tokens, msg, msg.approval!),
                if (!isUser &&
                    !msg.isStreaming &&
                    msg.content.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => _speakMessage(msg),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              _speakingMsgId == msg.id
                                  ? Icons.stop_circle_outlined
                                  : Icons.volume_up_outlined,
                              size: 15,
                              color: tokens.mutedForeground,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _speakingMsgId == msg.id ? 'Durdur' : 'Dinle',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: tokens.mutedForeground,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildApprovalCard(
    BuildContext context,
    LedgerTokens tokens,
    _UiChatMessage msg,
    ApprovalRequestItem approval,
  ) {
    final pending = approval.status == 'pending';
    final approved = approval.status == 'approved';

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: ReceiptTapeCard(
        padding: const EdgeInsets.all(14),
        backgroundColor: tokens.background,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: StampBadge(
                      label: 'Onay fişi',
                      icon: Icons.verified_user_outlined,
                      tilted: false,
                    ),
                  ),
                ),
                if (!pending)
                  Text(
                    approved ? 'Onaylandı' : 'Reddedildi',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: approved ? tokens.primary : tokens.destructive,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              approval.actionLabel,
              style: context.displayStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(approval.summary, style: const TextStyle(fontSize: 13.5)),
            if (approval.details.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              ...approval.details.map(
                (String d) => Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    '• $d',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: tokens.mutedForeground,
                    ),
                  ),
                ),
              ),
            ],
            if (pending) ...<Widget>[
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _streaming
                          ? null
                          : () => _handleApprovalDecision(
                              msg,
                              approval,
                              'rejected',
                            ),
                      icon: const Icon(Icons.close_rounded, size: 16),
                      label: const Text('Reddet'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _streaming
                          ? null
                          : () => _handleApprovalDecision(
                              msg,
                              approval,
                              'approved',
                            ),
                      icon: const Icon(Icons.check_rounded, size: 16),
                      label: const Text('Onayla'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildComposer(BuildContext context, LedgerTokens tokens) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: tokens.card,
        border: Border(top: BorderSide(color: tokens.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (_attachedReceipt != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: tokens.accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.receipt_long_rounded, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Ekli fiş: ${_attachedReceipt!.filename}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Fişi kaldır',
                      onPressed: () => setState(() => _attachedReceipt = null),
                      icon: const Icon(Icons.close_rounded, size: 16),
                    ),
                  ],
                ),
              ),
            ),
          Row(
            children: <Widget>[
              IconButton(
                tooltip: 'Fiş görseli ekle',
                onPressed: _streaming ? null : _attachReceiptImage,
                icon: const Icon(Icons.add_photo_alternate_outlined),
              ),
              IconButton(
                tooltip: _recordingOneShot
                    ? 'Kaydı bitir'
                    : 'Sesle mesaj yazdır',
                onPressed: (_streaming || _transcribingOneShot)
                    ? null
                    : _toggleOneShotRecording,
                icon: _transcribingOneShot
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        _recordingOneShot
                            ? Icons.stop_circle_rounded
                            : Icons.mic_none_rounded,
                        color: _recordingOneShot ? tokens.destructive : null,
                      ),
              ),
              IconButton(
                tooltip: _voiceSessionMode != 'off'
                    ? 'Sesli sohbeti kapat'
                    : 'Canlı sesli sohbet',
                onPressed: _toggleVoiceSession,
                icon: Icon(
                  Icons.headphones_rounded,
                  color: _voiceSessionMode != 'off' ? tokens.primary : null,
                ),
              ),
              Expanded(
                child: TextField(
                  key: const Key('chat-message-input'),
                  controller: _inputCtrl,
                  minLines: 1,
                  maxLines: 3,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (String v) => _sendMessage(v),
                  decoration: const InputDecoration(
                    hintText: 'Koça mesajını yaz...',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                key: const Key('chat-send-button'),
                tooltip: _streaming ? 'Durdur' : 'Gönder',
                onPressed: _streaming
                    ? () => setState(() => _cancelRequested = true)
                    : () => _sendMessage(_inputCtrl.text),
                icon: Icon(
                  _streaming ? Icons.stop_rounded : Icons.send_rounded,
                  size: 19,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
