import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:cuzdan_kocu/core/network/api_error.dart';
import 'package:cuzdan_kocu/models/chat_models.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:cuzdan_kocu/state/chat_controller.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:web_socket_channel/web_socket_channel.dart';

enum VoiceChatMode { off, geminiLive, cascade }

enum VoiceChatStatus {
  idle,
  connecting,
  listening,
  recording,
  thinking,
  synthesizing,
  speaking,
}

enum VoicePauseReason { none, user, approval }

class VoiceState {
  const VoiceState({
    this.autoReadReplies = false,
    this.isListeningManual = false,
    this.isTranscribing = false,
    this.speakingMessageId,
    this.voiceChatMode = VoiceChatMode.off,
    this.voiceChatStatus = VoiceChatStatus.idle,
    this.pauseReason = VoicePauseReason.none,
    this.notice,
  });

  final bool autoReadReplies;
  final bool isListeningManual;
  final bool isTranscribing;
  final String? speakingMessageId;
  final VoiceChatMode voiceChatMode;
  final VoiceChatStatus voiceChatStatus;
  final VoicePauseReason pauseReason;
  final String? notice;

  bool get isVoiceChatActive => voiceChatMode != VoiceChatMode.off;

  String get statusTitle {
    if (voiceChatMode == VoiceChatMode.geminiLive) {
      return voiceChatStatus == VoiceChatStatus.connecting
          ? 'Canlı hat kuruluyor'
          : 'Canlı ses hattı açık';
    }
    return switch (voiceChatStatus) {
      VoiceChatStatus.recording => 'Seni dinliyorum',
      VoiceChatStatus.thinking => 'Koç cevabı hazırlıyor',
      VoiceChatStatus.synthesizing => 'Yanıt sese çevriliyor',
      VoiceChatStatus.speaking => 'Yanıt sesli okunuyor',
      VoiceChatStatus.connecting => 'Mikrofon hazırlanıyor',
      VoiceChatStatus.idle ||
      VoiceChatStatus.listening => 'Konuşmaya başlayabilirsin',
    };
  }

  String get statusDescription {
    if (voiceChatMode == VoiceChatMode.geminiLive) {
      return 'Gemini Live sadece ses hattı; finans cevabı yine güvenli koç akışından geliyor.';
    }
    if (pauseReason == VoicePauseReason.user) {
      return 'Mikrofon kapalı. Hazır olduğunda tekrar açıp konuşmaya devam edebilirsin.';
    }
    if (pauseReason == VoicePauseReason.approval) {
      return 'Onay kartını yanıtladığında sesli oturum kaldığı yerden devam eder.';
    }
    return switch (voiceChatStatus) {
      VoiceChatStatus.recording => 'Cümleni bitirdiğinde otomatik göndereceğim; tekrar tuşa basmana gerek yok.',
      VoiceChatStatus.thinking =>
        'Ses metne çevrildi, mevcut sohbet koçu yanıtı hazırlıyor.',
      VoiceChatStatus.synthesizing =>
        'Koçun cevabı hazır; şimdi sesli yanıt hazırlanıyor.',
      VoiceChatStatus.speaking =>
        'Yanıt bitince mikrofon yeniden dinlemeye dönecek.',
      _ => 'Bu panel açıkken konuşmayı algılar, bırakınca gönderir ve yanıtı sesli okur.',
    };
  }

  VoiceState copyWith({
    bool? autoReadReplies,
    bool? isListeningManual,
    bool? isTranscribing,
    String? speakingMessageId,
    bool clearSpeakingMessageId = false,
    VoiceChatMode? voiceChatMode,
    VoiceChatStatus? voiceChatStatus,
    VoicePauseReason? pauseReason,
    String? notice,
    bool clearNotice = false,
  }) {
    return VoiceState(
      autoReadReplies: autoReadReplies ?? this.autoReadReplies,
      isListeningManual: isListeningManual ?? this.isListeningManual,
      isTranscribing: isTranscribing ?? this.isTranscribing,
      speakingMessageId: clearSpeakingMessageId
          ? null
          : (speakingMessageId ?? this.speakingMessageId),
      voiceChatMode: voiceChatMode ?? this.voiceChatMode,
      voiceChatStatus: voiceChatStatus ?? this.voiceChatStatus,
      pauseReason: pauseReason ?? this.pauseReason,
      notice: clearNotice ? null : (notice ?? this.notice),
    );
  }
}

/// Complete voice coach engine implementing:
/// 1. Provider-backed `/api/tts` + memory WAV cache + `flutter_tts` (`tr-TR`) fallback.
/// 2. Provider-backed push-to-talk mic recording (16 kHz mono WAV -> `/api/stt`) + `speech_to_text` fallback.
/// 3. Hands-free Voice Chat:
///    - Gemini Live raw WebSocket (`BidiGenerateContentConstrained?access_token=...`)
///      with 16 kHz PCM16 mic stream, 24 kHz PCM16 playback, and `continue_coach_turn` tool delegation.
///    - OpenRouter / Fallback persistent Cascade VAD loop (`listen -> STT -> chat -> TTS -> listen`)
///      with silence detection, mic pause/resume, response interrupt, and approval-gate pause.
class VoiceNotifier extends Notifier<VoiceState> {
  static const String _geminiLiveWsUrl =
      'wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1alpha.GenerativeService.BidiGenerateContentConstrained';
  static const String _coachToolName = 'continue_coach_turn';
  static const int _liveInputSampleRate = 16000;
  static const int _liveOutputSampleRate = 24000;
  static const String _liveSystemPrompt = '''
Sen Cüzdan Koçu'nun gerçek zamanlı ses katmanısın.
- Her kullanıcı turunda önce continue_coach_turn aracını çağır.
- Kullanıcının söylediğini Türkçe, anlamı bozmadan "message" alanına yaz.
- Finansal veri, hesaplama, tavsiye, hedef, rapor veya uygulama durumu hakkında kendi başına cevap verme.
- Araçtan dönen "assistant_text" metnini doğal Türkçe ile seslendir; içerik ekleme, kapsam genişletme.
- Araç bir onay istediğini söylerse bunu açıkça aktar; işlemi onaylanmış gibi sunma.
- Kısa selamlaşmalar dahil tüm turları araç üzerinden geçir ki sohbet geçmişi korunabilsin.''';

  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  final FlutterTts _fallbackTts = FlutterTts();
  final stt.SpeechToText _fallbackStt = stt.SpeechToText();
  final Map<String, Uint8List> _ttsCache = <String, Uint8List>{};

  int _ttsSequence = 0;
  Completer<void>? _activePlaybackCompleter;
  StreamSubscription<void>? _playerCompleteSub;
  String? _currentRecordingPath;
  String _fallbackTranscript = '';

  // Cascade VAD loop state
  Timer? _vadTimer;
  double _noiseFloorDb = -52.0;
  int _speechFrames = 0;
  DateTime? _recordingStartedAt;
  DateTime? _lastSpeechAt;
  bool _cascadeRecordingActive = false;

  // Gemini Live WebSocket state
  WebSocketChannel? _liveChannel;
  StreamSubscription<dynamic>? _liveSocketSub;
  StreamSubscription<Uint8List>? _liveMicSub;
  final BytesBuilder _liveAudioOutBuffer = BytesBuilder(copy: false);
  Timer? _liveAudioFlushTimer;

  @override
  VoiceState build() {
    ref.onDispose(_disposeAll);
    final isKid = ref.watch(isKidModeProvider);
    return VoiceState(autoReadReplies: isKid);
  }

  void _disposeAll() {
    _vadTimer?.cancel();
    _liveAudioFlushTimer?.cancel();
    _liveMicSub?.cancel();
    _liveSocketSub?.cancel();
    _liveChannel?.sink.close();
    _playerCompleteSub?.cancel();
    _player.dispose();
    _recorder.dispose();
  }

  void clearNotice() {
    if (state.notice != null) {
      state = state.copyWith(clearNotice: true);
    }
  }

  void toggleAutoReadReplies() {
    state = state.copyWith(autoReadReplies: !state.autoReadReplies);
  }

  // ===========================================================================
  // 1. Text-to-Speech (`/api/tts` with cache + `flutter_tts` fallback)
  // ===========================================================================

  Future<void> stopSpeech() async {
    _ttsSequence += 1;
    try {
      await _player.stop();
    } catch (_) {}
    try {
      await _fallbackTts.stop();
    } catch (_) {}
    _completePlayback();
    state = state.copyWith(clearSpeakingMessageId: true);
  }

  void _completePlayback() {
    final completer = _activePlaybackCompleter;
    _activePlaybackCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
  }

  static String speechTextFromMarkdown(String content) {
    return content
        .replaceAll(RegExp(r'!\[[^\]]*\]\([^)]+\)'), '')
        .replaceAllMapped(
          RegExp(r'\[([^\]]+)\]\([^)]+\)'),
          (m) => m.group(1) ?? '',
        )
        .replaceAll(RegExp(r'^\s*#{1,6}\s+', multiLine: true), '')
        .replaceAll(RegExp(r'^\s*(?:[-*]|\d+\.)\s+', multiLine: true), '')
        .replaceAll(RegExp(r'[*_`>]'), '')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  Future<void> speakText(
    String rawText, {
    String? messageId,
    VoidCallback? onPlaybackStart,
  }) async {
    final content = rawText.trim();
    if (content.isEmpty) return;

    await stopSpeech();
    final seq = ++_ttsSequence;
    state = state.copyWith(speakingMessageId: messageId ?? 'active');

    Uint8List? audioBytes = _ttsCache[content];
    if (audioBytes == null) {
      try {
        audioBytes = await ref
            .read(apiClientProvider)
            .postBytes('/api/tts', body: <String, dynamic>{'text': content});
        _ttsCache[content] = audioBytes;
      } catch (_) {
        audioBytes = null;
      }
    }

    if (seq != _ttsSequence) return;

    if (audioBytes != null && audioBytes.isNotEmpty) {
      final completer = Completer<void>();
      _activePlaybackCompleter = completer;
      await _playerCompleteSub?.cancel();
      _playerCompleteSub = _player.onPlayerComplete.listen((_) {
        _completePlayback();
      });

      try {
        onPlaybackStart?.call();
        await _player.play(BytesSource(audioBytes));
        await completer.future.timeout(
          const Duration(seconds: 90),
          onTimeout: () => _completePlayback(),
        );
      } catch (_) {
        await _speakWithDeviceFallback(
          content,
          seq: seq,
          onPlaybackStart: onPlaybackStart,
        );
      }
    } else {
      await _speakWithDeviceFallback(
        content,
        seq: seq,
        onPlaybackStart: onPlaybackStart,
      );
    }

    if (seq == _ttsSequence) {
      state = state.copyWith(clearSpeakingMessageId: true);
    }
  }

  Future<void> _speakWithDeviceFallback(
    String content, {
    required int seq,
    VoidCallback? onPlaybackStart,
  }) async {
    final plain = speechTextFromMarkdown(content);
    if (plain.isEmpty || seq != _ttsSequence) return;
    final completer = Completer<void>();
    _activePlaybackCompleter = completer;
    try {
      await _fallbackTts.setLanguage('tr-TR');
      await _fallbackTts.setSpeechRate(0.5);
      _fallbackTts.setCompletionHandler(_completePlayback);
      _fallbackTts.setCancelHandler(_completePlayback);
      _fallbackTts.setErrorHandler((_) => _completePlayback());
      onPlaybackStart?.call();
      await _fallbackTts.speak(plain);
      await completer.future.timeout(
        const Duration(seconds: 60),
        onTimeout: () => _completePlayback(),
      );
    } catch (_) {
      _completePlayback();
    }
  }

  // ===========================================================================
  // 2. Manual Push-to-Talk Microphone (`/api/stt` + `speech_to_text` fallback)
  // ===========================================================================

  Future<void> toggleManualRecording() async {
    if (state.isVoiceChatActive || state.isTranscribing) return;
    if (state.isListeningManual) {
      await _stopManualRecordingAndSend();
    } else {
      await _startManualRecording();
    }
  }

  Future<void> _startManualRecording() async {
    await stopSpeech();
    _fallbackTranscript = '';

    try {
      final hasPerm = await _recorder.hasPermission();
      if (hasPerm) {
        final path = await _buildTempWavPath('manual');
        _currentRecordingPath = path;
        await _recorder.start(
          const RecordConfig(
            encoder: AudioEncoder.wav,
            sampleRate: 16000,
            numChannels: 1,
          ),
          path: path,
        );
        state = state.copyWith(isListeningManual: true, clearNotice: true);
        return;
      }
    } catch (_) {
      // Fall through to on-device SpeechToText fallback.
    }

    try {
      final available = await _fallbackStt.initialize();
      if (!available) {
        state = state.copyWith(
          notice: 'Mikrofon izni veya sesli giriş desteklenmiyor.',
        );
        return;
      }
      state = state.copyWith(isListeningManual: true, clearNotice: true);
      await _fallbackStt.listen(
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.dictation,
        ),
        onResult: (res) {
          _fallbackTranscript = res.recognizedWords;
        },
      );
    } catch (_) {
      state = state.copyWith(
        isListeningManual: false,
        notice: 'Mikrofon başlatılamadı.',
      );
    }
  }

  Future<void> _stopManualRecordingAndSend() async {
    state = state.copyWith(isListeningManual: false, isTranscribing: true);
    String transcript = '';

    try {
      if (_currentRecordingPath != null) {
        final recordedPath = await _recorder.stop();
        final path = recordedPath ?? _currentRecordingPath;
        _currentRecordingPath = null;
        if (path != null && !kIsWeb) {
          final file = File(path);
          if (await file.exists()) {
            final bytes = await file.readAsBytes();
            unawaited(file.delete().catchError((_) => file));
            if (bytes.length > 512) {
              transcript = await _transcribeAudioBytes(bytes);
            }
          }
        }
      } else if (_fallbackStt.isListening) {
        await _fallbackStt.stop();
        transcript = _fallbackTranscript.trim();
      }
    } on ApiError catch (err) {
      if (_fallbackTranscript.trim().isNotEmpty) {
        transcript = _fallbackTranscript.trim();
      } else {
        state = state.copyWith(isTranscribing: false, notice: err.detail);
        return;
      }
    } catch (_) {
      transcript = _fallbackTranscript.trim();
    }

    state = state.copyWith(isTranscribing: false);
    if (transcript.trim().isEmpty) {
      state = state.copyWith(notice: 'Ses alınamadı, tekrar dener misin?');
      return;
    }

    final result = await ref
        .read(chatProvider.notifier)
        .sendMessage(transcript);
    if (state.autoReadReplies && result.assistantText.isNotEmpty) {
      await speakText(result.assistantText);
    }
  }

  Future<String> _transcribeAudioBytes(Uint8List wavBytes) async {
    final raw = await ref
        .read(apiClientProvider)
        .postMultipart(
          '/api/stt',
          fieldName: 'audio',
          bytes: wavBytes,
          filename: 'ses-kaydi.wav',
          contentType: 'audio/wav',
        );
    if (raw is Map<String, dynamic> && raw['text'] is String) {
      return (raw['text'] as String).trim();
    }
    return '';
  }

  Future<String> _buildTempWavPath(String prefix) async {
    if (kIsWeb) return '$prefix.wav';
    final dir = await getTemporaryDirectory();
    return '${dir.path}/cuzdan_${prefix}_${DateTime.now().millisecondsSinceEpoch}.wav';
  }

  // ===========================================================================
  // 3. Hands-Free Voice Chat (Gemini Live WebSocket + OpenRouter Cascade VAD)
  // ===========================================================================

  Future<void> toggleVoiceChatSession() async {
    if (state.isVoiceChatActive) {
      await stopVoiceChatSession();
      return;
    }

    await stopSpeech();
    state = state.copyWith(
      voiceChatMode: VoiceChatMode.cascade,
      voiceChatStatus: VoiceChatStatus.connecting,
      pauseReason: VoicePauseReason.none,
      clearNotice: true,
    );

    VoiceSessionModel? session;
    try {
      final raw = await ref
          .read(apiClientProvider)
          .postJson('/api/voice/session');
      if (raw is Map<String, dynamic>) {
        session = VoiceSessionModel.fromJson(raw);
      }
    } catch (_) {
      session = null;
    }

    if (session != null && session.isGeminiRealtime) {
      final startedLive = await _startGeminiLive(session);
      if (startedLive) return;
      state = state.copyWith(
        notice: 'Canlı sesli sohbet açılamadı; normal sesli akışa geçtim.',
      );
    }

    await _startCascadeVoiceSession();
  }

  Future<void> stopVoiceChatSession() async {
    _vadTimer?.cancel();
    _vadTimer = null;
    _liveAudioFlushTimer?.cancel();
    _liveAudioFlushTimer = null;

    await _liveMicSub?.cancel();
    _liveMicSub = null;
    await _liveSocketSub?.cancel();
    _liveSocketSub = null;
    if (_liveChannel != null) {
      try {
        _liveChannel!.sink.add(
          jsonEncode(<String, dynamic>{
            'realtimeInput': <String, dynamic>{'audioStreamEnd': true},
          }),
        );
        await _liveChannel!.sink.close();
      } catch (_) {}
      _liveChannel = null;
    }

    if (_cascadeRecordingActive || await _recorder.isRecording()) {
      try {
        await _recorder.stop();
      } catch (_) {}
    }
    _cascadeRecordingActive = false;
    _currentRecordingPath = null;
    await stopSpeech();

    state = state.copyWith(
      voiceChatMode: VoiceChatMode.off,
      voiceChatStatus: VoiceChatStatus.idle,
      pauseReason: VoicePauseReason.none,
    );
  }

  // ---- Gemini Live WebSocket Path ----

  Future<bool> _startGeminiLive(VoiceSessionModel session) async {
    try {
      final hasPerm = await _recorder.hasPermission();
      if (!hasPerm) return false;

      state = state.copyWith(
        voiceChatMode: VoiceChatMode.geminiLive,
        voiceChatStatus: VoiceChatStatus.connecting,
      );

      final uri = Uri.parse(
        '$_geminiLiveWsUrl?access_token=${Uri.encodeComponent(session.ephemeralToken!)}',
      );
      final channel = WebSocketChannel.connect(uri);
      await channel.ready.timeout(const Duration(seconds: 10));
      _liveChannel = channel;

      // Exact setup payload mirroring `frontend/lib/live-voice.ts`
      channel.sink.add(
        jsonEncode(<String, dynamic>{
          'setup': <String, dynamic>{
            'model': 'models/${session.model}',
            'generationConfig': <String, dynamic>{
              'responseModalities': <String>['AUDIO'],
              'speechConfig': <String, dynamic>{
                'voiceConfig': <String, dynamic>{
                  'prebuiltVoiceConfig': <String, dynamic>{
                    'voiceName': session.voiceName ?? 'Kore',
                  },
                },
              },
            },
            'inputAudioTranscription': <String, dynamic>{},
            'outputAudioTranscription': <String, dynamic>{},
            'systemInstruction': <String, dynamic>{
              'parts': <Map<String, String>>[
                <String, String>{'text': _liveSystemPrompt},
              ],
            },
            'tools': <Map<String, dynamic>>[
              <String, dynamic>{
                'functionDeclarations': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'name': _coachToolName,
                    'description': "Current authenticated user's voice turn must be delegated to the existing scoped finance coach.",
                    'parameters': <String, dynamic>{
                      'type': 'OBJECT',
                      'properties': <String, dynamic>{
                        'message': <String, dynamic>{
                          'type': 'STRING',
                          'description': "The user's spoken Turkish message, preserving intent.",
                        },
                      },
                      'required': <String>['message'],
                    },
                  },
                ],
              },
            ],
          },
        }),
      );

      _liveSocketSub = channel.stream.listen(
        (raw) => _handleLiveServerFrame(raw),
        onError: (_) => _fallbackFromLiveToCascade(),
        onDone: () {
          if (state.voiceChatMode == VoiceChatMode.geminiLive) {
            stopVoiceChatSession();
          }
        },
      );

      final micStream = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: _liveInputSampleRate,
          numChannels: 1,
          echoCancel: true,
          noiseSuppress: true,
          autoGain: true,
        ),
      );
      _liveMicSub = micStream.listen((pcmBytes) {
        final ws = _liveChannel;
        if (ws == null || pcmBytes.isEmpty) return;
        ws.sink.add(
          jsonEncode(<String, dynamic>{
            'realtimeInput': <String, dynamic>{
              'audio': <String, dynamic>{
                'data': base64Encode(pcmBytes),
                'mimeType': 'audio/pcm;rate=$_liveInputSampleRate',
              },
            },
          }),
        );
      });

      state = state.copyWith(
        voiceChatMode: VoiceChatMode.geminiLive,
        voiceChatStatus: VoiceChatStatus.listening,
      );
      return true;
    } catch (_) {
      await _liveMicSub?.cancel();
      await _liveSocketSub?.cancel();
      await _liveChannel?.sink.close();
      _liveChannel = null;
      return false;
    }
  }

  Future<void> _fallbackFromLiveToCascade() async {
    if (state.voiceChatMode != VoiceChatMode.geminiLive) return;
    await stopVoiceChatSession();
    state = state.copyWith(
      notice: 'Canlı sesli sohbet kesildi; normal sesli akışa geçtim.',
    );
    await _startCascadeVoiceSession();
  }

  Future<void> _handleLiveServerFrame(dynamic raw) async {
    String text;
    if (raw is String) {
      text = raw;
    } else if (raw is List<int>) {
      text = utf8.decode(raw);
    } else {
      return;
    }

    Map<String, dynamic> msg;
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map<String, dynamic>) return;
      msg = decoded;
    } catch (_) {
      return;
    }

    final serverContent = msg['serverContent'];
    if (serverContent is Map<String, dynamic>) {
      if (serverContent['interrupted'] == true) {
        _liveAudioOutBuffer.clear();
        await _player.stop();
      }
      final modelTurn = serverContent['modelTurn'];
      if (modelTurn is Map<String, dynamic> && modelTurn['parts'] is List) {
        for (final part in modelTurn['parts'] as List<dynamic>) {
          if (part is Map<String, dynamic>) {
            final inline = part['inlineData'];
            if (inline is Map<String, dynamic> && inline['data'] is String) {
              _enqueueLivePcmOutput(base64Decode(inline['data'] as String));
            }
          }
        }
      }
    }

    final toolCall = msg['toolCall'];
    if (toolCall is Map<String, dynamic> && toolCall['functionCalls'] is List) {
      await _delegateLiveToolCalls(toolCall['functionCalls'] as List<dynamic>);
    }
  }

  void _enqueueLivePcmOutput(Uint8List pcmBytes) {
    if (pcmBytes.length < 2) return;
    _liveAudioOutBuffer.add(pcmBytes);
    _liveAudioFlushTimer?.cancel();
    _liveAudioFlushTimer = Timer(const Duration(milliseconds: 180), () async {
      if (_liveAudioOutBuffer.isEmpty) return;
      final pcm = _liveAudioOutBuffer.takeBytes();
      final wav = wrapPcm16AsWav(
        pcm,
        sampleRate: _liveOutputSampleRate,
        channels: 1,
      );
      try {
        await _player.play(BytesSource(wav));
      } catch (_) {}
    });
  }

  Future<void> _delegateLiveToolCalls(List<dynamic> calls) async {
    final ws = _liveChannel;
    if (ws == null) return;
    final responses = <Map<String, dynamic>>[];

    for (final rawCall in calls) {
      if (rawCall is! Map<String, dynamic>) continue;
      final id = rawCall['id'];
      final name = (rawCall['name'] as String?) ?? _coachToolName;
      final args = rawCall['args'];
      final userMessage =
          (name == _coachToolName &&
              args is Map<String, dynamic> &&
              args['message'] is String)
          ? (args['message'] as String).trim()
          : '';
      if (userMessage.isEmpty) {
        responses.add(<String, dynamic>{
          'id': ?id,
          'name': name,
          'response': <String, dynamic>{
            'error': 'Kullanıcı mesajı anlaşılamadı.',
          },
        });
        continue;
      }

      try {
        final turn = await ref
            .read(chatProvider.notifier)
            .sendMessage(userMessage);
        responses.add(<String, dynamic>{
          'id': ?id,
          'name': name,
          'response': <String, dynamic>{
            'assistant_text': turn.assistantText.isNotEmpty
                ? turn.assistantText
                : 'Yanıt hazırlandı.',
          },
        });
      } catch (_) {
        responses.add(<String, dynamic>{
          'id': ?id,
          'name': name,
          'response': <String, dynamic>{'error': 'Koç yanıtı hazırlanamadı.'},
        });
      }
    }

    ws.sink.add(
      jsonEncode(<String, dynamic>{
        'toolResponse': <String, dynamic>{'functionResponses': responses},
      }),
    );
  }

  /// Wraps raw 16-bit little-endian mono/stereo PCM into a standard 44-byte RIFF WAV container.
  static Uint8List wrapPcm16AsWav(
    Uint8List pcmBytes, {
    required int sampleRate,
    required int channels,
  }) {
    final byteRate = sampleRate * channels * 2;
    final blockAlign = channels * 2;
    final header = ByteData(44);
    header.setUint32(0, 0x52494646, Endian.big); // "RIFF"
    header.setUint32(4, 36 + pcmBytes.length, Endian.little);
    header.setUint32(8, 0x57415645, Endian.big); // "WAVE"
    header.setUint32(12, 0x666d7420, Endian.big); // "fmt "
    header.setUint32(16, 16, Endian.little); // PCM chunk size
    header.setUint16(20, 1, Endian.little); // PCM format
    header.setUint16(22, channels, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, byteRate, Endian.little);
    header.setUint16(32, blockAlign, Endian.little);
    header.setUint16(34, 16, Endian.little); // bits per sample
    header.setUint32(36, 0x64617461, Endian.big); // "data"
    header.setUint32(40, pcmBytes.length, Endian.little);

    final out = Uint8List(44 + pcmBytes.length);
    out.setRange(0, 44, header.buffer.asUint8List());
    out.setRange(44, out.length, pcmBytes);
    return out;
  }

  // ---- OpenRouter / Fallback Persistent Cascade Voice Loop ----

  Future<void> _startCascadeVoiceSession() async {
    try {
      final hasPerm = await _recorder.hasPermission();
      if (!hasPerm) {
        state = state.copyWith(
          voiceChatMode: VoiceChatMode.cascade,
          voiceChatStatus: VoiceChatStatus.idle,
          pauseReason: VoicePauseReason.user,
          notice: 'Mikrofon izni verilmedi. Hazır olduğunda mikrofonu aç.',
        );
        return;
      }
    } catch (_) {
      state = state.copyWith(
        voiceChatMode: VoiceChatMode.off,
        voiceChatStatus: VoiceChatStatus.idle,
        notice: 'Bu cihaz sesli sohbet kaydını desteklemiyor.',
      );
      return;
    }

    state = state.copyWith(
      voiceChatMode: VoiceChatMode.cascade,
      voiceChatStatus: VoiceChatStatus.listening,
      pauseReason: VoicePauseReason.none,
    );
    await _beginCascadeListeningCycle();
  }

  Future<void> _beginCascadeListeningCycle() async {
    if (state.voiceChatMode != VoiceChatMode.cascade) return;
    if (state.pauseReason != VoicePauseReason.none) return;
    if (ref.read(chatProvider).isStreaming) return;

    _vadTimer?.cancel();
    _speechFrames = 0;
    _noiseFloorDb = -52.0;
    _recordingStartedAt = null;
    _lastSpeechAt = null;

    try {
      final path = await _buildTempWavPath('cascade');
      _currentRecordingPath = path;
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
          echoCancel: true,
          noiseSuppress: true,
          autoGain: true,
        ),
        path: path,
      );
      _cascadeRecordingActive = true;
      state = state.copyWith(voiceChatStatus: VoiceChatStatus.listening);

      _vadTimer = Timer.periodic(
        const Duration(milliseconds: 120),
        (_) => _pollCascadeVad(),
      );
    } catch (_) {
      _cascadeRecordingActive = false;
      state = state.copyWith(
        voiceChatStatus: VoiceChatStatus.idle,
        pauseReason: VoicePauseReason.user,
      );
    }
  }

  Future<void> _pollCascadeVad() async {
    if (!_cascadeRecordingActive ||
        state.voiceChatMode != VoiceChatMode.cascade) {
      _vadTimer?.cancel();
      return;
    }
    try {
      final amp = await _recorder.getAmplitude();
      final db = amp.current.isFinite ? amp.current : -60.0;
      final threshold = (_noiseFloorDb + 12.0).clamp(-42.0, -18.0);
      final now = DateTime.now();

      if (db > threshold) {
        _speechFrames += 1;
        _lastSpeechAt = now;
        if (_recordingStartedAt == null && _speechFrames >= 3) {
          _recordingStartedAt = now;
          state = state.copyWith(voiceChatStatus: VoiceChatStatus.recording);
        }
      } else {
        if (_recordingStartedAt == null) {
          _speechFrames = 0;
          _noiseFloorDb = _noiseFloorDb * 0.94 + db * 0.06;
        } else {
          final elapsedMs = now.difference(_recordingStartedAt!).inMilliseconds;
          final silenceMs = _lastSpeechAt != null
              ? now.difference(_lastSpeechAt!).inMilliseconds
              : 0;
          if (elapsedMs >= 550 && silenceMs >= 950) {
            await _finalizeCascadeClip();
          }
        }
      }
    } catch (_) {
      // Ignore transient amplitude read glitches.
    }
  }

  Future<void> _finalizeCascadeClip() async {
    _vadTimer?.cancel();
    _vadTimer = null;
    if (!_cascadeRecordingActive) return;
    _cascadeRecordingActive = false;

    final recordedPath = await _recorder.stop();
    final path = recordedPath ?? _currentRecordingPath;
    _currentRecordingPath = null;

    if (path == null || kIsWeb) {
      _scheduleCascadeResume(900);
      return;
    }

    final file = File(path);
    if (!await file.exists()) {
      _scheduleCascadeResume(900);
      return;
    }

    final bytes = await file.readAsBytes();
    unawaited(file.delete().catchError((_) => file));

    if (bytes.length < 4000) {
      // Discard empty ambient clips silently and resume listening.
      _scheduleCascadeResume(900);
      return;
    }

    state = state.copyWith(isTranscribing: true);
    String transcript = '';
    try {
      transcript = await _transcribeAudioBytes(bytes);
    } catch (_) {
      transcript = '';
    }
    state = state.copyWith(isTranscribing: false);

    if (transcript.trim().isEmpty) {
      _scheduleCascadeResume(900);
      return;
    }

    if (state.voiceChatMode != VoiceChatMode.cascade) return;
    state = state.copyWith(voiceChatStatus: VoiceChatStatus.thinking);

    final turn = await ref.read(chatProvider.notifier).sendMessage(transcript);
    await _finishCascadeAssistantTurn(turn);
  }

  Future<void> _finishCascadeAssistantTurn(
    ({String assistantText, bool approvalRequired}) turn,
  ) async {
    if (state.voiceChatMode != VoiceChatMode.cascade) return;

    if (turn.approvalRequired) {
      state = state.copyWith(
        pauseReason: VoicePauseReason.approval,
        voiceChatStatus: VoiceChatStatus.idle,
      );
      if (turn.assistantText.isNotEmpty) {
        await speakText(turn.assistantText);
      }
      return;
    }

    if (turn.assistantText.isNotEmpty) {
      state = state.copyWith(voiceChatStatus: VoiceChatStatus.synthesizing);
      await speakText(
        turn.assistantText,
        onPlaybackStart: () {
          if (state.voiceChatMode == VoiceChatMode.cascade) {
            state = state.copyWith(voiceChatStatus: VoiceChatStatus.speaking);
          }
        },
      );
    }

    _scheduleCascadeResume(420);
  }

  void _scheduleCascadeResume(int delayMs) {
    if (state.voiceChatMode != VoiceChatMode.cascade) return;
    if (state.pauseReason != VoicePauseReason.none) {
      state = state.copyWith(voiceChatStatus: VoiceChatStatus.idle);
      return;
    }
    state = state.copyWith(voiceChatStatus: VoiceChatStatus.listening);
    Timer(Duration(milliseconds: delayMs), () {
      if (state.voiceChatMode == VoiceChatMode.cascade &&
          state.pauseReason == VoicePauseReason.none) {
        _beginCascadeListeningCycle();
      }
    });
  }

  /// Cascade escape hatch 1: Mute / Unmute microphone without closing session.
  Future<void> toggleCascadeMicPause() async {
    if (state.voiceChatMode != VoiceChatMode.cascade) return;
    if (state.pauseReason == VoicePauseReason.user) {
      state = state.copyWith(
        pauseReason: VoicePauseReason.none,
        voiceChatStatus: VoiceChatStatus.listening,
      );
      await _beginCascadeListeningCycle();
      return;
    }

    // If user currently speaking, submit captured speech first, then pause.
    final wasRecording = _recordingStartedAt != null && _cascadeRecordingActive;
    state = state.copyWith(
      pauseReason: VoicePauseReason.user,
      voiceChatStatus: VoiceChatStatus.idle,
    );
    if (wasRecording) {
      await _finalizeCascadeClip();
    } else {
      _vadTimer?.cancel();
      if (_cascadeRecordingActive) {
        _cascadeRecordingActive = false;
        try {
          await _recorder.stop();
        } catch (_) {}
      }
    }
  }

  /// Cascade escape hatch 2: Stop TTS and abort in-flight stream immediately.
  Future<void> stopCascadeResponse() async {
    await stopSpeech();
    ref.read(chatProvider.notifier).abortActiveStream();
    if (state.voiceChatMode == VoiceChatMode.cascade) {
      _scheduleCascadeResume(420);
    }
  }

  /// Continues cascade voice loop after user clicks Onayla / Reddet on an approval card.
  Future<void> handleVoiceApprovalDecision({
    required String approvalId,
    required bool approved,
  }) async {
    if (state.voiceChatMode == VoiceChatMode.cascade) {
      state = state.copyWith(
        pauseReason: VoicePauseReason.none,
        voiceChatStatus: VoiceChatStatus.thinking,
      );
    }
    final turn = await ref
        .read(chatProvider.notifier)
        .decideApproval(approvalId: approvalId, approved: approved);
    if (state.voiceChatMode == VoiceChatMode.cascade) {
      await _finishCascadeAssistantTurn(turn);
    } else if (state.autoReadReplies && turn.assistantText.isNotEmpty) {
      await speakText(turn.assistantText);
    }
  }
}

final voiceProvider = NotifierProvider<VoiceNotifier, VoiceState>(
  VoiceNotifier.new,
);
