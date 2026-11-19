import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/sse.dart';
import '../../data/local_state.dart';
import '../../data/models.dart';
import '../../data/services.dart';
import '../../data/session.dart';
import '../../shared/widgets.dart';
import 'chat_message.dart';
import 'stt_service.dart';
import 'tts_player.dart';
import 'voice_panel.dart';
import 'report_share.dart';
import 'live_voice.dart';

// Keep composer recorder operations ordered even if a profile-bound page is
// disposed while native microphone startup is still pending.
final _recorderTails = Expando<Future<void>>();
Future<T> _withRecorder<T>(
  SttService recorder,
  Future<T> Function() operation,
) {
  final tail = _recorderTails[recorder] ?? Future<void>.value();
  final result = tail.then((_) => operation());
  _recorderTails[recorder] = result.then<void>(
    (_) {},
    onError: (Object _, StackTrace __) {},
  );
  return result;
}

class _ToolTraceEntry {
  final String toolName;
  final String detail;
  bool running;

  _ToolTraceEntry({
    required this.toolName,
    required this.detail,
    this.running = true,
  });
}

class _PendingReceipt {
  final String filename;
  final String contentType;
  final String base64;
  final Uint8List bytes;

  const _PendingReceipt({
    required this.filename,
    required this.contentType,
    required this.base64,
    required this.bytes,
  });
}

const _adultSuggestions = [
  'Bu ay markete ne kadar harcadım?',
  'Market harcamam ay ay nasıl değişti?',
  'Hedeflerimi göster',
  'Aboneliklerim nasıl gidiyor?',
  'Çocuğuma faiz nedir kumbarayla anlat',
];

const _kidSuggestions = [
  'Harçlığımı nasıl biriktiririm?',
  'Faiz nedir, kumbarayla anlatır mısın?',
  'Bu ay nereye para harcamışım?',
  'Bayram paramı nasıl saklamalıyım?',
];

/// Sohbet screen — SSE streaming chat with tool traces, in-chat charts,
/// approval cards, voice coach and receipt attachments.
class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({super.key, this.recorder, this.pickImage});

  final SttService? recorder;
  final Future<XFile?> Function(ImageSource source)? pickImage;

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  final _draftCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  List<ChatUiMessage> _messages = [];
  String? _conversationId;
  bool _hydrating = true;
  bool _isStreaming = false;
  String? _historyError;
  String? _fileError;

  List<_ToolTraceEntry> _trace = [];
  _PendingReceipt? _receipt;

  SseClient? _sseClient;
  String _assistantText = '';
  Timer? _hintTimer;
  int _hintIndex = 0;
  bool _voiceReplies = false;

  // Push-to-talk STT state.
  bool _sttListening = false;
  bool _sttTranscribing = false;
  bool _sttBusy = false;
  bool _pickingReceipt = false;
  late final SttService _recorder;
  NavigatorState? _pickerNavigator;
  ModalRoute<dynamic>? _pickerRoute;

  // Voice cascade panel.
  bool _voicePanelOpen = false;
  bool _voiceStarting = false;
  bool _liveMuted = false;
  int _voiceGeneration = 0;
  LiveVoiceSession? _liveVoice;
  bool _approvalPending = false;

  String? _hydratedForUserId;
  bool _pendingSent = false;

  int _reportGeneration = 0;
  int _profileGeneration = 0;
  int _hydrateGeneration = 0;

  bool get _isKid {
    final session = ref.read(sessionProvider);
    return session.isLoggedIn && session.isKid;
  }

  bool _sameProfile(String userId, int generation) {
    if (!mounted || generation != _profileGeneration) return false;
    final session = ref.read(sessionProvider);
    return session.isLoggedIn && session.effectiveUser.id == userId;
  }

  List<String> get _suggestions => _isKid ? _kidSuggestions : _adultSuggestions;

  @override
  void initState() {
    super.initState();
    _recorder = widget.recorder ?? sttService;
    _voiceReplies = _isKid;
    ref.listenManual(
      sessionProvider.select((s) => s.isLoggedIn ? s.effectiveUser.id : null),
      (_, next) {
        _reportGeneration++;
        _profileGeneration++;
        _closeReceiptPicker();
        if (_sttListening && !_sttBusy) {
          _sttBusy = true;
          unawaited(
            _withRecorder(_recorder, _recorder.cancelRecording).whenComplete(
              () {
                if (mounted) setState(() => _sttBusy = false);
              },
            ),
          );
        }
        _hydrateGeneration++;
        _voiceGeneration++;
        _sseClient?.abort();
        _sseClient = null;
        unawaited(_liveVoice?.close());
        _liveVoice = null;
        unawaited(ttsPlayer.stop());
        _draftCtrl.clear();
        setState(() {
          _messages = [];
          _conversationId = null;
          _trace = [];
          _receipt = null;
          _historyError = null;
          _fileError = null;
          _assistantText = '';
          _hydrating = next != null;
          _isStreaming = false;
          _approvalPending = false;
          _sttListening = false;
          _sttTranscribing = false;
          _voicePanelOpen = false;
          _voiceStarting = false;
          _liveMuted = false;
          _voiceReplies = _isKid;
          _hydratedForUserId = null;
          _pendingSent = false;
        });
        if (next != null) _hydrate();
      },
    );
    _hintTimer = Timer.periodic(const Duration(milliseconds: 4200), (_) {
      if (mounted && _suggestions.isNotEmpty) {
        setState(() => _hintIndex = (_hintIndex + 1) % _suggestions.length);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_hydrateGeneration == 0) _hydrate();
    });
  }

  @override
  void dispose() {
    _voiceGeneration++;
    unawaited(_liveVoice?.close());
    _hintTimer?.cancel();
    _sseClient?.abort();
    if (_sttListening && !_sttBusy) {
      unawaited(_withRecorder(_recorder, _recorder.cancelRecording));
    }
    ttsPlayer.stop();
    _draftCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  // ---- Hydration ------------------------------------------------------------

  Future<void> _hydrate() async {
    if (!mounted || !ref.read(sessionProvider).isLoggedIn) return;
    final userId = ref.read(sessionProvider).effectiveUser.id;
    final profileGeneration = _profileGeneration;
    final hydrateGeneration = ++_hydrateGeneration;
    bool current() =>
        _sameProfile(userId, profileGeneration) &&
        hydrateGeneration == _hydrateGeneration;
    if (_hydratedForUserId == userId && _messages.isNotEmpty) return;
    _hydratedForUserId = userId;
    setState(() {
      _hydrating = true;
      _historyError = null;
    });

    PendingChatMessage? pending;
    final pendingNotifier = ref.read(pendingChatMessageProvider.notifier);
    if (!_pendingSent) {
      pending = pendingNotifier.takePendingChatMessage();
      _pendingSent = true;
    }
    String? targetId = pending?.startNew == true
        ? null
        : ref.read(activeConversationIdProvider);
    if (pending?.startNew != true) {
      ref.read(activeConversationIdProvider.notifier).clear();
      targetId ??= await _latestConversationId();
    }
    if (!current()) return;
    if (targetId == null) {
      setState(() {
        _hydrating = false;
        _messages = [];
      });
      await _maybeSendPending(pending);
      return;
    }
    try {
      final thread = await ref
          .read(conversationServiceProvider)
          .messages(targetId);
      if (!current()) return;
      ref
          .read(activeConversationIdProvider.notifier)
          .rememberActiveConversationId(thread.conversationId);
      setState(() {
        _conversationId = thread.conversationId;
        _messages = _messagesFromThread(thread);
        _hydrating = false;
      });
    } catch (_) {
      if (!current()) return;
      setState(() {
        _hydrating = false;
        _historyError = 'Son sohbetin yüklenemedi.';
        _messages = [];
      });
    }
    if (current()) await _maybeSendPending(pending);
  }

  Future<String?> _latestConversationId() async {
    try {
      final list = await ref.read(conversationServiceProvider).list(limit: 1);
      return list.isEmpty ? null : list.first.id;
    } catch (_) {
      return null;
    }
  }

  List<ChatUiMessage> _messagesFromThread(ConversationMessages thread) {
    // Tool-role messages hoist their attachments into the next assistant
    // message (web parity for the live view).
    final result = <ChatUiMessage>[];
    final pendingAttachments = <ConversationAttachment>[];
    for (final message in thread.messages) {
      if (message.role == 'tool') {
        pendingAttachments.addAll(message.attachments);
        continue;
      }
      result.add(
        ChatUiMessage(
          id: message.id,
          role: message.role == 'user' ? 'user' : 'assistant',
          content: message.content,
          attachments: message.role == 'assistant'
              ? List.of(pendingAttachments)
              : const [],
        ),
      );
      if (message.role == 'assistant') pendingAttachments.clear();
    }
    return result;
  }

  Future<void> _maybeSendPending(PendingChatMessage? pending) async {
    if (pending == null || !mounted || _isStreaming) return;
    await _send(
      pending.message,
      resetConversation: pending.startNew,
      speakResponse: _voiceReplies,
    );
  }

  // ---- Sending / SSE --------------------------------------------------------

  Future<({bool ok, String assistantText})> _send(
    String text, {
    _PendingReceipt? receipt,
    bool resetConversation = false,
    String? approvalId,
    String? approvalDecision,
    bool? speakResponse,
  }) async {
    final trimmed = text.trim();
    final session = ref.read(sessionProvider);
    if (!session.isLoggedIn || trimmed.isEmpty || _isStreaming || _hydrating) {
      return (ok: false, assistantText: '');
    }

    final userId = session.effectiveUser.id;
    final profileGeneration = _profileGeneration;
    bool current() => _sameProfile(userId, profileGeneration);

    if (resetConversation) {
      ref.read(activeConversationIdProvider.notifier).clear();
      _conversationId = null;
    }

    final userMessage = ChatUiMessage(
      id: 'user-${DateTime.now().millisecondsSinceEpoch}',
      role: 'user',
      content: trimmed,
    );
    final assistantMessage = ChatUiMessage(
      id: 'assistant-${DateTime.now().millisecondsSinceEpoch}',
      role: 'assistant',
      content: '',
      isStreaming: true,
    );
    setState(() {
      _messages = [..._messages, userMessage, assistantMessage];
      _isStreaming = true;
      _receipt = null;
      _fileError = null;
      _draftCtrl.clear();
    });
    _scrollToBottom();
    _assistantText = '';

    final sse = ref.read(sseClientFactoryProvider)(
      ref.read(sessionProvider.notifier).effectiveToken!,
    );
    _sseClient = sse;
    var ok = true;
    var completed = false;

    try {
      final stream = sse.stream(
        chatStreamUri(),
        chatStreamRequestBody(
          message: trimmed,
          conversationId: resetConversation ? null : _conversationId,
          receiptImageBase64: receipt?.base64,
          receiptFilename: receipt?.filename,
          receiptContentType: receipt?.contentType,
          approvalId: approvalId,
          approvalDecision: approvalDecision,
        ),
      );
      await for (final event in stream) {
        if (!current()) break;
        _applyStreamEvent(event, assistantMessage.id);
        if (event['type'] == 'done') completed = true;
      }
      if (current() && !completed) {
        throw ChatStreamException(
          'Koç akışı tamamlanamadı, tekrar dener misin?',
        );
      }
    } catch (e) {
      ok = false;
      if (current()) {
        setState(() {
          _messages = [
            for (final m in _messages)
              if (m.id == assistantMessage.id)
                m.copyWith(
                  content: e is ChatStreamException
                      ? e.message
                      : 'Koç akışı kesildi, tekrar dener misin?',
                  isStreaming: false,
                )
              else
                m,
          ];
        });
      }
    } finally {
      if (current()) {
        setState(() {
          _messages = [
            for (final m in _messages)
              if (m.id == assistantMessage.id)
                m.copyWith(isStreaming: false)
              else
                m,
          ];
          _isStreaming = false;
        });
      }
      if (identical(_sseClient, sse)) _sseClient = null;
    }

    if (!current()) return (ok: false, assistantText: '');
    if (ok &&
        (speakResponse ?? _voiceReplies) &&
        _assistantText.trim().isNotEmpty) {
      _readAloud(_assistantText);
    }
    return (ok: ok, assistantText: _assistantText);
  }

  void _applyStreamEvent(Map<String, dynamic> event, String assistantId) {
    switch (event['type'] as String) {
      case 'message_start':
        final id = event['conversation_id'] as String?;
        if (id != null && id.isNotEmpty) {
          _conversationId = id;
          ref
              .read(activeConversationIdProvider.notifier)
              .rememberActiveConversationId(id);
        }
      case 'tool_call':
        final toolName = event['tool_name'] as String? ?? '';
        final input = (event['input'] as Map<String, dynamic>?) ?? {};
        setState(() {
          _trace = [
            _ToolTraceEntry(
              toolName: toolName,
              detail: _describeToolInput(toolName, input),
            ),
            ..._trace,
          ];
        });
      case 'tool_result':
        final toolName = event['tool_name'] as String? ?? '';
        final result = (event['result'] as Map<String, dynamic>?) ?? {};
        setState(() {
          // Attach chart / report to the streaming assistant message.
          final chart = result['chart'];
          final reportId = result['report_id'];
          _messages = [
            for (final m in _messages)
              if (m.id == assistantId)
                m.copyWith(
                  attachments: [
                    ...m.attachments,
                    if (chart is Map<String, dynamic> && _validChart(chart))
                      ConversationAttachment(
                        type: 'chart',
                        chart: ChatChartSpec.fromJson(chart),
                      ),
                    if (reportId is String && result['download_url'] is String)
                      ConversationAttachment(
                        type: 'report',
                        reportId: reportId,
                        downloadUrl: result['download_url'] as String,
                        filename: result['filename'] as String? ?? 'rapor.docx',
                        title: result['title'] as String?,
                        format: result['format'] as String?,
                      ),
                  ],
                )
              else
                m,
          ];
          // Mark the matching running trace row done.
          final index = _trace.indexWhere(
            (t) => t.toolName == toolName && t.running,
          );
          if (index >= 0) {
            _trace[index] = _ToolTraceEntry(
              toolName: toolName,
              detail: _describeToolResult(toolName, result),
              running: false,
            );
          }
        });
      case 'image':
        setState(() {
          _messages = [
            for (final m in _messages)
              if (m.id == assistantId)
                m.copyWith(
                  attachments: [
                    ...m.attachments,
                    ConversationAttachment(
                      type: 'image',
                      imageUrl: event['image_url'] as String? ?? '',
                      altText: event['alt_text'] as String?,
                    ),
                  ],
                )
              else
                m,
          ];
        });
      case 'approval_required':
        setState(() {
          _approvalPending = true;
          _trace = [
            _ToolTraceEntry(
              toolName: event['tool_name'] as String? ?? '',
              detail: 'Kullanıcı onayı bekleniyor',
            ),
            ..._trace,
          ];
          _messages = [
            for (final m in _messages)
              if (m.id == assistantId)
                m.copyWith(
                  approvals: [
                    ...m.approvals,
                    ApprovalData(
                      approvalId: event['approval_id'] as String? ?? '',
                      toolName: event['tool_name'] as String? ?? '',
                      actionLabel: event['action_label'] as String? ?? '',
                      summary: event['summary'] as String? ?? '',
                      details:
                          ((event['details'] as List<dynamic>?) ?? const [])
                              .map((e) => e as String)
                              .toList(),
                      input: (event['input'] as Map<String, dynamic>?) ?? {},
                    ),
                  ],
                )
              else
                m,
          ];
        });
      case 'delta':
        _assistantText += event['content'] as String? ?? '';
        setState(() {
          _messages = [
            for (final m in _messages)
              if (m.id == assistantId)
                m.copyWith(
                  content: m.content + (event['content'] as String? ?? ''),
                )
              else
                m,
          ];
        });
        _scrollToBottom();
      case 'done':
        break;
    }
  }

  bool _validChart(Map<String, dynamic> chart) {
    final type = chart['type'];
    if (type != 'bar' && type != 'pie' && type != 'monthly') return false;
    if (chart['title'] is! String) return false;
    final data = chart['data'];
    if (data is! List || data.isEmpty) return false;
    return data.any(
      (e) =>
          e is Map<String, dynamic> &&
          e['label'] is String &&
          (e['value'] is num || e['value_formatted'] is String),
    );
  }

  String _describeToolInput(String tool, Map<String, dynamic> input) {
    if (tool == 'visualize_spending' || input.containsKey('chart_type')) {
      final chartType = input['chart_type'] as String?;
      final label = chartType == 'pie'
          ? 'Pasta grafik'
          : chartType == 'monthly'
          ? 'Aylık trend'
          : 'Çubuk grafik';
      return '$label / son ${input['days'] ?? 30} gün';
    }
    if (input.containsKey('category') || input.containsKey('days')) {
      final category = input['category'] as String?;
      return category == null || category.isEmpty
          ? 'Tüm kategoriler / son ${input['days'] ?? 30} gün'
          : '$category / son ${input['days'] ?? 30} gün';
    }
    if (input.containsKey('only_active')) return 'Aktif kayıtlar';
    if (input.containsKey('status')) {
      return input['status'] == 'active' ? 'Aktif hedefler' : 'Tüm hedefler';
    }
    if (input.containsKey('filename')) return input['filename'] as String;
    if (input.containsKey('concept')) return input['concept'] as String;
    if (input.containsKey('scenario')) return 'Senaryo simülasyonu';
    return 'Güvenli oturum kapsamı';
  }

  String _describeToolResult(String tool, Map<String, dynamic> result) {
    switch (tool) {
      case 'get_spending':
        return '${result['total'] ?? '0'} / ${result['count'] ?? 0} işlem';
      case 'get_subscriptions':
        return '${result['net'] ?? '0'} net / gelir ${result['monthly_income'] ?? result['income'] ?? '0'}'
            ' / gider ${result['monthly_expense'] ?? result['expense'] ?? '0'} / ${result['count'] ?? 0} kayıt';
      case 'analyze_receipt':
        return '${result['merchant'] ?? 'Fiş'} / ${result['amount'] ?? '0'}';
      case 'explain_concept':
        return 'Çocuk dostu açıklama';
      case 'simulate_scenario':
        return 'Simülasyon hazır';
      case 'visualize_spending':
        return 'Grafik hazır / ${result['total'] ?? ''}';
      case 'get_saving_goals':
        return '${result['count'] ?? 0} hedef';
      case 'visualize_saving_goals':
        return 'Hedef grafiği hazır / ${result['count'] ?? 0} hedef';
      case 'get_user_memory':
        return '${result['count'] ?? 0} hafıza kaydı';
      case 'illustrate_concept':
        return result['image_url'] != null
            ? 'Görsel hazır'
            : 'Görsel hazırlanamadı';
      case 'generate_monthly_report':
        return result['report_id'] != null
            ? 'Rapor hazır'
            : 'Rapor oluşturulamadı';
      default:
        return 'Sonuç alındı';
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // ---- Attachments ----------------------------------------------------------

  void _closeReceiptPicker() {
    final navigator = _pickerNavigator;
    final route = _pickerRoute;
    _pickerNavigator = null;
    _pickerRoute = null;
    if (navigator != null && route != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (navigator.mounted && route.isActive) navigator.removeRoute(route);
      });
    }
  }

  Future<void> _pickReceipt() async {
    if (_pickingReceipt || !ref.read(sessionProvider).isLoggedIn) return;
    final userId = ref.read(sessionProvider).effectiveUser.id;
    final generation = _profileGeneration;
    bool current() => _sameProfile(userId, generation);
    setState(() => _pickingReceipt = true);
    ModalRoute<dynamic>? openedRoute;
    try {
      final source = await showModalBottomSheet<ImageSource>(
        context: context,
        showDragHandle: true,
        builder: (sheetContext) {
          _pickerNavigator = Navigator.of(sheetContext);
          _pickerRoute = ModalRoute.of(sheetContext);
          openedRoute = _pickerRoute;
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: const Text('Kameradan çek'),
                  onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text('Galeriden seç'),
                  onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
                ),
              ],
            ),
          );
        },
      );
      if (_pickerRoute == openedRoute) {
        _pickerNavigator = null;
        _pickerRoute = null;
      }
      if (source == null || !current()) return;
      setState(() => _fileError = null);
      final picked = widget.pickImage != null
          ? await widget.pickImage!(source)
          : await ImagePicker().pickImage(source: source, imageQuality: 90);
      if (picked == null || !current()) return;
      final bytes = await picked.readAsBytes();
      if (!current()) return;
      final ext = picked.name.split('.').last.toLowerCase();
      const allowed = ['jpg', 'jpeg', 'png', 'webp'];
      if (!allowed.contains(ext)) {
        setState(
          () => _fileError =
              'Sohbete yalnızca JPG, PNG veya WEBP fişi ekleyebilirsin.',
        );
        return;
      }
      if (bytes.length > 5 * 1024 * 1024) {
        setState(() => _fileError = 'Fiş dosyası en fazla 5 MB olmalı.');
        return;
      }
      final contentType = ext == 'jpg' || ext == 'jpeg'
          ? 'image/jpeg'
          : ext == 'png'
          ? 'image/png'
          : 'image/webp';
      setState(() {
        _receipt = _PendingReceipt(
          filename: picked.name,
          contentType: contentType,
          base64: base64Encode(bytes),
          bytes: bytes,
        );
        if (_draftCtrl.text.trim().isEmpty) {
          _draftCtrl.text = 'Bu fişi analiz eder misin?';
        }
      });
    } catch (_) {
      if (current()) setState(() => _fileError = 'Fiş görseli okunamadı.');
    } finally {
      if (mounted) setState(() => _pickingReceipt = false);
    }
  }

  // ---- Voice ----------------------------------------------------------------

  Future<void> _readAloud(String text) async {
    try {
      await ttsPlayer.play(
        text,
        fetch: (t) => ref.read(voiceServiceProvider).synthesize(t),
      );
    } catch (_) {
      if (mounted) showAppToast(context, 'Sesli okuma başlatılamadı.');
    }
  }

  Future<void> _toggleStt() async {
    final session = ref.read(sessionProvider);
    if (!session.isLoggedIn ||
        _sttBusy ||
        _sttTranscribing ||
        _voicePanelOpen) {
      return;
    }
    final userId = session.effectiveUser.id;
    final generation = _profileGeneration;
    bool current() => _sameProfile(userId, generation);
    if (_sttListening) {
      setState(() {
        _sttBusy = true;
        _sttTranscribing = true;
      });
      var recordingBusy = true;
      try {
        final recording = await _withRecorder(
          _recorder,
          _recorder.stopRecording,
        );
        recordingBusy = false;
        if (mounted) {
          setState(() {
            _sttBusy = false;
            if (current()) _sttListening = false;
          });
        }
        if (!current() || recording == null || recording.bytes.length < 2000) {
          return;
        }
        String transcript;
        try {
          transcript =
              (await ref
                      .read(voiceServiceProvider)
                      .transcribe(
                        recording.bytes,
                        recording.filename,
                        recording.contentType,
                      ))
                  .text
                  .trim();
        } catch (_) {
          transcript = '';
        }
        if (!current()) return;
        if (transcript.isEmpty) {
          transcript = (await _recorder.recognizeOnDevice())?.trim() ?? '';
        }
        if (!mounted || !current()) return;
        if (transcript.isEmpty) {
          showAppToast(context, 'Ses alınamadı, tekrar dener misin?');
        } else {
          _draftCtrl.text = transcript;
        }
      } catch (_) {
        if (mounted && current()) {
          showAppToast(context, 'Ses alınamadı, tekrar dener misin?');
        }
      } finally {
        if (current()) {
          setState(() {
            _sttListening = false;
            _sttTranscribing = false;
          });
        }
        if (mounted && recordingBusy) setState(() => _sttBusy = false);
      }
      return;
    }
    setState(() => _sttBusy = true);
    try {
      await _withRecorder(_recorder, () async {
        if (!current()) return;
        await _recorder.startRecording();
        if (!current()) await _recorder.cancelRecording();
      });
      if (current()) setState(() => _sttListening = true);
    } catch (_) {
      if (mounted && current()) showAppToast(context, SttService.micStartError);
    } finally {
      if (mounted) setState(() => _sttBusy = false);
    }
  }

  Future<void> _closeVoiceSession() async {
    _voiceGeneration++;
    final live = _liveVoice;
    _liveVoice = null;
    _sseClient?.abort();
    if (mounted) {
      setState(() {
        _voiceStarting = false;
        _voicePanelOpen = false;
        _liveMuted = false;
      });
    }
    await live?.close();
    await ttsPlayer.stop();
  }

  Future<void> _startVoiceSession() async {
    if (_voiceStarting ||
        _sttBusy ||
        _sttListening ||
        _sttTranscribing ||
        _isStreaming) {
      return;
    }
    final generation = ++_voiceGeneration;
    setState(() => _voiceStarting = true);
    try {
      await _withRecorder(_recorder, () async {});
      if (!mounted || generation != _voiceGeneration) return;
      final config = await ref.read(voiceServiceProvider).session();
      if (!mounted || generation != _voiceGeneration) return;
      if (config.provider == 'gemini' &&
          config.mode == 'realtime' &&
          config.ephemeralToken != null &&
          config.model != null) {
        final live = LiveVoiceSession(
          token: config.ephemeralToken!,
          model: config.model!,
          voice: config.voiceName ?? 'Kore',
          delegate: (message) async {
            if (!mounted || generation != _voiceGeneration) {
              throw StateError('Oturum kapandı.');
            }
            final result = await _send(message, speakResponse: false);
            if (!result.ok || result.assistantText.trim().isEmpty) {
              throw StateError('Koç yanıtı hazırlanamadı.');
            }
            return result.assistantText;
          },
          onFailure: () async {
            if (!mounted || generation != _voiceGeneration) return;
            final failed = _liveVoice;
            _liveVoice = null;
            try {
              await failed?.close();
            } catch (_) {
              // The fallback can still attempt to acquire the microphone.
            }
            if (!mounted || generation != _voiceGeneration) return;
            setState(() {
              _voiceStarting = false;
              _voicePanelOpen = true;
            });
            showAppToast(
              context,
              'Canlı sesli sohbet kesildi; normal sesli akışa geçtim.',
            );
          },
        );
        _liveVoice = live;
        try {
          await live.start();
          if (!mounted || generation != _voiceGeneration) {
            await live.close();
            return;
          }
          setState(() {
            _voiceStarting = false;
            _voicePanelOpen = true;
          });
          return;
        } catch (_) {
          if (identical(_liveVoice, live)) _liveVoice = null;
          await live.close();
          if (!mounted || generation != _voiceGeneration) return;
          showAppToast(
            context,
            'Canlı sesli sohbet açılamadı; normal sesli akışa geçtim.',
          );
        }
      }
    } catch (_) {
      if (!mounted || generation != _voiceGeneration) return;
      showAppToast(
        context,
        'Canlı sesli sohbet açılamadı; normal sesli akışa geçtim.',
      );
    }
    await ttsPlayer.stop();
    if (!mounted || generation != _voiceGeneration) return;
    setState(() {
      _voiceStarting = false;
      _voicePanelOpen = true;
    });
  }

  Widget _buildLiveVoicePanel() {
    final live = _liveVoice!;
    live.setMuted(_liveMuted || _approvalPending);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.headphones),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _approvalPending
                      ? 'Onayını bekliyorum'
                      : _liveMuted
                      ? 'Mikrofon kapalı'
                      : 'Canlı sohbet açık',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              IconButton(
                tooltip: 'Sesli koç oturumunu kapat',
                onPressed: _closeVoiceSession,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => setState(() => _liveMuted = !_liveMuted),
                  icon: Icon(_liveMuted ? Icons.mic : Icons.mic_off),
                  label: Text(_liveMuted ? 'Mikrofonu aç' : 'Mikrofonu kapat'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    _sseClient?.abort();
                    unawaited(live.stopPlayback());
                  },
                  icon: const Icon(Icons.stop),
                  label: const Text('Yanıtı durdur'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---- Approvals ------------------------------------------------------------

  Future<void> _decideApproval(ApprovalData approval, bool approved) async {
    if (_isStreaming || _hydrating) return;
    final userId = ref.read(sessionProvider).effectiveUser.id;
    final profileGeneration = _profileGeneration;
    final cascadeVoice = _voicePanelOpen && _liveVoice == null;
    final result = await _send(
      approved ? 'Bu işlemi onaylıyorum.' : 'Bu işlemi reddediyorum.',
      approvalId: approval.approvalId,
      approvalDecision: approved ? 'approved' : 'rejected',
      speakResponse: cascadeVoice ? false : _voiceReplies,
    );
    if (!_sameProfile(userId, profileGeneration)) return;
    if (cascadeVoice && result.ok && result.assistantText.trim().isNotEmpty) {
      await _readAloud(result.assistantText);
    }
    if (!_sameProfile(userId, profileGeneration)) return;
    setState(() {
      _messages = [
        for (final m in _messages)
          m.copyWith(
            approvals: [
              for (final a in m.approvals)
                if (a.approvalId == approval.approvalId)
                  a.copyWith(
                    status: result.ok
                        ? (approved ? 'approved' : 'rejected')
                        : 'unknown',
                  )
                else
                  a,
            ],
          ),
      ];
      _approvalPending = _messages.any(
        (m) => m.approvals.any((a) => a.status == 'pending'),
      );
    });
  }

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

  // ---- New conversation -----------------------------------------------------

  void _newConversation() {
    _sseClient?.abort();
    ttsPlayer.stop();
    ref.read(activeConversationIdProvider.notifier).clear();
    setState(() {
      _conversationId = null;
      _messages = [];
      _trace = [];
      _receipt = null;
      _draftCtrl.clear();
      _approvalPending = false;
    });
  }

  // ---- Build ----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final kid = ref.watch(
      sessionProvider.select((s) => s.isLoggedIn && s.isKid),
    );

    return Column(
      children: [
        // Header.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Eyebrow('Canlı koç'),
                    Text(
                      'Konuşma masası',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Sohbet geçmişi',
                onPressed: () => context.push('/chat/history'),
                icon: const Icon(Icons.history),
              ),
              IconButton(
                tooltip: 'Yeni sohbet',
                onPressed: _hydrating || _isStreaming ? null : _newConversation,
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
        ),
        // Messages.
        Expanded(
          child: _hydrating
              ? const Center(child: Text('Son sohbet yükleniyor...'))
              : _messages.isEmpty
              ? _emptyState(context, kid)
              : ListView.builder(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) => ChatBubble(
                    message: _messages[index],
                    onReadAloud: _readAloud,
                    onDownloadReport: _downloadReport,
                    onApprove: (a) => _decideApproval(a, true),
                    onReject: (a) => _decideApproval(a, false),
                    approvalsDisabled: _isStreaming,
                  ),
                ),
        ),
        if (_historyError != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ErrorBanner(message: _historyError!),
          ),
        // Voice panel.
        if (_voicePanelOpen)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: _liveVoice != null
                ? _buildLiveVoicePanel()
                : VoicePanel(
                    recorder: _recorder,
                    sendTurn: (message) => _send(message, speakResponse: false),
                    speak: _readAloud,
                    startListening: () async {
                      try {
                        await _withRecorder(
                          _recorder,
                          _recorder.startRecording,
                        );
                        return true;
                      } catch (_) {
                        return false;
                      }
                    },
                    onStopEverything: () {
                      _sseClient?.abort();
                      ttsPlayer.stop();
                    },
                    onClose: () => unawaited(_closeVoiceSession()),
                    approvalPending: _approvalPending,
                    transcribe: (bytes, filename, contentType) async {
                      final result = await ref
                          .read(voiceServiceProvider)
                          .transcribe(bytes, filename, contentType);
                      return result.text;
                    },
                  ),
          ),
        // Composer.
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Column(
              children: [
                if (_receipt != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Tooltip(
                      message: 'Fişi kaldır',
                      child: InputChip(
                        avatar: const Icon(Icons.receipt_outlined, size: 16),
                        label: Text(
                          _receipt!.filename,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onDeleted: () => setState(() => _receipt = null),
                      ),
                    ),
                  ),
                if (_fileError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: ErrorBanner(message: _fileError!),
                  ),
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Fiş ekle',
                      onPressed: _hydrating || _isStreaming || _pickingReceipt
                          ? null
                          : _pickReceipt,
                      icon: const Icon(Icons.attach_file),
                    ),
                    IconButton(
                      tooltip: _sttListening
                          ? 'Ses kaydını durdur'
                          : _sttTranscribing
                          ? 'Ses yazıya çevriliyor'
                          : 'Sesli yaz',
                      onPressed: _hydrating || _isStreaming || _sttBusy
                          ? null
                          : _toggleStt,
                      icon: Icon(
                        _sttListening ? Icons.stop_circle : Icons.mic_none,
                        color: _sttListening ? scheme.error : null,
                      ),
                    ),
                    IconButton(
                      tooltip: _voicePanelOpen
                          ? 'Canlı sesli sohbeti kapat'
                          : 'Sesli sohbet başlat',
                      onPressed: _voicePanelOpen || _voiceStarting
                          ? _closeVoiceSession
                          : _hydrating || _isStreaming
                          ? null
                          : _startVoiceSession,
                      icon: Icon(
                        Icons.headphones,
                        color: _voicePanelOpen ? scheme.primary : null,
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _draftCtrl,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.newline,
                        decoration: InputDecoration(
                          hintText: _suggestions.isEmpty
                              ? 'Koçuna bir şey sor...'
                              : _suggestions[_hintIndex % _suggestions.length],
                        ),
                        onSubmitted: (value) => _send(value, receipt: _receipt),
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton.filled(
                      tooltip: 'Mesaj gönder',
                      onPressed: _isStreaming || _hydrating
                          ? null
                          : () => _send(_draftCtrl.text, receipt: _receipt),
                      icon: const Icon(Icons.send_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilterChip(
                      label: Text(
                        _voiceReplies ? 'Sesli oku açık' : 'Sesli oku kapalı',
                      ),
                      onSelected: (_) =>
                          setState(() => _voiceReplies = !_voiceReplies),
                      selected: _voiceReplies,
                      avatar: Icon(
                        _voiceReplies ? Icons.volume_up : Icons.volume_off,
                        size: 16,
                      ),
                    ),
                    Text(
                      _sttTranscribing
                          ? 'Ses yazıya çevriliyor...'
                          : _sttListening
                          ? 'Dinliyorum...'
                          : 'Mikrofon hazır',
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurface.withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _emptyState(BuildContext context, bool kid) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SizedBox(height: 24),
        Icon(
          kid ? Icons.savings_rounded : Icons.forum_outlined,
          size: 40,
          color: scheme.primary,
        ),
        const SizedBox(height: 12),
        Text(
          kid ? 'Koçun seni dinliyor' : 'Koç akışı hazır',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          kid
              ? "Harçlığın, kumbaran veya merak ettiğin bir şey hakkında soru sorabilirsin. Örneğin: 'Faiz nedir?' ya da 'Harçlığımı nasıl biriktiririm?'"
              : 'Son sohbetin varsa burada açılır; yeni konuşma başlatmak için üstteki düğmeyi kullanabilirsin.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            height: 1.5,
            color: scheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 20),
        Eyebrow('Deneyebileceğin sorular'),
        const SizedBox(height: 8),
        ..._suggestions.map(
          (s) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ActionChip(
              label: Text(s),
              onPressed: () => setState(() => _draftCtrl.text = s),
            ),
          ),
        ),
      ],
    );
  }
}
