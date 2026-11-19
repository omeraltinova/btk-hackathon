/// Voice panel — the cascade voice conversation state machine (mobile
/// counterpart of the web's cascade flow in ChatStream.tsx. Used when the
/// provider selects cascade mode or a realtime session cannot be maintained.
///
/// VAD: while listening, recorder amplitude (dBFS) is polled; speech starts
/// when the level passes an adaptive threshold (baseline + 12 dB, floor
/// -45 dBFS); after ≥550 ms of speech, 950 ms of silence ends the turn.
/// The turn wave is: thinking → sendTurn → synthesizing → speak → speaking →
/// resume listening after 420 ms.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../shared/widgets.dart';
import 'stt_service.dart';
import 'tts_player.dart';

enum VoicePanelStatus {
  connecting,
  listening,
  recording,
  thinking,
  synthesizing,
  speaking,
  paused,
  idle,
}

enum _ResumeReason { turnDone, approvalCleared, recovery, responseStopped }

class VoicePanel extends StatefulWidget {
  /// Sends one chat turn; returns ok + the assistant text.
  final Future<({bool ok, String assistantText})> Function(String message)
  sendTurn;

  /// Speaks the text and completes when playback finishes.
  final Future<void> Function(String text) speak;

  /// Opens the microphone (permission + recorder start via the shared
  /// [sttService]); returns whether the mic actually started.
  final Future<bool> Function() startListening;

  /// Optional hook: stop TTS + abort the in-flight chat stream ("Yanıtı
  /// durdur" and panel close).
  final void Function()? onStopEverything;

  final VoidCallback onClose;
  final bool approvalPending;

  /// Recorder and clock can be substituted to exercise the voice loop.
  final SttService? recorder;
  final DateTime Function()? clock;

  /// Provider STT: bytes → transcript. Falls back internally to on-device
  /// recognition when this throws or yields empty text.
  final Future<String> Function(
    Uint8List bytes,
    String filename,
    String contentType,
  )
  transcribe;

  const VoicePanel({
    super.key,
    required this.sendTurn,
    required this.speak,
    required this.startListening,
    this.onStopEverything,
    required this.onClose,
    required this.approvalPending,
    required this.transcribe,
    this.recorder,
    this.clock,
  });

  @override
  State<VoicePanel> createState() => _VoicePanelState();
}

class _VoicePanelState extends State<VoicePanel> {
  VoicePanelStatus _status = VoicePanelStatus.connecting;
  bool _userPaused = false;
  bool _turnInFlight = false;
  bool _starting = false;
  bool _disposed = false;
  int _generation = 0;

  StreamSubscription<double>? _amplitudeSub;
  SttService get _recorder => widget.recorder ?? sttService;

  // VAD state.
  double _noiseBaseline = -60;
  int _speechFrames = 0;
  bool _speechStarted = false;
  DateTime? _speechStartAt;
  DateTime? _lastSpeechAt;

  @override
  void initState() {
    super.initState();
    ttsPlayer.isPlaying.addListener(_onTtsPlaying);
    unawaited(_beginListening());
  }

  @override
  void didUpdateWidget(VoicePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.approvalPending && widget.approvalPending) {
      // Approval receipt arrived — pause the mic, show idle.
      _pauseForApproval();
    } else if (oldWidget.approvalPending && !widget.approvalPending) {
      _scheduleResume(reason: _ResumeReason.approvalCleared);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    ttsPlayer.isPlaying.removeListener(_onTtsPlaying);
    _amplitudeSub?.cancel();
    unawaited(_recorder.cancelRecording());
    super.dispose();
  }

  void _onTtsPlaying() {
    if (_disposed || !mounted) return;
    if (ttsPlayer.isPlaying.value && _status == VoicePanelStatus.synthesizing) {
      setState(() => _status = VoicePanelStatus.speaking);
    }
  }

  /// Status copy — exact strings from the web cascade panel.
  (String, String) _statusCopy() {
    if (widget.approvalPending && !_turnInFlight) {
      return (
        'Onayını bekliyorum',
        'Devam etmek için işlem kartındaki seçimini yapabilirsin.',
      );
    }
    switch (_status) {
      case VoicePanelStatus.recording:
        return (
          'Seni dinliyorum',
          'Cümleni bitirdiğinde otomatik göndereceğim; tekrar tuşa basmana gerek yok.',
        );
      case VoicePanelStatus.thinking:
        return (
          'Koç cevabı hazırlıyor',
          'Ses metne çevrildi, mevcut sohbet koçu yanıtı hazırlıyor.',
        );
      case VoicePanelStatus.synthesizing:
        return (
          'Yanıt sese çevriliyor',
          'Koçun cevabı hazır; şimdi sesli yanıt hazırlanıyor.',
        );
      case VoicePanelStatus.speaking:
        return (
          'Yanıt sesli okunuyor',
          'Yanıt bitince mikrofon yeniden dinlemeye dönecek.',
        );
      case VoicePanelStatus.paused:
        return (
          'Mikrofon kapalı',
          'Mikrofon kapalı. Hazır olduğunda tekrar açıp konuşmaya devam edebilirsin.',
        );
      case VoicePanelStatus.connecting:
        return ('Mikrofon hazırlanıyor', _idleDescription);
      default:
        return ('Konuşmaya başlayabilirsin', _idleDescription);
    }
  }

  static const _idleDescription =
      'Bu panel açıkken konuşmayı algılar, bırakınca gönderir ve yanıtı sesli okur.';

  // ---- State machine -------------------------------------------------------

  Future<void> _beginListening() async {
    if (_disposed ||
        _starting ||
        _turnInFlight ||
        _userPaused ||
        widget.approvalPending) {
      return;
    }
    _starting = true;
    _cancelAmplitude();
    _generation++;
    final generation = _generation;
    setState(() => _status = VoicePanelStatus.connecting);

    var started = false;
    try {
      started = await widget.startListening();
    } catch (_) {
      started = false;
    }
    _starting = false;
    if (_disposed || !mounted || generation != _generation) {
      if (started) await _recorder.cancelRecording();
      if (!_disposed &&
          mounted &&
          !_userPaused &&
          !widget.approvalPending &&
          !_turnInFlight) {
        unawaited(_beginListening());
      }
      return;
    }
    if (!started) {
      setState(() {
        _userPaused = true;
        _status = VoicePanelStatus.paused;
      });
      if (mounted) showAppToast(context, SttService.micStartError);
      return;
    }
    setState(() => _status = VoicePanelStatus.listening);
    _startVad(generation);
  }

  void _startVad(int generation) {
    _cancelAmplitude();
    _noiseBaseline = -60;
    _speechFrames = 0;
    _speechStarted = false;
    _speechStartAt = null;
    _lastSpeechAt = null;

    _amplitudeSub = _recorder.amplitudeStream.listen(
      (dbfs) {
        if (_disposed || generation != _generation) return;
        _handleAmplitude(dbfs);
      },
      onError: (Object _) => _handleRecorderCut(generation),
      cancelOnError: false,
    );
  }

  void _handleAmplitude(double dbfs) {
    // Adaptive threshold: baseline + 12 dB, never more sensitive than -45.
    final threshold = (_noiseBaseline + 12).clamp(-45.0, -1.0);
    final hasSpeech = dbfs >= threshold;
    final now = widget.clock?.call() ?? DateTime.now();

    if (!_speechStarted) {
      if (hasSpeech) {
        _speechFrames++;
        // Two consecutive voiced samples (~200 ms) avoid clicks triggering.
        if (_speechFrames >= 2) {
          _speechStarted = true;
          _speechStartAt = now;
          _lastSpeechAt = now;
          if (mounted) {
            setState(() => _status = VoicePanelStatus.recording);
          }
        }
      } else {
        _speechFrames = 0;
        // Adapt the noise baseline while silent.
        _noiseBaseline = _noiseBaseline + (dbfs - _noiseBaseline) * 0.04;
        if (_status != VoicePanelStatus.listening && mounted) {
          setState(() => _status = VoicePanelStatus.listening);
        }
      }
      return;
    }

    if (hasSpeech) {
      _lastSpeechAt = now;
      return;
    }

    final lastSpeech = _lastSpeechAt ?? now;
    final speechStart = _speechStartAt ?? now;
    final silenceMs = now.difference(lastSpeech).inMilliseconds;
    final speechMs = now.difference(speechStart).inMilliseconds;
    if (silenceMs >= 950 && speechMs >= 550) {
      _finishTurn();
    }
  }

  void _handleRecorderCut(int generation) {
    if (_disposed) return;
    _cancelAmplitude();
    unawaited(_recorder.cancelRecording());
    if (mounted) {
      showAppToast(context, 'Ses kaydı kesildi, yeniden dinlemeye geçiyorum.');
    }
    if (_status == VoicePanelStatus.recording ||
        _status == VoicePanelStatus.listening) {
      setState(() => _status = VoicePanelStatus.connecting);
      _scheduleResume(reason: _ResumeReason.recovery, delayMs: 900);
    }
  }

  Future<void> _finishTurn() async {
    if (_disposed || _turnInFlight) return;
    _turnInFlight = true;
    _cancelAmplitude();
    final generation = _generation;

    setState(() => _status = VoicePanelStatus.thinking);

    final recording = await _recorder.stopRecording();
    if (_disposed || generation != _generation) return;
    if (recording == null || recording.bytes.length < 4000) {
      // Too short to contain speech — just listen again (web parity).
      _turnInFlight = false;
      await _beginListening();
      return;
    }

    var transcript = '';
    try {
      transcript = (await widget.transcribe(
        recording.bytes,
        recording.filename,
        recording.contentType,
      )).trim();
    } catch (_) {
      // Try device recognition below.
    }
    if (_disposed || generation != _generation) return;
    if (transcript.isEmpty) {
      try {
        transcript = (await _recorder.recognizeOnDevice())?.trim() ?? '';
      } catch (_) {
        transcript = '';
      }
    }
    if (_disposed || generation != _generation) return;

    if (transcript.isEmpty) {
      if (mounted) {
        showAppToast(context, 'Ses alınamadı, tekrar dener misin?');
      }
      _turnInFlight = false;
      await _beginListening();
      return;
    }

    if (mounted) setState(() => _status = VoicePanelStatus.thinking);
    final result = await widget.sendTurn(transcript);
    if (_disposed || generation != _generation) return;

    if (result.ok && result.assistantText.trim().isNotEmpty) {
      if (mounted) setState(() => _status = VoicePanelStatus.synthesizing);
      try {
        await widget.speak(result.assistantText);
      } catch (_) {
        if (mounted) {
          showAppToast(context, 'Sesli yanıt başlatılamadı.');
        }
      }
    }

    if (_disposed || generation != _generation) return;
    _turnInFlight = false;
    if (mounted) {
      setState(
        () => _status = _userPaused
            ? VoicePanelStatus.paused
            : VoicePanelStatus.idle,
      );
    }
    _scheduleResume(reason: _ResumeReason.turnDone);
  }

  void _pauseForApproval() {
    if (_turnInFlight) return;
    _generation++;
    _cancelAmplitude();
    unawaited(_recorder.cancelRecording());
    if (mounted) setState(() => _status = VoicePanelStatus.idle);
  }

  void _scheduleResume({required _ResumeReason reason, int delayMs = 420}) {
    final generation = _generation;
    Future<void>(() async {
      await Future<void>.delayed(Duration(milliseconds: delayMs));
      if (_disposed || generation != _generation) return;
      if (_userPaused || widget.approvalPending || _turnInFlight) return;
      if (_status == VoicePanelStatus.thinking ||
          _status == VoicePanelStatus.synthesizing ||
          _status == VoicePanelStatus.speaking) {
        return;
      }
      await _beginListening();
    });
  }

  void _cancelAmplitude() {
    _amplitudeSub?.cancel();
    _amplitudeSub = null;
  }

  // ---- UI actions ----------------------------------------------------------

  void _toggleMic() {
    if (_userPaused) {
      setState(() => _userPaused = false);
      if (!_turnInFlight) unawaited(_beginListening());
      return;
    }
    _userPaused = true;
    if (!_turnInFlight) {
      _generation++;
      _cancelAmplitude();
      unawaited(_recorder.cancelRecording());
    }
    setState(() {
      if (!_turnInFlight) _status = VoicePanelStatus.paused;
    });
  }

  void _stopVoiceResponse() {
    widget.onStopEverything?.call();
    _generation++;
    _turnInFlight = false;
    if (_status == VoicePanelStatus.thinking ||
        _status == VoicePanelStatus.synthesizing ||
        _status == VoicePanelStatus.speaking) {
      setState(
        () => _status = _userPaused
            ? VoicePanelStatus.paused
            : VoicePanelStatus.connecting,
      );
    }
    _scheduleResume(reason: _ResumeReason.responseStopped);
  }

  void _close() {
    widget.onStopEverything?.call();
    widget.onClose();
  }

  // ---- Build ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (title, description) = _statusCopy();
    final micActive =
        _status == VoicePanelStatus.listening ||
        _status == VoicePanelStatus.recording;
    final canStopResponse =
        _status == VoicePanelStatus.thinking ||
        _status == VoicePanelStatus.synthesizing ||
        _status == VoicePanelStatus.speaking;
    final busyConnecting =
        _status == VoicePanelStatus.connecting && !_userPaused;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.25)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: busyConnecting
                    ? Padding(
                        padding: const EdgeInsets.all(9),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: scheme.primary,
                        ),
                      )
                    : Icon(
                        Icons.headphones_rounded,
                        size: 17,
                        color: scheme.primary,
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                        color: scheme.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Sesli koç oturumunu kapat',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close_rounded, size: 20),
                onPressed: _close,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _toggleMic,
                  icon: Icon(
                    _userPaused ? Icons.mic_rounded : Icons.mic_off_rounded,
                    size: 17,
                  ),
                  label: Text(_userPaused ? 'Mikrofonu aç' : 'Mikrofonu kapat'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: canStopResponse ? _stopVoiceResponse : null,
                  icon: const Icon(Icons.stop_rounded, size: 17),
                  label: const Text('Yanıtı durdur'),
                ),
              ),
            ],
          ),
          if (micActive)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Icon(
                    Icons.graphic_eq_rounded,
                    size: 14,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _status == VoicePanelStatus.recording
                        ? 'Kaydediliyor...'
                        : 'Mikrofon açık',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
