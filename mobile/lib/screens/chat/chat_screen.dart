// ignore_for_file: use_build_context_synchronously

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/api_exception.dart';
import '../../core/format/tl_format.dart';
import '../../core/theme/app_palette.dart';
import '../../models/chat.dart';
import '../../services/tts_player.dart';
import '../../services/voice_recorder.dart';
import '../../state/app_state.dart';
import '../../widgets/chat_chart.dart';
import '../../widgets/chat_markdown.dart';
import '../../widgets/ledger.dart';
import '../shell/shell_controller.dart';
import 'chat_history_screen.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.controller});

  final ShellController controller;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _tts = TtsPlayer();
  final _recorder = VoiceRecorder();
  final _picker = ImagePicker();

  List<ChatMessage> _messages = <ChatMessage>[];
  String? _conversationId;
  bool _hydrating = true;
  bool _streaming = false;
  String? _error;
  bool _showTools = false;
  bool _speakResponses = false;
  bool _speakInitialized = false;
  bool _recording = false;
  bool _transcribing = false;
  Uint8List? _attachmentBytes;
  String? _attachmentName;
  String? _attachmentType;
  bool _voiceSessionActive = false;
  bool _voicePaused = false;
  String _voiceStatus = 'Konuşmaya başlayabilirsin';
  bool _voiceHintShown = false;
  int _seenChatVersion = -1;
  String? _seenUser;
  bool _bootstrapped = false;
  StreamSubscription<ChatStreamEvent>? _streamSubscription;
  Completer<void>? _streamCompleter;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _streamSubscription?.cancel();
    _input.dispose();
    _scroll.dispose();
    _tts.dispose();
    _recorder.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = context.watch<AppState>();
    if (!_speakInitialized) {
      _speakResponses = state.isKid;
      _speakInitialized = true;
    }
    if (!_bootstrapped || state.effectiveUser?.id != _seenUser) {
      _seenUser = state.effectiveUser?.id;
      _bootstrapped = true;
      _seenChatVersion = state.chatRequestVersion;
      WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
      return;
    }
    if (state.chatRequestVersion != _seenChatVersion) {
      _seenChatVersion = state.chatRequestVersion;
      WidgetsBinding.instance.addPostFrameCallback((_) => _handleChatRequest());
    }
  }

  Future<void> _bootstrap() async {
    await _hydrate();
    await _handleChatRequest();
  }

  Future<void> _handleChatRequest() async {
    final state = context.read<AppState>();
    final pending = state.consumePendingChat();
    if (pending != null) {
      if (pending.isExpired) return;
      await _send(text: pending.message, startNew: pending.startNew);
      return;
    }
    final resumeId = state.consumeResumeConversation();
    if (resumeId != null) {
      await _hydrate(conversationId: resumeId);
    }
  }

  Future<void> _hydrate({String? conversationId, bool startNew = false}) async {
    if (!mounted) return;
    setState(() {
      _hydrating = true;
      _error = null;
    });
    if (startNew) {
      setState(() {
        _messages = <ChatMessage>[];
        _conversationId = null;
      });
    }
    try {
      final state = context.read<AppState>();
      var id = conversationId ?? state.consumeResumeConversation();
      if (id == null && _conversationId == null) {
        final conversations = await state.api.conversations(limit: 1);
        if (conversations.isNotEmpty) id = conversations.first.id;
      }
      if (id != null) {
        final data = await state.api.conversationMessages(id);
        if (!mounted) return;
        setState(() {
          _messages = _mapHistory(data.messages);
          _conversationId = id;
        });
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Son sohbetin yüklenemedi.');
    } finally {
      if (mounted) {
        setState(() => _hydrating = false);
        _scrollToBottom();
      }
    }
  }

  List<ChatMessage> _mapHistory(List<ConversationMessage> messages) {
    final result = <ChatMessage>[];
    var pendingAttachments = <ConversationAttachment>[];
    for (final message in messages) {
      if (message.role == 'tool') {
        pendingAttachments = [...pendingAttachments, ...message.attachments];
        continue;
      }
      final attachments = <ConversationAttachment>[
        ...pendingAttachments,
        ...message.attachments,
      ];
      pendingAttachments = <ConversationAttachment>[];
      if (message.role == 'user' || message.role == 'assistant') {
        result.add(
          ChatMessage(
            id: message.id,
            role: message.role,
            content: message.content,
            createdAt: message.createdAt,
            attachments: attachments,
            toolName: message.toolName,
          ),
        );
      }
    }
    return result;
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent + 80,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    });
  }

  Future<String> _send({
    String? text,
    String? approvalId,
    String? approvalDecision,
    bool startNew = false,
  }) async {
    if (_streaming) return '';
    final state = context.read<AppState>();
    final message = (text ?? _input.text).trim();
    final attachment = _attachmentBytes;
    final attachmentName = _attachmentName;
    final attachmentType = _attachmentType;
    if (message.isEmpty && attachment == null) return '';
    if (startNew) {
      setState(() {
        _messages = <ChatMessage>[];
        _conversationId = null;
      });
    }
    _input.clear();
    final now = DateTime.now().toIso8601String();
    final userMessage = ChatMessage(
      id: 'local-user-${DateTime.now().microsecondsSinceEpoch}',
      role: 'user',
      content: message.isEmpty ? 'Bu fişi analiz eder misin?' : message,
      createdAt: now,
    );
    final assistant = ChatMessage(
      id: 'local-assistant-${DateTime.now().microsecondsSinceEpoch}',
      role: 'assistant',
      content: '',
      createdAt: now,
      isStreaming: true,
    );
    setState(() {
      _messages = [..._messages, userMessage, assistant];
      _streaming = true;
      _error = null;
      _attachmentBytes = null;
      _attachmentName = null;
      _attachmentType = null;
    });
    _scrollToBottom();

    final body = <String, dynamic>{
      'message': message.isEmpty ? 'Bu fişi analiz eder misin?' : message,
      'conversation_id': ?_conversationId,
      'receipt_image_base64': ?(attachment == null
          ? null
          : base64Encode(attachment)),
      'receipt_filename': ?attachmentName,
      'receipt_content_type': ?attachmentType,
      'approval_id': ?approvalId,
      'approval_decision': ?approvalDecision,
    };

    try {
      final stream = state.api.streamChat(body);
      final completer = Completer<void>();
      _streamCompleter = completer;
      _streamSubscription = stream.listen(
        (event) {
          if (!mounted) return;
          setState(() => _applyEvent(event, assistant));
          _scrollToBottom();
        },
        onError: (Object error) {
          if (mounted) {
            setState(() {
              assistant.content = error is ApiException
                  ? error.message
                  : 'Koç akışı başlatılamadı, tekrar dener misin?';
              assistant.isStreaming = false;
            });
          }
          if (!completer.isCompleted) completer.complete();
        },
        onDone: () {
          if (!completer.isCompleted) completer.complete();
        },
        cancelOnError: true,
      );
      await completer.future;
    } catch (error) {
      if (mounted) {
        setState(() {
          assistant.content = error is ApiException
              ? error.message
              : 'Koç akışı başlatılamadı, tekrar dener misin?';
          assistant.isStreaming = false;
        });
      }
    } finally {
      await _streamSubscription?.cancel();
      _streamSubscription = null;
      _streamCompleter = null;
      if (mounted) {
        setState(() {
          assistant.isStreaming = false;
          _streaming = false;
        });
        _scrollToBottom();
      }
    }

    final answer = assistant.content;
    if (_speakResponses && answer.trim().isNotEmpty) {
      await _tts.speak(answer, state.api);
    }
    if (_voiceSessionActive && !_voicePaused) {
      setState(() => _voiceStatus = 'Konuşmaya başlayabilirsin');
    }
    return answer;
  }

  void _applyEvent(ChatStreamEvent event, ChatMessage assistant) {
    switch (event) {
      case MessageStartEvent():
        _conversationId = event.conversationId;
      case ToolCallEvent():
        assistant.traces.insert(
          0,
          ChatToolTrace(
            name: event.toolName,
            detail: _describeToolInput(event.toolName, event.input),
          ),
        );
      case ToolResultEvent():
        final trace = assistant.traces
            .where((t) => t.name == event.toolName && t.status == 'running')
            .firstOrNull;
        final detail = _describeToolResult(event.toolName, event.result);
        if (trace != null) {
          trace.status = 'done';
          trace.detail = detail;
        } else {
          assistant.traces.insert(
            0,
            ChatToolTrace(name: event.toolName, detail: detail, status: 'done'),
          );
        }
        final chart = event.result['chart'];
        if (chart is Map) {
          assistant.attachments.add(
            ConversationAttachment(
              type: 'chart',
              chart: ChatChartSpec.fromJson(chart.cast<String, dynamic>()),
            ),
          );
        }
        if (event.result['report_id'] != null &&
            event.result['download_url'] != null) {
          assistant.attachments.add(
            ConversationAttachment(
              type: 'report',
              reportId: event.result['report_id'].toString(),
              downloadUrl: event.result['download_url'].toString(),
              filename: event.result['filename']?.toString(),
              title: event.result['title']?.toString(),
              format: event.result['format']?.toString(),
            ),
          );
        }
      case ImageEvent():
        assistant.attachments.add(
          ConversationAttachment(
            type: 'image',
            imageUrl: event.imageUrl,
            altText: event.altText,
          ),
        );
      case ApprovalRequiredEvent():
        assistant.approval = ChatApproval(
          approvalId: event.approvalId,
          toolName: event.toolName,
          actionLabel: event.actionLabel,
          summary: event.summary,
          details: event.details,
          input: event.input,
        );
        assistant.traces.insert(
          0,
          ChatToolTrace(
            name: event.toolName,
            detail: 'Kullanıcı onayı bekleniyor',
          ),
        );
      case DeltaEvent():
        assistant.content += event.content;
      case DoneEvent():
        assistant.isStreaming = false;
    }
  }

  String _describeToolInput(String name, Map<String, dynamic> input) {
    final parts = <String>[];
    for (final key in [
      'category',
      'target',
      'concept',
      'days',
      'status',
      'filename',
    ]) {
      final value = input[key];
      if (value != null && value.toString().isNotEmpty) {
        parts.add('$key: $value');
      }
    }
    if (parts.isEmpty) return 'Araç çağrıldı.';
    return parts.join(' · ');
  }

  String _describeToolResult(String name, Map<String, dynamic> result) {
    if (result['error'] != null) return 'Araç hata döndürdü.';
    switch (name) {
      case 'get_spending':
        final expense = result['total_expense'] ?? result['expense'];
        if (expense != null) {
          return 'Toplam gider: ${TlFormat.money(expense.toString())}';
        }
        return 'Harcama özeti alındı.';
      case 'get_subscriptions':
        final count =
            result['count'] ??
            (result['subscriptions'] is List
                ? (result['subscriptions'] as List).length
                : null);
        return count == null
            ? 'Abonelikler listelendi.'
            : '$count kayıt listelendi.';
      case 'analyze_receipt':
        return 'Fiş analiz edildi; kayıt onayı bekleniyor.';
      case 'visualize_spending':
      case 'visualize_saving_goals':
        return 'Grafik verisi hazırlandı.';
      case 'generate_monthly_report':
        return 'Aylık rapor hazırlandı.';
      case 'illustrate_concept':
        return 'Kavram görseli üretildi.';
      case 'explain_concept':
        return 'Kavram açıklaması hazırlandı.';
      case 'simulate_scenario':
        return 'Senaryo simüle edildi.';
      case 'get_user_memory':
        return 'Koç hafızası okundu.';
      default:
        return 'Araç tamamlandı.';
    }
  }

  Future<void> _decideApproval(ChatMessage message, bool approved) async {
    final approval = message.approval;
    if (approval == null || !approval.isPending || _streaming) return;
    setState(() {
      approval.status = approved ? 'approved' : 'rejected';
    });
    await _send(
      text: approved ? 'Bu işlemi onaylıyorum.' : 'Bu işlemi reddediyorum.',
      approvalId: approval.approvalId,
      approvalDecision: approved ? 'approved' : 'rejected',
    );
  }

  Future<void> _stopStreaming() async {
    await _streamSubscription?.cancel();
    _streamSubscription = null;
    final completer = _streamCompleter;
    _streamCompleter = null;
    if (completer != null && !completer.isCompleted) completer.complete();
    if (!mounted) return;
    setState(() {
      _streaming = false;
      for (final message in _messages) {
        message.isStreaming = false;
      }
    });
  }

  Future<void> _newChat() async {
    await _stopStreaming();
    await _tts.stop();
    setState(() {
      _messages = <ChatMessage>[];
      _conversationId = null;
      _error = null;
      _streaming = false;
      _showTools = false;
    });
    context.read<AppState>().setResumeConversation(null);
  }

  Future<void> _openHistory() async {
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => const ChatHistoryScreen()),
    );
    if (id != null && mounted) {
      await _hydrate(conversationId: id);
    }
  }

  Future<void> _pickAttachment() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 2200,
        imageQuality: 88,
      );
      if (file == null) return;
      final name = file.name.toLowerCase();
      if (!name.endsWith('.jpg') &&
          !name.endsWith('.jpeg') &&
          !name.endsWith('.png') &&
          !name.endsWith('.webp')) {
        showAppSnack(
          context,
          'Sohbete yalnızca JPG, PNG veya WEBP fişi ekleyebilirsin.',
        );
        return;
      }
      final bytes = await file.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) {
        showAppSnack(context, 'Fiş dosyası en fazla 5 MB olmalı.');
        return;
      }
      setState(() {
        _attachmentBytes = bytes;
        _attachmentName = file.name;
        _attachmentType = name.endsWith('.png')
            ? 'image/png'
            : name.endsWith('.webp')
            ? 'image/webp'
            : 'image/jpeg';
      });
    } catch (_) {
      if (mounted) showAppSnack(context, 'Fiş eklenemedi.');
    }
  }

  Future<void> _toggleMic() async {
    if (_transcribing) return;
    if (_voiceSessionActive && _voicePaused) {
      showAppSnack(context, 'Mikrofon kapalı; önce mikrofonu aç.');
      return;
    }
    if (_recording) {
      setState(() {
        _recording = false;
        _transcribing = true;
      });
      final bytes = await _recorder.stop();
      if (bytes == null) {
        if (mounted) {
          setState(() => _transcribing = false);
          showAppSnack(context, 'Ses kaydı alınamadı.');
        }
        return;
      }
      try {
        final text = await context.read<AppState>().api.transcribe(
          bytes: bytes,
          filename: 'ses-kaydi.m4a',
          contentType: 'audio/mp4',
        );
        if (!mounted) return;
        setState(() => _transcribing = false);
        if (text.trim().isEmpty) {
          showAppSnack(context, 'Ses kaydında anlaşılır konuşma bulunamadı.');
          return;
        }
        await _send(text: text.trim());
      } on ApiException catch (error) {
        if (!mounted) return;
        setState(() => _transcribing = false);
        showAppSnack(context, error.message);
      } catch (_) {
        if (!mounted) return;
        setState(() => _transcribing = false);
        showAppSnack(context, 'Ses yazıya çevrilemedi.');
      }
      return;
    }
    final started = await _recorder.start();
    if (!mounted) return;
    if (!started) {
      showAppSnack(context, 'Mikrofon izni gerekli.');
      return;
    }
    setState(() {
      _recording = true;
      if (_voiceSessionActive) _voiceStatus = 'Seni dinliyorum';
    });
  }

  Future<void> _toggleVoiceSession() async {
    if (_voiceSessionActive) {
      await _recorder.cancel();
      await _tts.stop();
      setState(() {
        _voiceSessionActive = false;
        _voicePaused = false;
        _recording = false;
      });
      return;
    }
    try {
      await context.read<AppState>().api.voiceSession();
      if (!mounted) return;
      setState(() {
        _voiceSessionActive = true;
        _voicePaused = false;
        _voiceStatus = 'Sesli sohbet açık; konuşmak için mikrofona bas.';
        _voiceHintShown = true;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      showAppSnack(context, '${error.message} Normal sesli akışa geçtim.');
      setState(() {
        _voiceSessionActive = true;
        _voiceStatus = 'Sesli sohbet açık; konuşmak için mikrofona bas.';
      });
    }
  }

  Future<void> _downloadReport(ConversationAttachment attachment) async {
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
      if (mounted) showAppSnack(context, error.message);
    } catch (_) {
      if (mounted) showAppSnack(context, 'Rapor indirilemedi.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Column(
      children: [
        _buildHeader(state),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ErrorNote(_error!, onRetry: _bootstrap),
          ),
        Expanded(
          child: _hydrating
              ? const LoadingBlock(label: 'Son sohbet yükleniyor...')
              : _showTools
              ? _buildToolList()
              : _buildMessages(state),
        ),
        if (_voiceSessionActive) _buildVoiceStrip(),
        _buildComposer(state),
      ],
    );
  }

  Widget _buildHeader(AppState state) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const StampLabel('Canlı koç', icon: Icons.bolt, rotate: false),
                const SizedBox(height: 3),
                Text(
                  state.isKid ? 'Koçun seni dinliyor' : 'Konuşma masası',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ],
            ),
          ),
          if (!state.isKid)
            IconButton(
              tooltip: _showTools ? 'Sohbete dön' : 'Araç izi',
              onPressed: () => setState(() => _showTools = !_showTools),
              icon: Icon(
                _showTools ? Icons.chat_bubble_outline : Icons.build_outlined,
                color: _showTools ? palette.primary : null,
              ),
            ),
          IconButton(
            tooltip: _speakResponses
                ? 'Sesli okumayı kapat'
                : 'Sesli okumayı aç',
            onPressed: () => setState(() => _speakResponses = !_speakResponses),
            icon: Icon(
              _speakResponses ? Icons.volume_up : Icons.volume_off_outlined,
              color: _speakResponses ? palette.primary : null,
            ),
          ),
          IconButton(
            tooltip: 'Sohbet geçmişi',
            onPressed: _openHistory,
            icon: const Icon(Icons.history),
          ),
          IconButton(
            tooltip: 'Yeni sohbet',
            onPressed: _newChat,
            icon: const Icon(Icons.add_comment_outlined),
          ),
        ],
      ),
    );
  }

  Widget _buildMessages(AppState state) {
    if (_messages.isEmpty) {
      return _ChatEmptyState(
        isKid: state.isKid,
        onSuggestion: (text) {
          _input.text = text;
          _input.selection = TextSelection.collapsed(
            offset: _input.text.length,
          );
        },
      );
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
      itemCount: _messages.length,
      itemBuilder: (context, index) {
        final message = _messages[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: message.isUser
              ? _UserBubble(message: message)
              : _AssistantBubble(
                  message: message,
                  isKid: state.isKid,
                  onSpeak: () => _tts.speak(message.content, state.api),
                  onApprove: () => _decideApproval(message, true),
                  onReject: () => _decideApproval(message, false),
                  onDownloadReport: _downloadReport,
                  streaming: _streaming,
                ),
        );
      },
    );
  }

  Widget _buildToolList() {
    final palette = AppPalette.of(context);
    final traces = _messages.expand((m) => m.traces).toList();
    if (traces.isEmpty) {
      return const EmptyState(
        title: 'Araç izi boş',
        message: 'İlk araç çağrısı burada görünecek.',
        icon: Icons.build_outlined,
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      itemCount: traces.length,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (context, index) {
        final trace = traces[index];
        return Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: palette.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            children: [
              Icon(
                trace.status == 'done'
                    ? Icons.check_circle_outline
                    : Icons.hourglass_top,
                size: 17,
                color: trace.status == 'done'
                    ? palette.savings
                    : palette.warning,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trace.name,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      trace.detail,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildVoiceStrip() {
    final palette = AppPalette.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: palette.secondary,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Icon(
            _recording ? Icons.mic : Icons.headphones,
            size: 18,
            color: _recording
                ? palette.destructive
                : palette.secondaryForeground,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _recording ? 'Seni dinliyorum...' : _voiceStatus,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: palette.secondaryForeground),
            ),
          ),
          IconButton(
            tooltip: _voicePaused ? 'Mikrofonu aç' : 'Mikrofonu kapat',
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => _voicePaused = !_voicePaused),
            icon: Icon(_voicePaused ? Icons.mic_off : Icons.mic, size: 18),
          ),
          IconButton(
            tooltip: 'Yanıtı durdur',
            visualDensity: VisualDensity.compact,
            onPressed: () => _tts.stop(),
            icon: const Icon(Icons.stop_circle_outlined, size: 18),
          ),
          IconButton(
            tooltip: 'Sesli sohbeti kapat',
            visualDensity: VisualDensity.compact,
            onPressed: _toggleVoiceSession,
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _buildComposer(AppState state) {
    final palette = AppPalette.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(
        10,
        8,
        10,
        8 + MediaQuery.of(context).padding.bottom * 0.2,
      ),
      decoration: BoxDecoration(
        color: palette.card,
        border: Border(top: BorderSide(color: palette.border)),
      ),
      child: Column(
        children: [
          if (_attachmentBytes != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  const Icon(Icons.attach_file, size: 15),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      _attachmentName ?? 'Fiş görseli',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Eki kaldır',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() {
                      _attachmentBytes = null;
                      _attachmentName = null;
                      _attachmentType = null;
                    }),
                    icon: const Icon(Icons.close, size: 16),
                  ),
                ],
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton(
                tooltip: 'Fiş ekle',
                onPressed: _pickAttachment,
                icon: const Icon(Icons.attach_file),
              ),
              IconButton(
                tooltip: _recording ? 'Kaydı bitir' : 'Sesli yaz',
                onPressed: _toggleMic,
                icon: Icon(
                  _recording ? Icons.stop_circle : Icons.mic_none,
                  color: _recording ? palette.destructive : null,
                ),
              ),
              Expanded(
                child: TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.newline,
                  decoration: InputDecoration(
                    hintText: state.isKid
                        ? 'Koça bir şey yaz...'
                        : 'Harcamanı sor, kavramı öğren...',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: _voiceSessionActive
                    ? 'Sesli sohbeti kapat'
                    : 'Sesli sohbet başlat',
                onPressed: _toggleVoiceSession,
                icon: Icon(
                  Icons.headphones,
                  color: _voiceSessionActive ? palette.primary : null,
                ),
              ),
              if (_streaming)
                IconButton(
                  tooltip: 'Yanıtı durdur',
                  onPressed: _stopStreaming,
                  icon: Icon(
                    Icons.stop_circle_outlined,
                    color: palette.destructive,
                  ),
                ),
              IconButton.filled(
                tooltip: 'Mesaj gönder',
                onPressed: _streaming || _transcribing ? null : () => _send(),
                icon: _streaming || _transcribing
                    ? SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: palette.primaryForeground,
                        ),
                      )
                    : const Icon(Icons.arrow_upward, size: 19),
              ),
            ],
          ),
          if (_transcribing)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Ses yazıya çevriliyor...',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          if (_voiceSessionActive && !_voiceHintShown)
            Text(
              'Sesli sohbet açık. Mikrofona basıp konuş; koç yanıtı sesli okur.',
              style: Theme.of(context).textTheme.labelSmall,
            ),
        ],
      ),
    );
  }
}

class _ChatEmptyState extends StatelessWidget {
  const _ChatEmptyState({required this.isKid, required this.onSuggestion});

  final bool isKid;
  final ValueChanged<String> onSuggestion;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final suggestions = isKid
        ? const [
            'Harçlığımı nasıl biriktiririm?',
            'Faiz nedir, kumbarayla anlatır mısın?',
            'Bu ay nereye para harcamışım?',
            'Bayram paramı nasıl saklamalıyım?',
          ]
        : const [
            'Bu ay markete ne kadar harcadım?',
            'Market harcamam ay ay nasıl değişti?',
            'Hedeflerimi göster',
            'Aboneliklerim nasıl gidiyor?',
            'Çocuğuma faiz nedir kumbarayla anlat',
          ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      children: [
        Center(
          child: Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: palette.secondary,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.auto_awesome,
              size: 30,
              color: palette.secondaryForeground,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          isKid ? 'Koçun seni dinliyor' : 'Koç akışı hazır',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        Text(
          isKid
              ? 'Harçlığın, kumbaran veya bir sorun hakkında konuşabilirsin.'
              : 'Harcamalarını sor, grafiklerle gör, kavramları öğren. Koç verinle konuşur.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: suggestions
              .map(
                (suggestion) => ActionChip(
                  label: Text(suggestion),
                  onPressed: () => onSuggestion(suggestion),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 18),
        Text(
          'Koç finansal danışman değildir; yatırım tavsiyesi vermez.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: palette.mutedForeground),
        ),
      ],
    );
  }
}

class _UserBubble extends StatelessWidget {
  const _UserBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.82,
        ),
        padding: const EdgeInsets.fromLTRB(13, 9, 13, 9),
        decoration: BoxDecoration(
          color: palette.primary,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(16),
            bottomRight: Radius.circular(4),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            ChatMarkdown(
              message.content,
              color: palette.primaryForeground,
              compact: true,
            ),
            const SizedBox(height: 2),
            Text(
              TlFormat.time(message.createdAt),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: palette.primaryForeground.withValues(alpha: 0.65),
                fontSize: 9,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AssistantBubble extends StatelessWidget {
  const _AssistantBubble({
    required this.message,
    required this.isKid,
    required this.onSpeak,
    required this.onApprove,
    required this.onReject,
    required this.onDownloadReport,
    required this.streaming,
  });

  final ChatMessage message;
  final bool isKid;
  final VoidCallback onSpeak;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final Future<void> Function(ConversationAttachment) onDownloadReport;
  final bool streaming;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.92,
        ),
        child: ReceiptTape(
          padding: const EdgeInsets.fromLTRB(13, 18, 13, 16),
          shadow: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Cüzdan Koçu',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: palette.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    TlFormat.time(message.createdAt),
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(fontSize: 9),
                  ),
                  if (message.content.trim().isNotEmpty)
                    IconButton(
                      tooltip: 'Yanıtı sesli oku',
                      visualDensity: VisualDensity.compact,
                      onPressed: onSpeak,
                      icon: const Icon(Icons.volume_up_outlined, size: 16),
                    ),
                ],
              ),
              if (message.content.trim().isEmpty && message.isStreaming)
                Row(
                  children: [
                    SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.8,
                        color: palette.primary,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      'Yanıt hazırlanıyor...',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                )
              else
                ChatMarkdown(message.content),
              if (message.approval != null)
                _ApprovalCard(
                  approval: message.approval!,
                  onApprove: onApprove,
                  onReject: onReject,
                  disabled: streaming,
                ),
              ...message.attachments.map(
                (attachment) => _AttachmentView(
                  attachment: attachment,
                  onDownloadReport: onDownloadReport,
                ),
              ),
              if (!isKid && message.traces.isNotEmpty)
                _TraceExpansion(traces: message.traces),
            ],
          ),
        ),
      ),
    );
  }
}

class _TraceExpansion extends StatelessWidget {
  const _TraceExpansion({required this.traces});

  final List<ChatToolTrace> traces;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: EdgeInsets.zero,
        dense: true,
        title: Text(
          'Araç izi (${traces.length})',
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: palette.mutedForeground),
        ),
        children: traces
            .map(
              (trace) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      trace.status == 'done'
                          ? Icons.check_circle_outline
                          : Icons.hourglass_top,
                      size: 13,
                      color: trace.status == 'done'
                          ? palette.savings
                          : palette.warning,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        '${trace.name} · ${trace.detail}',
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(fontSize: 10),
                      ),
                    ),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _ApprovalCard extends StatelessWidget {
  const _ApprovalCard({
    required this.approval,
    required this.onApprove,
    required this.onReject,
    required this.disabled,
  });

  final ChatApproval approval;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final statusLabel = approval.status == 'approved'
        ? 'Onaylandı'
        : approval.status == 'rejected'
        ? 'Reddedildi'
        : 'Onay bekliyor';
    final statusColor = approval.status == 'approved'
        ? palette.savings
        : approval.status == 'rejected'
        ? palette.destructive
        : palette.warning;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.secondary.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const StampLabel('Onay fişi', rotate: false),
              const Spacer(),
              StatusPill(label: statusLabel, color: statusColor),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            approval.actionLabel,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 3),
          Text(approval.summary, style: Theme.of(context).textTheme.bodySmall),
          ...approval.details.map(
            (detail) => Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('• '),
                  Expanded(
                    child: Text(
                      detail,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (approval.input.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              approval.input.entries
                  .where((entry) => entry.key != 'message')
                  .map((entry) => '${entry.key}: ${entry.value}')
                  .join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(fontSize: 9.5),
            ),
          ],
          if (approval.isPending) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: disabled ? null : onApprove,
                    child: const Text('Onayla'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: disabled ? null : onReject,
                    child: const Text('Reddet'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _AttachmentView extends StatelessWidget {
  const _AttachmentView({
    required this.attachment,
    required this.onDownloadReport,
  });

  final ConversationAttachment attachment;
  final Future<void> Function(ConversationAttachment) onDownloadReport;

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
            errorBuilder: (context, error, stack) => Container(
              padding: const EdgeInsets.all(12),
              color: palette.muted,
              child: Text(
                'Görsel yüklenemedi.',
                style: Theme.of(context).textTheme.labelSmall,
              ),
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    attachment.title ?? 'Aylık koç raporu',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text(
                    'DOCX rapor',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () => onDownloadReport(attachment),
              child: const Text('İndir'),
            ),
          ],
        ),
      );
    }
    return const SizedBox.shrink();
  }
}
