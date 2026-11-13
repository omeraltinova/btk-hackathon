import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/api_client.dart';
import '../../core/storage/session_store.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/ledger_charts.dart';
import '../../core/widgets/ledger_widgets.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import 'chat_history_screen.dart';
import 'voice_session_screen.dart';

/// Koç (chat) — `/chat` counterpart.
/// SSE stream events: message_start, delta, tool_call, tool_result, image,
/// approval_required, done — rendered as bubbles, tool chips, charts,
/// images and approve/reject cards. Attachments: receipt photos. Voice: mic
/// records → /api/stt → composer; speaker → /api/tts → just_audio.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, this.conversationId, this.pendingMessage});

  final String? conversationId;
  final String? pendingMessage;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _Bubble {
  _Bubble.user(this.text)
      : role = 'user',
        events = const [];

  _Bubble.assistant()
      : role = 'assistant',
        text = '',
        events = [];

  final String role;
  String text;
  final List<Map<String, dynamic>> events; // tool/image/approval events
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _recorder = AudioRecorder();
  final _player = AudioPlayer();

  final List<_Bubble> _bubbles = [];
  String? _conversationId;
  bool _streaming = false;
  bool _recording = false;
  bool _speaking = false;
  String? _attachedImage; // base64
  String? _attachedName;
  String? _attachedType;
  String? _error;

  @override
  void initState() {
    super.initState();
    _conversationId = widget.conversationId;
    if (_conversationId == null) {
      // Restore the last active conversation like the web's
      // `cuzdan-kocu.chat.active-conversation` session key.
      SessionStore.readActiveConversationId().then((id) {
        if (id != null && mounted && _conversationId == null) {
          setState(() => _conversationId = id);
          _loadHistory();
        }
      });
    } else {
      _loadHistory();
    }
    if (widget.pendingMessage != null) {
      WidgetsBinding.instance.addPostFrameCallback(
          (_) => _send(widget.pendingMessage!));
    }
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    _recorder.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    try {
      final convo = await context.read<AppState>().api.requestJson(
            '/api/conversations/$_conversationId/messages',
            fromJson: (j) => ConversationMessages.fromJson(
                Map<String, dynamic>.from(j)),
          );
      if (!mounted) return;
      setState(() {
        for (final m in convo.messages) {
          if (m.role == 'user') {
            _bubbles.add(_Bubble.user(m.content));
          } else if (m.role == 'assistant') {
            final b = _Bubble.assistant()..text = m.content;
            for (final a in m.attachments) {
              if (a.type == 'image' && a.imageUrl != null) {
                b.events.add({
                  'type': 'image',
                  'image_url': a.imageUrl,
                  'alt_text': a.altText ?? '',
                });
              } else if (a.type == 'chart' && a.chart != null) {
                b.events.add({'type': 'chart', 'chart': a.chart});
              } else if (a.type == 'report' && a.downloadUrl != null) {
                b.events.add({
                  'type': 'report',
                  'download_url': a.downloadUrl,
                  'filename': a.filename ?? 'rapor',
                  'title': a.title ?? 'Rapor',
                });
              }
            }
            _bubbles.add(b);
          }
        }
      });
      _scrollDown();
    } on ApiError catch (e) {
      setState(() => _error = e.detail);
    }
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _pickReceipt() async {
    final file = await ImagePicker()
        .pickImage(source: ImageSource.gallery, maxWidth: 1600);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    setState(() {
      _attachedImage = base64Encode(bytes);
      _attachedName = file.name;
      _attachedType = 'image/jpeg';
    });
  }

  Future<void> _toggleMic() async {
    if (_recording) {
      final path = await _recorder.stop();
      setState(() => _recording = false);
      if (path == null) return;
      final bytes = await File(path).readAsBytes();
      if (!mounted) return;
      try {
        final text = await context.read<AppState>().api.upload<String>(
              '/api/stt',
              fileField: 'audio',
              bytes: bytes,
              filename: 'ses.m4a',
              contentType: 'audio/m4a',
              parse: (j) => (j as Map)['text'] as String? ?? '',
            );
        if (text.isNotEmpty) {
          _input.text = '${_input.text}$text'.trim();
        }
      } on ApiError catch (e) {
        _toast(e.detail);
      }
      return;
    }
    if (!await _recorder.hasPermission()) {
      _toast('Mikrofon izni verilmedi.');
      return;
    }
    final dir = await getTemporaryDirectory();
    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc),
      path: '${dir.path}/stt_${DateTime.now().millisecondsSinceEpoch}.m4a',
    );
    setState(() => _recording = true);
  }

  Future<void> _speak(_Bubble bubble) async {
    if (bubble.text.isEmpty) return;
    setState(() => _speaking = true);
    try {
      // POST /api/tts takes {text} JSON and returns WAV bytes.
      final data = await context.read<AppState>().api.downloadBytes(
        '/api/tts',
        body: {'text': bubble.text},
      );
      await _playBytes(data);
    } on ApiError catch (e) {
      _toast(e.detail);
    } finally {
      if (mounted) setState(() => _speaking = false);
    }
  }

  Future<void> _playBytes(List<int> bytes) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/tts.mp3');
    await file.writeAsBytes(bytes);
    await _player.setFilePath(file.path);
    await _player.play();
  }

  void _toast(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m)));

  Future<void> _send(String message, {Map<String, dynamic>? extra}) async {
    if (_streaming) return;
    final trimmed = message.trim();
    if (trimmed.isEmpty && extra == null) return;
    setState(() {
      _error = null;
      _streaming = true;
      if (trimmed.isNotEmpty) _bubbles.add(_Bubble.user(trimmed));
    });
    _input.clear();
    _scrollDown();

    final payload = <String, dynamic>{
      'message': trimmed,
      if (_conversationId != null) 'conversation_id': _conversationId,
      if (_attachedImage != null) ...{
        'receipt_image_base64': _attachedImage,
        'receipt_filename': _attachedName,
        'receipt_content_type': _attachedType,
      },
      ...?extra,
    };
    _attachedImage = null;

    _Bubble? assistant;
    try {
      await for (final event
          in context.read<AppState>().api.streamChat(payload)) {
        if (!mounted) return;
        final type = event['type'] as String?;
        switch (type) {
          case 'message_start':
            _conversationId = event['conversation_id'] as String?;
            assistant ??= _Bubble.assistant();
            _bubbles.add(assistant);
          case 'delta':
            assistant ??= _Bubble.assistant()..events.clear();
            if (!_bubbles.contains(assistant)) _bubbles.add(assistant);
            assistant.text += event['content'] as String? ?? '';
          case 'tool_call':
          case 'tool_result':
            assistant ??= _Bubble.assistant();
            if (!_bubbles.contains(assistant)) _bubbles.add(assistant);
            assistant.events.add({
              'type': type,
              'tool_name': event['tool_name'],
              if (type == 'tool_result') 'result': event['result'],
            });
          case 'image':
            assistant ??= _Bubble.assistant();
            if (!_bubbles.contains(assistant)) _bubbles.add(assistant);
            assistant.events.add({
              'type': 'image',
              'image_url': event['image_url'],
              'alt_text': event['alt_text'],
            });
          case 'approval_required':
            assistant ??= _Bubble.assistant();
            if (!_bubbles.contains(assistant)) _bubbles.add(assistant);
            assistant.events.add({
              'type': 'approval_required',
              'approval_id': event['approval_id'],
              'tool_name': event['tool_name'],
              'action_label': event['action_label'],
              'summary': event['summary'],
              'details': event['details'],
            });
          case 'done':
            final convId = event['conversation_id'] as String?;
            if (convId != null) {
              _conversationId = convId;
              SessionStore.saveActiveConversationId(convId);
            }
            // done may carry attachments (chart/report).
            final attachments = event['attachments'];
            if (attachments is List && assistant != null) {
              for (final a in attachments) {
                if (a is Map && a['type'] == 'chart') {
                  assistant.events.add({'type': 'chart', 'chart': a['chart']});
                } else if (a is Map && a['type'] == 'report') {
                  assistant.events.add({
                    'type': 'report',
                    'download_url': a['download_url'],
                    'filename': a['filename'],
                    'title': a['title'],
                  });
                }
              }
            }
        }
        setState(() {});
        _scrollDown();
      }
    } on ApiError catch (e) {
      setState(() => _error = e.detail);
    } catch (_) {
      setState(() => _error = 'Akış kesildi, tekrar dener misin?');
    } finally {
      if (mounted) setState(() => _streaming = false);
    }
  }

  void _approve(Map<String, dynamic> ev, bool approved) {
    ev['resolved'] = approved ? 'approved' : 'rejected';
    setState(() {});
    _send(
      approved ? 'Onaylandı' : 'Reddedildi',
      extra: {
        'approval_id': ev['approval_id'],
        'approval_decision': approved ? 'approved' : 'rejected',
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final isKid = context.watch<AppState>().isKidMode;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(isKid ? 'Koç' : 'Sohbet'),
        actions: [
          IconButton(
            icon: const Icon(Icons.keyboard_voice_outlined),
            tooltip: 'Sesli koç',
            onPressed: () async {
              final id = await Navigator.of(context).push<String>(
                MaterialPageRoute(
                  builder: (_) => VoiceSessionScreen(
                    conversationId: _conversationId,
                  ),
                ),
              );
              // Voice turns share the conversation — reload so text turns
              // taken during the session appear in the transcript.
              if (id != null && mounted) {
                setState(() {
                  _conversationId = id;
                  _bubbles.clear();
                });
                _loadHistory();
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.history_rounded),
            tooltip: 'Geçmiş',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                  builder: (_) => const ChatHistoryScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.edit_note_rounded),
            tooltip: 'Yeni sohbet',
            onPressed: () => setState(() {
              _conversationId = null;
              _bubbles.clear();
              SessionStore.clearActiveConversationId();
            }),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(_error!,
                  style: TextStyle(
                      color: palette.destructive, fontSize: 12.5)),
            ),
          Expanded(
            child: _bubbles.isEmpty
                ? _ChatWelcome(
                    onSuggestion: (s) => _send(s), isKid: isKid)
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    itemCount: _bubbles.length,
                    itemBuilder: (context, i) =>
                        _bubbleWidget(_bubbles[i], palette),
                  ),
          ),
          if (_streaming)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: palette.primary),
                  ),
                  const SizedBox(width: 8),
                  Text('Koç yazıyor…',
                      style: TextStyle(
                          fontSize: 12,
                          color: palette.mutedForeground)),
                ],
              ),
            ),
          if (_attachedImage != null)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: palette.secondary.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.image_outlined, size: 16),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(_attachedName ?? 'fiş.jpg',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12)),
                  ),
                  InkWell(
                    onTap: () => setState(() => _attachedImage = null),
                    child: const Icon(Icons.close, size: 16),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
            child: Row(
              children: [
                IconButton(
                  onPressed: _pickReceipt,
                  icon: const Icon(Icons.document_scanner_outlined),
                  tooltip: 'Fiş ekle',
                ),
                IconButton(
                  onPressed: _toggleMic,
                  icon: Icon(
                    _recording ? Icons.stop_circle : Icons.mic_none,
                    color: _recording ? palette.destructive : null,
                  ),
                  tooltip: 'Sesli yaz',
                ),
                Expanded(
                  child: TextField(
                    controller: _input,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: _send,
                    decoration: InputDecoration(
                      hintText: isKid
                          ? 'Koçuna bir şey sor…'
                          : 'Koç\'a yaz…',
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton.filled(
                  onPressed:
                      _streaming ? null : () => _send(_input.text),
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bubbleWidget(_Bubble b, AppPalette palette) {
    final isUser = b.role == 'user';
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.84,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final ev in b.events)
              _eventWidget(ev, palette, parent: b),
            if (b.text.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isUser
                      ? palette.primary
                      : palette.card,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(isUser ? 16 : 4),
                    bottomRight: Radius.circular(isUser ? 4 : 16),
                  ),
                  border: isUser
                      ? null
                      : Border.all(
                          color: palette.border.withValues(alpha: 0.8)),
                ),
                child: SelectableText(
                  b.text,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: isUser
                        ? palette.primaryForeground
                        : palette.foreground,
                  ),
                ),
              ),
            if (!isUser && b.text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2, left: 4),
                child: InkWell(
                  onTap: _speaking ? null : () => _speak(b),
                  child: Icon(
                    Icons.volume_up_outlined,
                    size: 18,
                    color: palette.mutedForeground,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _eventWidget(Map<String, dynamic> ev, AppPalette palette,
      {required _Bubble parent}) {
    switch (ev['type']) {
      case 'tool_call':
        return Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: palette.muted.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '🔧 ${ev['tool_name']} çalışıyor…',
            style: TextStyle(
              fontSize: 11.5,
              color: palette.mutedForeground,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      case 'tool_result':
        final result = ev['result'];
        final chart = result is Map ? result['chart'] : null;
        final spec = chart is Map
            ? ChatChartSpec.tryParse(
                Map<String, dynamic>.from(chart))
            : null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(
                  horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: palette.secondary.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '✓ ${ev['tool_name']}',
                style: TextStyle(
                  fontSize: 11.5,
                  color: palette.mutedForeground,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (spec != null)
              LedgerCard(
                ledgerLines: false,
                margin: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (spec.title.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          spec.title,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14),
                        ),
                      ),
                    spec.build(context),
                  ],
                ),
              ),
          ],
        );
      case 'chart':
        final spec = ChatChartSpec.tryParse(
            Map<String, dynamic>.from(ev['chart'] as Map));
        if (spec == null) return const SizedBox.shrink();
        return LedgerCard(
          ledgerLines: false,
          margin: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (spec.title.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(spec.title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 14)),
                ),
              spec.build(context),
            ],
          ),
        );
      case 'image':
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border:
                Border.all(color: palette.border.withValues(alpha: 0.8)),
          ),
          child: Image.network(
            // Generated illustrations are public MinIO URLs (absolute);
            // relative paths still resolve against the API origin.
            (ev['image_url'] as String? ?? '').startsWith('http')
                ? ev['image_url'] as String
                : '${context.read<AppState>().api.baseUrl}${ev['image_url']}',
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
            loadingBuilder: (_, child, progress) => progress == null
                ? child
                : const Padding(
                    padding: EdgeInsets.all(20),
                    child: CircularProgressIndicator(),
                  ),
          ),
        );
      case 'report':
        return LedgerCard(
          ledgerLines: false,
          margin: const EdgeInsets.only(bottom: 8),
          onTap: () async {
            // Downloads need the Bearer token — fetch bytes through the
            // client and hand off to the share sheet instead of launching
            // the raw URL (which would 401 in an external browser).
            final path = ev['download_url'] as String?;
            if (path == null) return;
            final messenger = ScaffoldMessenger.of(context);
            try {
              final bytes = await context
                  .read<AppState>()
                  .api
                  .downloadBytes(path);
              if (!context.mounted) return;
              await SharePlus.instance.share(
                ShareParams(
                  files: [
                    XFile.fromData(
                      Uint8List.fromList(bytes),
                      name: ev['filename'] as String? ?? 'rapor.docx',
                    ),
                  ],
                  subject: ev['title'] as String? ?? 'Rapor',
                ),
              );
            } on ApiError catch (e) {
              messenger.showSnackBar(
                  SnackBar(content: Text(e.detail)));
            }
          },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.description_outlined,
                  color: palette.primary),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '${ev['title'] ?? 'Rapor'} — indir',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: palette.primary,
                  ),
                ),
              ),
            ],
          ),
        );
      case 'approval_required':
        final resolved = ev['resolved'] as String?;
        return LedgerCard(
          color: palette.accent.withValues(alpha: 0.12),
          margin: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.gavel_rounded,
                      size: 18, color: palette.accentForeground),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      ev['action_label'] as String? ??
                          'Onay gerekiyor',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                ev['summary'] as String? ?? '',
                style: const TextStyle(fontSize: 13),
              ),
              if (ev['details'] is List)
                for (final d in ev['details'] as List)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text('• $d',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: palette.mutedForeground,
                        )),
                  ),
              const SizedBox(height: 10),
              if (resolved == null)
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _approve(ev, true),
                        icon: const Icon(Icons.check, size: 18),
                        label: const Text('Onayla'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _approve(ev, false),
                        icon: const Icon(Icons.close, size: 18),
                        label: const Text('Reddet'),
                      ),
                    ),
                  ],
                )
              else
                StatusChip(
                  resolved == 'approved' ? 'Onaylandı' : 'Reddedildi',
                  severity:
                      resolved == 'approved' ? 'safe' : 'critical',
                ),
            ],
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class _ChatWelcome extends StatelessWidget {
  const _ChatWelcome({required this.onSuggestion, required this.isKid});

  final ValueChanged<String> onSuggestion;
  final bool isKid;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final suggestions = isKid
        ? const [
            'Bu hafta param yetecek mi?',
            'Hedefime ne kadar kaldı?',
            'Para biriktirmenin kolay yolu ne?',
          ]
        : const [
            'Bu ay en çok nereye harcadım?',
            'Bütçem nasıl görünüyor?',
            'Bu ay ne kadar biriktirebilirim?',
            'Aboneliklerimi listele',
          ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SizedBox(height: 30),
        LedgerCard(
          binderHoles: true,
          child: Column(
            children: [
              const Text('🐷', style: TextStyle(fontSize: 40)),
              const SizedBox(height: 8),
              Text(
                isKid
                    ? 'Merhaba! Ben senin para koçunum.'
                    : 'Merhaba! Ben Cüzdan Koçun.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                isKid
                    ? 'Paran, hedefin ya da dersler hakkında sorabilirsin.'
                    : 'Harcamaların, zarfların, hedeflerin hakkında konuşalım. '
                        'Fiş fotoğrafı da ekleyebilirsin.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: palette.mutedForeground,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in suggestions)
              ActionChip(
                label: Text(s),
                onPressed: () => onSuggestion(s),
              ),
          ],
        ),
      ],
    );
  }
}
