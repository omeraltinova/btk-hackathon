import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';
import 'package:share_plus/share_plus.dart';

import '../core/api_client.dart';
import '../core/app_state.dart';
import '../core/auth_store.dart';
import '../core/content.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import 'chat_history_screen.dart';
import 'shell.dart';

/// Streaming AI coach conversation with tools, approvals, attachments, voice.
/// Web parity: `ChatStream` (Sohbet / Araç izi tabs, tools tab hidden for kids).
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  final _draft = TextEditingController();
  final _scroll = ScrollController();
  final List<_ChatItem> _messages = [];
  final List<_ToolTrace> _trace = [];
  String? _conversationId;
  bool _streaming = false;
  bool _booting = true;
  bool _autoRead = false;
  StreamSubscription<ChatStreamEvent>? _streamSub;
  int _revision = -1;

  // Voice
  final _recorder = AudioRecorder();
  final _player = AudioPlayer();
  bool _recording = false;
  bool _voiceChat = false;
  bool _voiceMicPaused = false;
  Timer? _silenceTimer;
  StreamSubscription<Amplitude>? _ampSub;
  final Map<String, String> _ttsCache = {};
  int _ttsSeq = 0;

  // Receipt attach
  XFile? _receipt;
  String? _receiptBase64;

  int _suggestionIndex = 0;
  Timer? _suggestionTimer;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _suggestionTimer =
        Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted) setState(() => _suggestionIndex++);
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    _draft.dispose();
    _scroll.dispose();
    _streamSub?.cancel();
    _suggestionTimer?.cancel();
    _silenceTimer?.cancel();
    _ampSub?.cancel();
    _recorder.dispose();
    _player.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.watch<AuthStore>();
    final wantTabs = auth.isKid ? 1 : 2;
    if (_tabs.length != wantTabs) {
      _tabs.dispose();
      _tabs = TabController(length: wantTabs, vsync: this);
    }
    if (auth.profileRevision != _revision) {
      _revision = auth.profileRevision;
      _autoRead = auth.isKid; // default ON for kids (web behavior)
      WidgetsBinding.instance.addPostFrameCallback((_) => _boot());
    }
    // Pending cross-screen message?
    final pending =
        context.read<AppState>().takePendingChatMessage();
    if (pending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (pending.startNew) {
          _startNew(local: true);
        }
        _send(pending.message);
      });
    }
  }

  Future<void> _boot() async {
    if (!mounted) return;
    setState(() {
      _booting = true;
      _messages.clear();
      _trace.clear();
      _conversationId = null;
    });
    final auth = context.read<AuthStore>();
    try {
      final saved = await AppState.activeThreadId();
      String? threadId = saved;
      if (threadId == null) {
        final recent = await auth.guard(
            () => auth.api.conversations(limit: 1));
        threadId = recent.isEmpty ? null : recent.first.id;
      }
      if (threadId != null) {
        final history = await auth.guard(
            () => auth.api.conversationMessages(threadId!));
        if (!mounted) return;
        setState(() {
          _conversationId = threadId;
          for (final message in history) {
            _messages.add(_ChatItem(
              role: message.role,
              content: message.content,
              toolName: message.toolName,
              attachments: [
                for (final attachment in message.attachments)
                  _Attachment.fromHistory(attachment),
              ],
            ));
          }
        });
      }
    } on ApiError {
      // Start fresh on failure (web hydrates best-effort).
    } finally {
      if (mounted) setState(() => _booting = false);
    }
  }

  void _startNew({bool local = false}) {
    _streamSub?.cancel();
    setState(() {
      _messages.clear();
      _trace.clear();
      _conversationId = null;
      _streaming = false;
      _receipt = null;
      _receiptBase64 = null;
    });
    AppState.saveActiveThreadId(null);
    if (!local && mounted) showSnack(context, 'Yeni sohbet başlatıldı.');
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send(String text,
      {String? approvalId, String? approvalDecision}) async {
    final message = text.trim();
    if (message.isEmpty || _streaming) return;
    final auth = context.read<AuthStore>();
    setState(() {
      _messages.add(_ChatItem(role: 'user', content: message));
      _streaming = true;
    });
    _draft.clear();
    _scrollDown();

    final payload = <String, dynamic>{
      'message': message,
      if (_conversationId != null)
        'conversation_id': _conversationId,
      if (approvalId != null) 'approval_id': approvalId,
      if (approvalDecision != null)
        'approval_decision': approvalDecision,
      if (_receiptBase64 != null) ...{
        'receipt_image_base64': _receiptBase64,
        'receipt_filename': _receipt?.name ?? 'fis.jpg',
        'receipt_content_type': 'image/jpeg',
      },
    };
    setState(() {
      _receipt = null;
      _receiptBase64 = null;
    });

    _ChatItem? current;
    try {
      _streamSub = auth.api.streamChat(payload).listen(
        (event) {
          if (!mounted) return;
          setState(() {
            switch (event.type) {
              case 'message_start':
                _conversationId = event.conversationId;
                AppState.saveActiveThreadId(event.conversationId);
                current = _ChatItem(role: 'assistant', content: '');
                _messages.add(current!);
              case 'delta':
                current ??= _ChatItem(
                    role: 'assistant', content: '');
                if (!_messages.contains(current)) {
                  _messages.add(current!);
                }
                current!.content += event.content;
              case 'tool_call':
                _trace.add(_ToolTrace(
                    tool: event.toolName,
                    input: event.input,
                    status: 'Çalışıyor…'));
                current ??= _ChatItem(
                    role: 'assistant', content: '');
                if (!_messages.contains(current)) {
                  _messages.add(current!);
                }
              case 'tool_result':
                for (var i = _trace.length - 1;
                    i >= 0;
                    i--) {
                  if (_trace[i].tool == event.toolName &&
                      _trace[i].result == null) {
                    _trace[i] = _ToolTrace(
                        tool: _trace[i].tool,
                        input: _trace[i].input,
                        status: 'Tamamlandı',
                        result: event.result);
                    break;
                  }
                }
                final attachments =
                    _Attachment.fromToolResult(event.result);
                if (attachments.isNotEmpty) {
                  current ??= _ChatItem(
                      role: 'assistant', content: '');
                  if (!_messages.contains(current)) {
                    _messages.add(current!);
                  }
                  current!.attachments.addAll(attachments);
                }
              case 'image':
                current ??=
                    _ChatItem(role: 'assistant', content: '');
                if (!_messages.contains(current)) {
                  _messages.add(current!);
                }
                current!.attachments.add(_Attachment.image(
                    event.imageUrl, event.altText));
              case 'approval_required':
                current ??=
                    _ChatItem(role: 'assistant', content: '');
                if (!_messages.contains(current)) {
                  _messages.add(current!);
                }
                current!.approval = _Approval(
                  id: event.approvalId,
                  tool: event.toolName,
                  actionLabel: event.actionLabel,
                  summary: event.summary,
                  details: event.details,
                );
              case 'done':
                _conversationId = event.conversationId;
                AppState.saveActiveThreadId(event.conversationId);
            }
          });
          _scrollDown();
        },
        onError: (Object error) {
          if (!mounted) return;
          setState(() {
            _streaming = false;
            _messages.add(_ChatItem(
              role: 'assistant',
              content: error is ApiError
                  ? error.message
                  : 'Koç akışı kesildi, tekrar dener misin?',
              isError: true,
            ));
          });
        },
        onDone: () {
          if (!mounted) return;
          final reply = current?.content ?? '';
          setState(() => _streaming = false);
          if (_autoRead && reply.trim().isNotEmpty) {
            _speak(reply);
          }
          if (_voiceChat) _voiceListenLoop();
        },
        cancelOnError: true,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _streaming = false;
        _messages.add(_ChatItem(
          role: 'assistant',
          content: e is ApiError
              ? e.message
              : 'Koç akışı başlatılamadı, tekrar dener misin?',
          isError: true,
        ));
      });
    }
  }

  void _stopStream() {
    _streamSub?.cancel();
    setState(() => _streaming = false);
  }

  // --- TTS ------------------------------------------------------------------

  String _stripMarkdown(String text) {
    return text
        .replaceAll(RegExp(r'[#*_`>-]'), '')
        .replaceAll(RegExp(r'\[([^\]]+)\]\([^)]+\)'), r'$1')
        .trim();
  }

  Future<void> _speak(String text) async {
    final seq = ++_ttsSeq;
    final plain = _stripMarkdown(text);
    if (plain.isEmpty) return;
    try {
      var path = _ttsCache[plain];
      if (path == null) {
        final bytes =
            await context.read<AuthStore>().api.speak(plain);
        final dir = await getTemporaryDirectory();
        path =
            '${dir.path}/tts_${DateTime.now().millisecondsSinceEpoch}.wav';
        await File(path).writeAsBytes(bytes);
        _ttsCache[plain] = path;
      }
      if (seq != _ttsSeq) return; // superseded
      await _player.stop();
      await _player.play(DeviceFileSource(path));
    } on ApiError catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _stopSpeech() async {
    _ttsSeq++;
    await _player.stop();
  }

  // --- One-shot STT -----------------------------------------------------------

  Future<void> _recordOnce() async {
    if (_recording) {
      await _finishRecording(sendAsMessage: true);
      return;
    }
    if (!await _recorder.hasPermission()) {
      if (mounted) {
        showSnack(context,
            'Mikrofon izni gerekli; ayarlardan açar mısın?',
            error: true);
      }
      return;
    }
    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/stt_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc), path: path);
    if (!mounted) return;
    setState(() => _recording = true);
    showSnack(context, 'Dinliyorum… Bitince mikrofona tekrar dokun.');
  }

  Future<void> _finishRecording({required bool sendAsMessage}) async {
    final api = context.read<AuthStore>().api;
    final path = await _recorder.stop();
    if (!mounted) return;
    setState(() => _recording = false);
    if (path == null) return;
    try {
      final text = await api.transcribe(path, 'audio/m4a');
      if (!mounted) return;
      if (text.trim().isEmpty) {
        showSnack(context,
            'Söylediğin anlaşılamadı, tekrar dener misin?',
            error: true);
        return;
      }
      if (sendAsMessage) {
        _send(text);
      } else {
        setState(() => _draft.text = text);
      }
    } on ApiError catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  // --- Cascade voice chat -------------------------------------------------------

  Future<void> _toggleVoiceChat() async {
    if (_voiceChat) {
      await _stopVoiceChat();
      return;
    }
    if (!await _recorder.hasPermission()) {
      if (mounted) {
        showSnack(context,
            'Mikrofon izni gerekli; ayarlardan açar mısın?',
            error: true);
      }
      return;
    }
    setState(() {
      _voiceChat = true;
      _voiceMicPaused = false;
    });
    if (mounted) {
      showSnack(context,
          'Sesli sohbet başladı. Konuş; susunca koç cevaplayacak.');
    }
    await _voiceListenLoop();
  }

  Future<void> _stopVoiceChat() async {
    _silenceTimer?.cancel();
    await _ampSub?.cancel();
    if (await _recorder.isRecording()) {
      await _recorder.stop();
    }
    await _stopSpeech();
    if (mounted) setState(() => _voiceChat = false);
  }

  /// Records until ~950ms of silence, then STT → send → (auto-read) → loop.
  Future<void> _voiceListenLoop() async {
    if (!_voiceChat || _voiceMicPaused || !mounted) return;
    if (_streaming) return;
    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc), path: path);
    if (mounted) setState(() => _recording = true);
    await _ampSub?.cancel();
    _silenceTimer?.cancel();
    _ampSub = _recorder
        .onAmplitudeChanged(const Duration(milliseconds: 150))
        .listen((amplitude) async {
      if (!_voiceChat || _voiceMicPaused) return;
      // RMS gate: amplitude.current is dB-ish; below -28 ≈ silence.
      if (amplitude.current > -28) {
        _silenceTimer?.cancel();
        _silenceTimer = null;
        return;
      }
      _silenceTimer ??= Timer(
          const Duration(milliseconds: 950), () async {
        await _ampSub?.cancel();
        _silenceTimer = null;
        final stopped = await _recorder.stop();
        if (mounted) setState(() => _recording = false);
        if (!_voiceChat || stopped == null) return;
        if (!mounted) return;
        final api = context.read<AuthStore>().api;
        try {
          final text = await api.transcribe(stopped, 'audio/m4a');
          if (!_voiceChat || !mounted) return;
          if (text.trim().isEmpty) {
            _voiceListenLoop();
            return;
          }
          await _speakVoiceTurn(text);
        } on ApiError catch (e) {
          if (mounted) {
            // ignore: use_build_context_synchronously
            showSnack(context, e.message, error: true);
          }
          _voiceListenLoop();
        }
      });
    });
  }

  /// One voice turn: send via stream, then speak the reply aloud.
  Future<void> _speakVoiceTurn(String text) async {
    await _sendAndWait(text);
    if (!_voiceChat || !mounted) return;
    final last = _messages.lastWhere(
      (m) => m.role == 'assistant',
      orElse: () => _ChatItem(role: 'assistant', content: ''),
    );
    if (last.content.trim().isNotEmpty) {
      await _speak(last.content);
      // Wait for playback to finish before listening again.
      await _player.onPlayerComplete.first
          .timeout(const Duration(seconds: 60), onTimeout: () {});
    }
    _voiceListenLoop();
  }

  /// Sends and completes when the stream ends.
  Future<void> _sendAndWait(String text) async {
    final completer = Completer<void>();
    final message = text.trim();
    if (message.isEmpty) return;
    final auth = context.read<AuthStore>();
    setState(() {
      _messages.add(_ChatItem(role: 'user', content: message));
      _streaming = true;
    });
    _scrollDown();
    _ChatItem? current;
    auth.api.streamChat({
      'message': message,
      if (_conversationId != null)
        'conversation_id': _conversationId,
    }).listen(
      (event) {
        if (!mounted) return;
        setState(() {
          switch (event.type) {
            case 'message_start':
              _conversationId = event.conversationId;
              current =
                  _ChatItem(role: 'assistant', content: '');
              _messages.add(current!);
            case 'delta':
              current ??=
                  _ChatItem(role: 'assistant', content: '');
              if (!_messages.contains(current)) {
                _messages.add(current!);
              }
              current!.content += event.content;
            case 'tool_result':
              current ??=
                  _ChatItem(role: 'assistant', content: '');
              if (!_messages.contains(current)) {
                _messages.add(current!);
              }
              current!.attachments.addAll(
                  _Attachment.fromToolResult(event.result));
            case 'image':
              current ??=
                  _ChatItem(role: 'assistant', content: '');
              if (!_messages.contains(current)) {
                _messages.add(current!);
              }
              current!.attachments.add(
                  _Attachment.image(event.imageUrl, event.altText));
            case 'done':
              _conversationId = event.conversationId;
          }
        });
        _scrollDown();
      },
      onError: (_) {
        if (mounted) setState(() => _streaming = false);
        if (!completer.isCompleted) completer.complete();
      },
      onDone: () {
        if (mounted) setState(() => _streaming = false);
        if (!completer.isCompleted) completer.complete();
      },
      cancelOnError: true,
    );
    return completer.future;
  }

  // --- Receipt attach -------------------------------------------------------------

  Future<void> _attachReceipt() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (bytes.lengthInBytes > 7 * 1024 * 1024) {
      if (mounted) {
        showSnack(
            context, 'Görsel 7 MB altında olmalı.', error: true);
      }
      return;
    }
    setState(() {
      _receipt = file;
      _receiptBase64 = base64Encode(bytes);
    });
  }

  // --- UI ------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthStore>();
    final kid = auth.isKid;
    final suggestions = kid ? kidSuggestions : adultSuggestions;
    final placeholder =
        suggestions[_suggestionIndex % suggestions.length];
    return Scaffold(
      appBar: CkAppBar(
        title: kid ? 'Koç' : 'Sohbet',
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            tooltip: 'Sohbet geçmişi',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                  builder: (_) => const ChatHistoryScreen()),
            ).then((_) => _boot()),
          ),
          IconButton(
            tooltip: 'Yeni sohbet',
            icon: const Icon(Icons.add_comment_outlined),
            onPressed: () => _startNew(),
          ),
        ],
      ),
      body: Column(
        children: [
          if (!kid)
            TabBar(
              controller: _tabs,
              tabs: const [
                Tab(text: 'Sohbet'),
                Tab(text: 'Araç izi'),
              ],
            ),
          Expanded(
            child: kid
                ? _chatPane(placeholder, suggestions)
                : TabBarView(
                    controller: _tabs,
                    children: [
                      _chatPane(placeholder, suggestions),
                      _ToolTracePane(trace: _trace),
                    ],
                  ),
          ),
          _composer(placeholder),
        ],
      ),
    );
  }

  Widget _chatPane(String placeholder, List<String> suggestions) {
    if (_booting) {
      return const LoadingView(label: 'Sohbet açılıyor…');
    }
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.all(16),
      children: [
        if (_messages.isEmpty) ...[
          EmptyView(
            icon: Icons.chat_bubble_outline,
            title: context.read<AuthStore>().isKid
                ? 'Merhaba! Ben koçun.'
                : 'Koçunla konuşmaya başla',
            body:
                'Harcamaların, hedeflerin, aboneliklerin hakkında sor; verine bakarak cevaplayayım.',
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final suggestion in suggestions)
                ActionChip(
                  label: Text(suggestion),
                  onPressed: () => _send(suggestion),
                ),
            ],
          ),
        ] else
          for (final message in _messages)
            _MessageBubble(
              item: message,
              streaming: _streaming &&
                  message == _messages.last &&
                  message.role == 'assistant',
              onSpeak: () => _speak(message.content),
              onApprove: message.approval == null
                  ? null
                  : (decision) {
                      final approval = message.approval!;
                      setState(() {
                        message.approval = null;
                        message.content += decision == 'approved'
                            ? '\n\n_Onaylandı._'
                            : '\n\n_Reddedildi._';
                      });
                      _send(
                        decision == 'approved'
                            ? 'Onaylıyorum.'
                            : 'Vazgeçtim.',
                        approvalId: approval.id,
                        approvalDecision: decision,
                      );
                    },
            ),
        if (_streaming)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child:
                      CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Text(
                  _trace.isNotEmpty &&
                          _trace.last.result == null
                      ? 'Verine bakıyorum…'
                      : 'Koç yazıyor…',
                  style:
                      Theme.of(context).textTheme.bodySmall,
                ),
                const Spacer(),
                TextButton(
                  onPressed: _stopStream,
                  child: const Text('Durdur'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _composer(String placeholder) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(
              top: BorderSide(
                  color: scheme.outline.withValues(alpha: 0.5))),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_receipt != null)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: scheme.secondary.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.receipt_long_outlined,
                        size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text(_receipt!.name,
                            overflow:
                                TextOverflow.ellipsis)),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => setState(() {
                        _receipt = null;
                        _receiptBase64 = null;
                      }),
                    ),
                  ],
                ),
              ),
            if (_voiceChat)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      _recording
                          ? Icons.mic
                          : Icons.mic_off_outlined,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(_voiceMicPaused
                          ? 'Mikrofon duraklatıldı'
                          : _recording
                              ? 'Dinliyorum…'
                              : 'Koç cevaplıyor…'),
                    ),
                    IconButton(
                      tooltip: _voiceMicPaused
                          ? 'Mikrofonu aç'
                          : 'Mikrofonu duraklat',
                      icon: Icon(_voiceMicPaused
                          ? Icons.mic_off_outlined
                          : Icons.pause_outlined),
                      onPressed: () => setState(() =>
                          _voiceMicPaused =
                              !_voiceMicPaused),
                    ),
                    IconButton(
                      tooltip: 'Sesli sohbeti bitir',
                      icon: const Icon(Icons.call_end_outlined),
                      onPressed: _toggleVoiceChat,
                    ),
                  ],
                ),
              ),
            Row(
              children: [
                IconButton(
                  tooltip: 'Fiş görseli ekle',
                  icon: const Icon(
                      Icons.add_photo_alternate_outlined),
                  onPressed:
                      _streaming ? null : _attachReceipt,
                ),
                IconButton(
                  tooltip: _recording
                      ? 'Kaydı bitir ve gönder'
                      : 'Sesle yaz',
                  icon: Icon(
                    _recording
                        ? Icons.stop_circle_outlined
                        : Icons.mic_outlined,
                    color: _recording
                        ? scheme.error
                        : null,
                  ),
                  onPressed:
                      _streaming ? null : _recordOnce,
                ),
                IconButton(
                  tooltip: _voiceChat
                      ? 'Sesli sohbeti bitir'
                      : 'Sesli sohbet',
                  icon: Icon(
                    Icons.headphones_outlined,
                    color:
                        _voiceChat ? scheme.primary : null,
                  ),
                  onPressed: _toggleVoiceChat,
                ),
                Expanded(
                  child: TextField(
                    controller: _draft,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(_draft.text),
                    decoration: InputDecoration(
                      hintText: placeholder,
                      contentPadding:
                          const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    padding: EdgeInsets.zero,
                    shape: const CircleBorder(),
                  ),
                  onPressed: _streaming
                      ? null
                      : () => _send(_draft.text),
                  child: const Icon(Icons.send, size: 20),
                ),
              ],
            ),
            Row(
              children: [
                const SizedBox(width: 4),
                const Text('Sesli oku',
                    style: TextStyle(fontSize: 12)),
                Switch(
                  value: _autoRead,
                  onChanged: (value) {
                    setState(() => _autoRead = value);
                    if (!value) _stopSpeech();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// --- Chat data -------------------------------------------------------------------------------

class _ChatItem {
  _ChatItem({
    required this.role,
    required this.content,
    this.toolName,
    List<_Attachment>? attachments,
    this.isError = false,
  }) : attachments = attachments ?? [];

  final String role; // user | assistant | tool
  String content;
  final String? toolName;
  final List<_Attachment> attachments;
  _Approval? approval;
  final bool isError;
}

class _Approval {
  _Approval({
    required this.id,
    required this.tool,
    required this.actionLabel,
    required this.summary,
    required this.details,
  });

  final String id;
  final String tool;
  final String actionLabel;
  final String summary;
  final List<String> details;
}

class _ToolTrace {
  _ToolTrace({
    required this.tool,
    required this.input,
    required this.status,
    this.result,
  });

  final String tool;
  final Map<String, dynamic> input;
  final String status;
  final Map<String, dynamic>? result;
}

class _Attachment {
  _Attachment.chart(this.chart)
      : type = 'chart',
        imageUrl = null,
        altText = null,
        reportId = null,
        downloadUrl = null,
        filename = null,
        title = null,
        format = null;

  _Attachment.image(this.imageUrl, this.altText)
      : type = 'image',
        chart = null,
        reportId = null,
        downloadUrl = null,
        filename = null,
        title = null,
        format = null;

  _Attachment.report({
    this.reportId,
    this.downloadUrl,
    this.filename,
    this.title,
    this.format,
  })  : type = 'report',
        chart = null,
        imageUrl = null,
        altText = null;

  final String type;
  final ChatChartSpec? chart;
  final String? imageUrl;
  final String? altText;
  final String? reportId;
  final String? downloadUrl;
  final String? filename;
  final String? title;
  final String? format;

  /// Parses tool-result payloads (web `chat-attachments.ts`).
  static List<_Attachment> fromToolResult(
      Map<String, dynamic> result) {
    final attachments = <_Attachment>[];
    if (result['chart'] is Map) {
      try {
        attachments.add(_Attachment.chart(ChatChartSpec.fromJson(
            (result['chart'] as Map).cast<String, dynamic>())));
      } catch (_) {}
    }
    if (result['image_url'] is String) {
      attachments.add(_Attachment.image(
        result['image_url'] as String,
        result['alt_text'] as String? ?? '',
      ));
    }
    if (result['report_id'] is String) {
      attachments.add(_Attachment.report(
        reportId: result['report_id'] as String,
        downloadUrl: result['download_url'] as String?,
        filename: result['filename'] as String? ?? 'rapor',
        title: result['title'] as String?,
        format: result['format'] as String?,
      ));
    }
    return attachments;
  }

  static _Attachment fromHistory(ConversationAttachment attachment) {
    switch (attachment.type) {
      case 'chart':
        try {
          return _Attachment.chart(ChatChartSpec.fromJson(
              attachment.chart ?? {}));
        } catch (_) {
          return _Attachment.image(null, null);
        }
      case 'image':
        return _Attachment.image(
            attachment.imageUrl, attachment.altText);
      case 'report':
      default:
        return _Attachment.report(
          reportId: attachment.reportId,
          downloadUrl: attachment.downloadUrl,
          filename: attachment.filename ?? 'rapor',
          title: attachment.title,
          format: attachment.format,
        );
    }
  }
}

// --- Message bubble ------------------------------------------------------------------------------

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.item,
    required this.streaming,
    required this.onSpeak,
    required this.onApprove,
  });

  final _ChatItem item;
  final bool streaming;
  final VoidCallback onSpeak;
  final void Function(String decision)? onApprove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isUser = item.role == 'user';
    final bubble = Container(
      margin: EdgeInsets.only(
        bottom: 10,
        left: isUser ? 40 : 0,
        right: isUser ? 0 : 12,
      ),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isUser
            ? scheme.primary
            : item.isError
                ? scheme.error.withValues(alpha: 0.1)
                : scheme.surface,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(20),
          topRight: const Radius.circular(20),
          bottomLeft: Radius.circular(isUser ? 20 : 6),
          bottomRight: Radius.circular(isUser ? 6 : 20),
        ),
        border: isUser
            ? null
            : Border.all(
                color: scheme.outline.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (item.role == 'tool')
            Text('Araç · ${item.toolName ?? ''}',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary)),
          _MarkdownText(
            text: item.content,
            color: isUser ? scheme.onPrimary : null,
          ),
          for (final attachment in item.attachments) ...[
            const SizedBox(height: 8),
            _AttachmentView(attachment: attachment),
          ],
          if (item.approval != null && onApprove != null) ...[
            const SizedBox(height: 8),
            _ApprovalCard(
              approval: item.approval!,
              onDecision: onApprove!,
            ),
          ],
          if (!isUser && item.content.trim().isNotEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: 'Sesli oku',
                icon: const Icon(Icons.volume_up_outlined,
                    size: 20),
                onPressed: onSpeak,
              ),
            ),
        ],
      ),
    );
    return bubble;
  }
}

/// Minimal markdown renderer matching the web `ChatMessage` subset:
/// h2–h4, bold/italic, bullet/numbered lists, dividers.
class _MarkdownText extends StatelessWidget {
  const _MarkdownText({required this.text, this.color});

  final String text;
  final Color? color;

  List<InlineSpan> _inline(String line, TextStyle base) {
    final spans = <InlineSpan>[];
    final pattern = RegExp(
        r'(\*\*.+?\*\*|\*[^*]+?\*|_[^_]+?_|`[^`]+?`)');
    var index = 0;
    for (final match in pattern.allMatches(line)) {
      if (match.start > index) {
        spans.add(TextSpan(
            text: line.substring(index, match.start)));
      }
      final token = match.group(0)!;
      if (token.startsWith('**')) {
        spans.add(TextSpan(
          text: token.substring(2, token.length - 2),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ));
      } else if (token.startsWith('`')) {
        spans.add(TextSpan(
          text: token.substring(1, token.length - 1),
          style: TextStyle(
            fontFamily: 'monospace',
            backgroundColor:
                base.color?.withValues(alpha: 0.12),
          ),
        ));
      } else {
        spans.add(TextSpan(
          text: token.substring(1, token.length - 1),
          style: const TextStyle(fontStyle: FontStyle.italic),
        ));
      }
      index = match.end;
    }
    if (index < line.length) {
      spans.add(TextSpan(text: line.substring(index)));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context)
        .textTheme
        .bodyMedium!
        .copyWith(color: color, height: 1.5);
    final lines = text.split('\n');
    final blocks = <Widget>[];
    var listBuffer = <String>[];
    var orderedBuffer = <String>[];

    void flushLists() {
      for (final entry in listBuffer) {
        blocks.add(Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('•  ', style: base),
              Expanded(
                  child: RichText(
                      text: TextSpan(
                          style: base,
                          children: _inline(entry, base)))),
            ],
          ),
        ));
      }
      listBuffer = [];
      for (var i = 0; i < orderedBuffer.length; i++) {
        blocks.add(Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${i + 1}.  ', style: base),
              Expanded(
                  child: RichText(
                      text: TextSpan(
                          style: base,
                          children:
                              _inline(orderedBuffer[i], base)))),
            ],
          ),
        ));
      }
      orderedBuffer = [];
    }

    for (final raw in lines) {
      final line = raw.trimRight();
      final bullet = RegExp(r'^[-•]\s+(.*)$').firstMatch(line);
      if (bullet != null) {
        listBuffer.add(bullet.group(1)!);
        continue;
      }
      final ordered =
          RegExp(r'^\d+[.)]\s+(.*)$').firstMatch(line);
      if (ordered != null) {
        orderedBuffer.add(ordered.group(1)!);
        continue;
      }
      flushLists();
      if (line.trim().isEmpty) {
        blocks.add(const SizedBox(height: 6));
      } else if (line.startsWith('#### ')) {
        blocks.add(Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 2),
          child: Text(line.substring(5),
              style: base.copyWith(fontWeight: FontWeight.w800)),
        ));
      } else if (line.startsWith('### ')) {
        blocks.add(Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 2),
          child: Text(line.substring(4),
              style: base.copyWith(
                  fontWeight: FontWeight.w800, fontSize: 16)),
        ));
      } else if (line.startsWith('## ')) {
        blocks.add(Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 2),
          child: Text(line.substring(3),
              style: base.copyWith(
                  fontWeight: FontWeight.w900, fontSize: 18)),
        ));
      } else if (RegExp(r'^---+$').hasMatch(line.trim())) {
        blocks.add(const Divider(height: 16));
      } else {
        blocks.add(RichText(
            text: TextSpan(
                style: base,
                children: _inline(line, base))));
      }
    }
    flushLists();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: blocks,
    );
  }
}

class _ApprovalCard extends StatelessWidget {
  const _ApprovalCard({required this.approval, required this.onDecision});

  final _Approval approval;
  final void Function(String decision) onDecision;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.tertiary.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.tertiary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(approval.actionLabel,
              style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(approval.summary),
          for (final detail in approval.details)
            Text('• $detail',
                style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () => onDecision('approved'),
                  child: const Text('Onayla'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => onDecision('rejected'),
                  child: const Text('Reddet'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AttachmentView extends StatelessWidget {
  const _AttachmentView({required this.attachment});

  final _Attachment attachment;

  Future<void> _downloadReport(BuildContext context) async {
    final reportId = attachment.reportId;
    if (reportId == null) return;
    try {
      final bytes = await context
          .read<AuthStore>()
          .api
          .downloadReport(reportId);
      final dir = await getTemporaryDirectory();
      final path =
          '${dir.path}/${attachment.filename ?? 'rapor'}';
      await File(path).writeAsBytes(bytes);
      if (context.mounted) {
        await SharePlus.instance.share(ShareParams(
          files: [XFile(path)],
          subject: attachment.title ?? 'Rapor',
        ));
      }
    } on ApiError catch (e) {
      if (context.mounted) {
        showSnack(context, e.message, error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    switch (attachment.type) {
      case 'chart':
        if (attachment.chart == null) {
          return const SizedBox.shrink();
        }
        return _ChatChartView(spec: attachment.chart!);
      case 'image':
        if (attachment.imageUrl == null) {
          return const SizedBox.shrink();
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Image.network(
            attachment.imageUrl!,
            errorBuilder: (_, __, ___) => const Text(
                'Görsel yüklenemedi.'),
            loadingBuilder: (context, child, progress) =>
                progress == null
                    ? child
                    : const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(
                            child:
                                CircularProgressIndicator()),
                      ),
          ),
        );
      case 'report':
      default:
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context)
                .colorScheme
                .secondary
                .withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Icon(Icons.description_outlined),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      attachment.title ??
                          attachment.filename ??
                          'Rapor',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700),
                    ),
                    if (attachment.format != null)
                      Text(attachment.format!,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => _downloadReport(context),
                icon: const Icon(Icons.download_outlined,
                    size: 18),
                label: const Text('İndir'),
              ),
            ],
          ),
        );
    }
  }
}

/// Renders chat chart specs (web `ChatChart`): pie / bar / monthly.
class _ChatChartView extends StatelessWidget {
  const _ChatChartView({required this.spec});

  final ChatChartSpec spec;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = [
      scheme.primary,
      scheme.tertiary,
      scheme.secondary,
      Colors.teal,
      Colors.orange,
      Colors.purple,
    ];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest
            .withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(spec.title,
              style:
                  const TextStyle(fontWeight: FontWeight.w800)),
          if (spec.subtitle != null) Text(spec.subtitle!),
          const SizedBox(height: 8),
          SizedBox(
            height: 180,
            child: spec.type == 'pie'
                ? PieChart(
                    PieChartData(
                      centerSpaceRadius: 36,
                      sectionsSpace: 2,
                      sections: [
                        for (var i = 0;
                            i < spec.data.length;
                            i++)
                          PieChartSectionData(
                            value: spec.data[i].value,
                            color:
                                palette[i % palette.length],
                            radius: 52,
                            showTitle: false,
                          ),
                      ],
                    ),
                  )
                : BarChart(
                    BarChartData(
                      barGroups: [
                        for (var i = 0;
                            i < spec.data.length;
                            i++)
                          BarChartGroupData(
                            x: i,
                            barRods: [
                              BarChartRodData(
                                toY: spec.data[i].value,
                                color: palette[
                                    i % palette.length],
                                borderRadius:
                                    BorderRadius.circular(4),
                              ),
                            ],
                          ),
                      ],
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                            sideTitles:
                                SideTitles(showTitles: false)),
                        rightTitles: const AxisTitles(
                            sideTitles:
                                SideTitles(showTitles: false)),
                        leftTitles: const AxisTitles(
                            sideTitles:
                                SideTitles(showTitles: false)),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (value, _) {
                              final index = value.toInt();
                              if (index < 0 ||
                                  index >=
                                      spec.data.length) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding:
                                    const EdgeInsets.only(top: 4),
                                child: Text(
                                  spec.data[index].label,
                                  style: const TextStyle(
                                      fontSize: 9),
                                  overflow:
                                      TextOverflow.ellipsis,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      gridData: const FlGridData(show: false),
                      borderData:
                          FlBorderData(show: false),
                    ),
                  ),
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < spec.data.length; i++)
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: palette[i % palette.length],
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                    child: Text(spec.data[i].label,
                        style: const TextStyle(
                            fontSize: 12))),
                Text(spec.data[i].valueFormatted,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700)),
              ],
            ),
        ],
      ),
    );
  }
}

class _ToolTracePane extends StatelessWidget {
  const _ToolTracePane({required this.trace});

  final List<_ToolTrace> trace;

  @override
  Widget build(BuildContext context) {
    if (trace.isEmpty) {
      return const EmptyView(
        icon: Icons.build_outlined,
        title: 'Henüz araç çağrısı yok',
        body: 'Koç verine bakmak için bir araç kullandığında burada göreceksin.',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: trace.length,
      itemBuilder: (context, index) {
        final item = trace[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: Icon(
              item.result == null
                  ? Icons.hourglass_top_outlined
                  : Icons.check_circle_outline,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: Text(item.tool,
                style: const TextStyle(
                    fontWeight: FontWeight.w700)),
            subtitle: Text(
              '${item.status}\n${item.input.entries.map((e) => '${e.key}: ${e.value}').join(', ')}',
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      },
    );
  }
}
