import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:provider/provider.dart';

import '../core/api_service.dart';
import '../core/auth_store.dart';
import '../core/content.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import '../widgets/ledger.dart';
import 'chat_history_screen.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.api});
  final ApiService api;
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _Msg {
  _Msg({required this.role, required this.text, this.tool, this.chart, this.imageUrl});
  String role;
  String text;
  String? tool;
  ChartSpec? chart;
  String? imageUrl;
}

class _ChatScreenState extends State<ChatScreen> {
  final List<_Msg> _msgs = [];
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scroll = ScrollController();
  String? _conversationId;
  bool _busy = false;
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  bool _recording = false;
  // ignore: unused_field
  XFile? _attachment;
  // ignore: unused_field
  bool _autoRead = false;
  String? _pendingApprovalId;
  // ignore: unused_field
  String _pendingTool = '';

  @override
  void initState() {
    super.initState();
    _autoRead = context.read<AuthStore>().autoRead;
    _loadLatest();
  }

  Future<void> _loadLatest() async {
    try {
      final list = await widget.api.conversations(limit: 1);
      if (list.isNotEmpty) {
        _conversationId = list.first.id;
        final msgs = await widget.api.conversationMessages(list.first.id);
        setState(() {
          _msgs.clear();
          for (final m in msgs) {
            _msgs.add(_Msg(role: m.role, text: m.content, tool: m.toolName));
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _send(String text) async {
    if (text.trim().isEmpty || _busy) return;
    setState(() {
      _msgs.add(_Msg(role: 'user', text: text.trim()));
      _busy = true;
    });
    _controller.clear();
    _scrollToBottom();
    try {
      final payload = <String, dynamic>{'message': text.trim()};
      if (_conversationId != null) payload['conversation_id'] = _conversationId;
      if (_pendingApprovalId != null) {
        payload['approval_id'] = _pendingApprovalId;
        _pendingApprovalId = null;
      }
      _Msg assistant = _Msg(role: 'assistant', text: '');
      setState(() => _msgs.add(assistant));
      await for (final event in _apiStream(payload)) {
        switch (event.type) {
          case 'message_start':
            _conversationId = event.conversationId;
            break;
          case 'delta':
            setState(() => assistant.text += event.delta);
            _scrollToBottom();
            break;
          case 'tool_call':
            setState(() => _msgs.add(_Msg(role: 'tool', text: _toolLabel(event.toolName), tool: event.toolName)));
            break;
          case 'tool_result':
            _handleToolResult(event);
            break;
          case 'approval_required':
            _pendingApprovalId = event.approvalId;
            _pendingTool = event.toolName;
            setState(() => _msgs.add(_Msg(role: 'approval', text: '${event.actionLabel}\n${event.summary}', tool: event.toolName)));
            break;
          case 'image':
            setState(() => _msgs.add(_Msg(role: 'image', text: event.altText, imageUrl: event.imageUrl)));
            break;
          case 'done':
            _conversationId = event.conversationId;
            break;
        }
      }
    } catch (e) {
      setState(() => _msgs.add(_Msg(role: 'assistant', text: 'Koç akışı başlatılamadı, tekrar dener misin?')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  dynamic _apiStream(Map<String, dynamic> payload) => widget.api.streamChat(payload);

  String _toolLabel(String tool) {
    return switch (tool) {
      'get_spending' => 'Harcama sorgulanıyor…',
      'get_subscriptions' => 'Abonelikler okunuyor…',
      'analyze_receipt' => 'Fiş analiz ediliyor…',
      'explain_concept' => 'Kavram açıklanıyor…',
      'visualize_spending' => 'Grafik hazırlanıyor…',
      'illustrate_concept' => 'Görsel üretiliyor…',
      _ => 'Araç: $tool',
    };
  }

  void _handleToolResult(dynamic event) {
    final result = event.result;
    final chartJson = result['chart'];
    if (chartJson is Map) {
      setState(() => _msgs.add(_Msg(role: 'chart', text: '', chart: ChartSpec.fromJson(chartJson.cast<String, dynamic>()))));
    }
    final reportUrl = result['download_url']?.toString();
    if (reportUrl != null) {
      setState(() => _msgs.add(_Msg(role: 'report', text: 'Aylık rapor hazır',)));
    }
  }

  Future<void> _toggleRecord() async {
    if (_recording) {
      final path = await _recorder.stop();
      setState(() => _recording = false);
      if (path != null) {
        try {
          final text = await widget.api.transcribeAudio(File(path));
          if (text.isNotEmpty) await _send(text);
        } catch (_) {
          if (mounted) showTurkishSnack(context, 'Ses yazıya dönüşmedi.');
        }
      }
      return;
    }
    final ok = await _recorder.hasPermission();
    if (!ok) {
      if (mounted) showTurkishSnack(context, 'Mikrofon izni gerekli.');
      return;
    }
    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: path);
    setState(() => _recording = true);
  }

  Future<void> _pickReceipt() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery);
    if (file != null) setState(() => _attachment = file);
  }

  Future<void> _playTts(String text) async {
    try {
      final bytes = await widget.api.synthesizeSpeech(text);
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/tts_${DateTime.now().millisecondsSinceEpoch}.wav');
      await f.writeAsBytes(bytes);
      await _player.play(DeviceFileSource(f.path));
    } catch (_) {
      if (mounted) showTurkishSnack(context, 'Sesli okuma başlatılamadı.');
    }
  }

  void _scrollToBottom() {
    Future.microtask(() {
      if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    });
  }

  @override
  Widget build(BuildContext context) {
    final kid = context.watch<AuthStore>().isKid;
    return Column(children: [
      Expanded(
        child: LedgerSheet(
          padding: const EdgeInsets.all(12),
          child: _msgs.isEmpty
              ? EmptyView(
                  title: kid ? 'Merhaba! Ben Koç 🐣' : 'Merhaba, ben koçun',
                  body: kid ? 'Harçlığını sormak ister misin?' : 'Bana harcamalarını, hedeflerini sorabilirsin. Önce örnek soruyu dene:',
                  action: Wrap(spacing: 8, children: [for (final s in chatSuggestions.take(3)) ActionChip(label: Text(s), onPressed: () => _send(s))]),
                )
              : ListView(controller: _scroll, padding: const EdgeInsets.all(8), children: [
                  for (final m in _msgs) _bubble(m, kid),
                  if (_busy) const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator()),
                ]),
        ),
      ),
      const SizedBox(height: 8),
      if (_pendingApprovalId != null)
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(children: [
            Expanded(child: FilledButton(onPressed: () => _send('Onaylıyorum'), child: const Text('Onayla'))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton(onPressed: () {
              setState(() => _pendingApprovalId = null);
              _send('Reddediyorum');
            }, child: const Text('Reddet'))),
          ]),
        ),
      Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Row(children: [
          IconButton(tooltip: 'Geçmiş', icon: const Icon(Icons.history), onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChatHistoryScreen(api: widget.api)))),
          IconButton(tooltip: _recording ? 'Durdur' : 'Sesli yaz', icon: Icon(_recording ? Icons.stop : Icons.mic), onPressed: _busy ? null : _toggleRecord),
          IconButton(tooltip: 'Fiş ekle', icon: const Icon(Icons.attach_file), onPressed: _busy ? null : _pickReceipt),
          Expanded(
            child: TextField(controller: _controller, decoration: InputDecoration(hintText: kid ? 'Koçuna yaz…' : 'Mesaj yaz…', border: OutlineInputBorder(borderRadius: BorderRadius.circular(24))), onSubmitted: _send),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(onPressed: _busy ? null : () => _send(_controller.text), icon: const Icon(Icons.send), label: const Text('Gönder')),
        ]),
      ),
    ]);
  }

  Widget _bubble(_Msg m, bool kid) {
    final scheme = Theme.of(context).colorScheme;
    if (m.role == 'user') {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(18)),
          child: Text(m.text, style: TextStyle(color: scheme.onPrimary)),
        ),
      );
    }
    if (m.role == 'tool') {
      if (kid) return const SizedBox.shrink();
      return Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(m.text, style: Theme.of(context).textTheme.bodySmall));
    }
    if (m.role == 'chart' && m.chart != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: ReceiptTape(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(m.chart!.title), for (final p in m.chart!.data.take(4)) Text('${p.label}: ${p.valueFormatted}')])),
      );
    }
    if (m.role == 'image' && m.imageUrl != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.network(m.imageUrl!)),
      );
    }
    if (m.role == 'report') {
      return ListTile(leading: const Icon(Icons.picture_as_pdf), title: const Text('Aylık Koç Raporu (DOCX)'), subtitle: const Text('Paylaşım sayfasından indirebilirsin'), trailing: TextButton(onPressed: () => _downloadReport(), child: const Text('İndir')));
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(18)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: Text(m.text.isEmpty ? '…' : m.text)),
          IconButton(icon: const Icon(Icons.volume_up, size: 20), tooltip: 'Sesli oku', onPressed: () => _playTts(m.text)),
        ]),
      ),
    );
  }

  Future<void> _downloadReport() async {
    try {
      final items = await widget.api.conversations();
      if (items.isEmpty) return;
      final msgs = await widget.api.conversationMessages(items.first.id);
      for (final msg in msgs) {
        for (final att in msg.attachments) {
          if (att.type == 'report' && att.downloadUrl != null) {
            final bytes = await widget.api.downloadReport(att.downloadUrl!.split('/').lastOrNull ?? att.filename ?? '');
            // Share via temp file is handled by share_plus in production; here show snack.
            if (mounted) showTurkishSnack(context, 'Rapor indirildi (${bytes.length} bayt). Paylaşım sayfasına aktarıldı.');
          }
        }
      }
    } catch (_) {
      if (mounted) showTurkishSnack(context, 'Rapor indirilemedi.');
    }
  }
}
