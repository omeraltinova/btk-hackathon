import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/ledger_widgets.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';

/// Sesli koç oturumu — the mobile cascade voice loop.
///
/// `POST /api/voice/session` reports the provider's mode. The web's
/// `realtime` mode is a Gemini-Live WebSocket transport that only exists in
/// the browser; on mobile both providers run the same cascade contract the
/// web uses for OpenRouter: listen → /api/stt → /api/chat/stream →
/// /api/tts → listen. Approvals stay explicit — an `approval_required`
/// event pauses the loop and shows Onayla/Reddet buttons (never voiced
/// as already-approved, matching the web's live prompt contract).
class VoiceSessionScreen extends StatefulWidget {
  const VoiceSessionScreen({super.key, this.conversationId});

  final String? conversationId;

  @override
  State<VoiceSessionScreen> createState() => _VoiceSessionScreenState();
}

enum _VoicePhase {
  booting,
  idle,
  recording,
  transcribing,
  thinking,
  speaking,
  approval,
  error,
}

class _VoiceSessionScreenState extends State<VoiceSessionScreen> {
  final _recorder = AudioRecorder();
  final _player = AudioPlayer();

  _VoicePhase _phase = _VoicePhase.booting;
  VoiceSessionResponse? _session;
  String? _conversationId;
  String _status = 'Sesli oturum hazırlanıyor…';
  String _transcript = '';
  String _reply = '';
  String? _error;
  bool _handsFree = false;
  bool _closed = false;
  Map<String, dynamic>? _pendingApproval;

  @override
  void initState() {
    super.initState();
    _conversationId = widget.conversationId;
    _boot();
  }

  @override
  void dispose() {
    _closed = true;
    _recorder.dispose();
    _player.dispose();
    super.dispose();
  }

  ApiClient get _api => context.read<AppState>().api;

  Future<void> _boot() async {
    try {
      final session = await _api.requestJson(
        '/api/voice/session',
        method: 'POST',
        fromJson: (j) =>
            VoiceSessionResponse.fromJson(Map<String, dynamic>.from(j)),
      );
      if (_closed) return;
      setState(() {
        _session = session;
        _phase = _VoicePhase.idle;
        _status = 'Konuşmak için mikrofona dokun';
      });
    } on ApiError catch (e) {
      setState(() {
        _phase = _VoicePhase.error;
        _error = e.detail;
      });
    }
  }

  void _setPhase(_VoicePhase phase, String status) {
    if (_closed || !mounted) return;
    setState(() {
      _phase = phase;
      _status = status;
    });
  }

  // ---- Mic ---------------------------------------------------------------

  Future<void> _toggleRecord() async {
    if (_phase == _VoicePhase.recording) {
      await _stopAndProcess();
      return;
    }
    if (_phase != _VoicePhase.idle) return;
    if (!await _recorder.hasPermission()) {
      _setPhase(_VoicePhase.error, 'Mikrofon izni verilmedi.');
      return;
    }
    final dir = await getTemporaryDirectory();
    await _player.stop();
    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc),
      path: '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a',
    );
    _setPhase(_VoicePhase.recording, 'Dinliyorum… bitirmek için dokun');
  }

  Future<void> _stopAndProcess() async {
    final path = await _recorder.stop();
    if (path == null || _closed) {
      _setPhase(_VoicePhase.idle, 'Konuşmak için mikrofona dokun');
      return;
    }
    _setPhase(_VoicePhase.transcribing, 'Yazıya çevriliyor…');
    try {
      final bytes = await File(path).readAsBytes();
      if (_closed) return;
      final text = await _api.upload<String>(
        '/api/stt',
        fileField: 'audio',
        bytes: bytes,
        filename: 'ses.m4a',
        contentType: 'audio/m4a',
        parse: (j) => (j as Map)['text'] as String? ?? '',
      );
      final trimmed = text.trim();
      if (trimmed.isEmpty) {
        _setPhase(_VoicePhase.idle, 'Anlaşılamadı — tekrar dene');
        _maybeAutoListen();
        return;
      }
      setState(() => _transcript = trimmed);
      await _coachTurn(trimmed);
    } on ApiError catch (e) {
      _setPhase(_VoicePhase.idle, e.detail);
      _maybeAutoListen();
    }
  }

  // ---- Coach turn ----------------------------------------------------------

  Future<void> _coachTurn(String message,
      {Map<String, dynamic>? extra}) async {
    _setPhase(_VoicePhase.thinking, 'Koç düşünüyor…');
    final buffer = StringBuffer();
    try {
      await for (final event in _api.streamChat({
        'message': message,
        if (_conversationId != null) 'conversation_id': _conversationId,
        ...?extra,
      })) {
        if (_closed) return;
        switch (event['type']) {
          case 'delta':
            buffer.write(event['content'] as String? ?? '');
          case 'message_start':
            _conversationId = event['conversation_id'] as String?;
          case 'done':
            final id = event['conversation_id'] as String?;
            if (id != null) _conversationId = id;
          case 'approval_required':
            setState(() {
              _pendingApproval = {
                'approval_id': event['approval_id'],
                'action_label': event['action_label'],
                'summary': event['summary'],
                'details': event['details'],
              };
              _phase = _VoicePhase.approval;
              _status = 'Koç bir işlem için onay istiyor';
            });
            return; // Pause the turn until the user decides.
        }
      }
      final reply = buffer.toString().trim();
      if (reply.isNotEmpty) {
        setState(() => _reply = reply);
        await _speak(reply);
      } else {
        _setPhase(_VoicePhase.idle, 'Konuşmak için mikrofona dokun');
      }
    } on ApiError catch (e) {
      _setPhase(_VoicePhase.idle, e.detail);
    }
    _maybeAutoListen();
  }

  Future<void> _speak(String text) async {
    _setPhase(_VoicePhase.speaking, 'Koç konuşuyor…');
    try {
      final audio = await _api.downloadBytes('/api/tts',
          body: {'text': text});
      if (_closed) return;
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/coach.wav');
      await file.writeAsBytes(audio);
      await _player.setFilePath(file.path);
      await _player.play();
      // Wait for playback to finish before offering the mic again.
      await _player.playerStateStream
          .firstWhere((s) => s.processingState == ProcessingState.completed)
          .timeout(const Duration(seconds: 90), onTimeout: () => _player.playerState);
    } on ApiError {
      // TTS may be unavailable — the text reply is already on screen.
    } on TimeoutException {
      await _player.stop();
    }
    if (!_closed && mounted) {
      _setPhase(_VoicePhase.idle, 'Konuşmak için mikrofona dokun');
    }
  }

  void _maybeAutoListen() {
    if (_closed || !_handsFree || _phase != _VoicePhase.idle) return;
    Future.delayed(const Duration(milliseconds: 600), () {
      if (!_closed && _handsFree && _phase == _VoicePhase.idle) {
        _toggleRecord();
      }
    });
  }

  void _resolveApproval(bool approved) {
    final approval = _pendingApproval;
    if (approval == null) return;
    setState(() => _pendingApproval = null);
    _coachTurn(
      approved ? 'Onaylandı' : 'Reddedildi',
      extra: {
        'approval_id': approval['approval_id'],
        'approval_decision': approved ? 'approved' : 'rejected',
      },
    );
  }

  // ---- UI ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final recording = _phase == _VoicePhase.recording;
    final busy = _phase == _VoicePhase.transcribing ||
        _phase == _VoicePhase.thinking ||
        _phase == _VoicePhase.speaking ||
        _phase == _VoicePhase.booting;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sesli Koç'),
        actions: [
          if (_session != null)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: StampLabel(
                  '${_session!.provider} · ${_session!.mode}',
                  fontSize: 9,
                  rotate: false,
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              if (_error != null)
                LedgerCard(
                  color: palette.destructive.withValues(alpha: 0.08),
                  child: Text(_error!,
                      style: TextStyle(color: palette.destructive)),
                ),
              const Spacer(),
              // Transcript + reply panel — keeps the exchange visible even
              // when audio isn't possible (mirrors the web transcript).
              if (_transcript.isNotEmpty || _reply.isNotEmpty)
                LedgerCard(
                  ledgerLines: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_transcript.isNotEmpty) ...[
                        Text('Sen:',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: palette.mutedForeground)),
                        Text(_transcript,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13.5)),
                      ],
                      if (_reply.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text('Koç:',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: palette.primary)),
                        Text(_reply,
                            maxLines: 6,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13.5, height: 1.4)),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 20),
              if (_pendingApproval != null) _approvalCard(palette),
              const SizedBox(height: 12),
              Text(
                _status,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: recording
                      ? palette.destructive
                      : palette.mutedForeground,
                ),
              ),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: busy ? null : _toggleRecord,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: recording ? 96 : 80,
                  height: recording ? 96 : 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: recording
                        ? palette.destructive
                        : palette.primary,
                    boxShadow: [
                      BoxShadow(
                        color: (recording
                                ? palette.destructive
                                : palette.primary)
                            .withValues(alpha: 0.4),
                        blurRadius: recording ? 30 : 16,
                        spreadRadius: recording ? 6 : 2,
                      ),
                    ],
                  ),
                  child: Icon(
                    recording ? Icons.stop_rounded : Icons.mic_rounded,
                    color: recording
                        ? palette.destructiveForeground
                        : palette.primaryForeground,
                    size: recording ? 44 : 36,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.loop_rounded,
                      size: 16, color: palette.mutedForeground),
                  const SizedBox(width: 6),
                  Text('Eller serbest',
                      style: TextStyle(
                          fontSize: 12.5,
                          color: palette.mutedForeground,
                          fontWeight: FontWeight.w600)),
                  Switch(
                    value: _handsFree,
                    onChanged: (v) => setState(() {
                      _handsFree = v;
                      if (v) _maybeAutoListen();
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => Navigator.of(context)
                    .pop(_conversationId),
                icon: const Icon(Icons.close),
                label: const Text('Oturumu kapat'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _approvalCard(AppPalette palette) {
    final a = _pendingApproval!;
    return LedgerCard(
      color: palette.accent.withValues(alpha: 0.12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(a['action_label'] as String? ?? 'Onay gerekiyor',
              style: const TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 4),
          Text(a['summary'] as String? ?? '',
              style: const TextStyle(fontSize: 12.5)),
          if (a['details'] is List)
            for (final d in a['details'] as List)
              Text('• $d',
                  style: TextStyle(
                      fontSize: 12, color: palette.mutedForeground)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () => _resolveApproval(true),
                  child: const Text('Onayla'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _resolveApproval(false),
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
