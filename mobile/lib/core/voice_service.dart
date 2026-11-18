// Voice coach services:
// 1. Provider-first TTS (`/api/tts` WAV + in-memory cache + `FlutterTts` fallback)
// 2. Provider-first one-shot STT (`AudioRecorder` 16kHz WAV -> `/api/stt` +
//    device `SpeechToText` fallback)
// 3. `GeminiLiveVoiceSession` (`BidiGenerateContentConstrained` WebSocket with
//    ephemeral token, 16kHz PCM mic stream, `continue_coach_turn` delegation,
//    and 24kHz PCM WAV-wrapped audio output)
// 4. Cascade hands-free continuous voice loop (amplitude VAD -> `/api/stt` ->
//    coach stream -> `/api/tts` -> listen, with pause/interrupt/approval gates)

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'api_client.dart';

const String _kCoachToolName = 'continue_coach_turn';
const int _kInputSampleRate = 16000;
const int _kOutputSampleRate = 24000;
const String _kGeminiLiveWsUrl =
    'wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1alpha.GenerativeService.BidiGenerateContentConstrained';

const String _kLiveSystemPrompt = '''
Sen Cüzdan Koçu'nun gerçek zamanlı ses katmanısın.
- Her kullanıcı turunda önce continue_coach_turn aracını çağır.
- Kullanıcının söylediğini Türkçe, anlamı bozmadan "message" alanına yaz.
- Finansal veri, hesaplama, tavsiye, hedef, rapor veya uygulama durumu hakkında kendi başına cevap verme.
- Araçtan dönen "assistant_text" metnini doğal Türkçe ile seslendir; içerik ekleme, kapsam genişletme.
- Araç bir onay istediğini söylerse bunu açıkça aktar; işlemi onaylanmış gibi sunma.
- Kısa selamlaşmalar dahil tüm turları araç üzerinden geçir ki sohbet geçmişi korunabilsin.''';

/// Strips Markdown syntax so fallback TTS reads natural Turkish prose.
String speechTextFromMarkdown(String content) {
  return content
      .replaceAll(RegExp(r'!\[[^\]]*\]\([^)]+\)'), '')
      .replaceAllMapped(
        RegExp(r'\[([^\]]+)\]\([^)]+\)'),
        (Match m) => m.group(1) ?? '',
      )
      .replaceAll(RegExp(r'^\s*#{1,6}\s+', multiLine: true), '')
      .replaceAll(RegExp(r'^\s*(?:[-*]|\d+\.)\s+', multiLine: true), '')
      .replaceAll(RegExp(r'[*_`>]'), '')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

/// Wraps raw mono 16-bit little-endian PCM bytes into a standard RIFF WAV file.
Uint8List wrapPcm16InWav(Uint8List pcmBytes, {int sampleRate = 24000}) {
  const numChannels = 1;
  const bitsPerSample = 16;
  final byteRate = sampleRate * numChannels * (bitsPerSample ~/ 8);
  const blockAlign = numChannels * (bitsPerSample ~/ 8);
  final dataSize = pcmBytes.length;
  final fileSize = 36 + dataSize;

  final header = ByteData(44);
  // "RIFF"
  header.setUint8(0, 0x52);
  header.setUint8(1, 0x49);
  header.setUint8(2, 0x46);
  header.setUint8(3, 0x46);
  header.setUint32(4, fileSize, Endian.little);
  // "WAVE"
  header.setUint8(8, 0x57);
  header.setUint8(9, 0x41);
  header.setUint8(10, 0x56);
  header.setUint8(11, 0x45);
  // "fmt "
  header.setUint8(12, 0x66);
  header.setUint8(13, 0x6D);
  header.setUint8(14, 0x74);
  header.setUint8(15, 0x20);
  header.setUint32(16, 16, Endian.little); // PCM chunk size
  header.setUint16(20, 1, Endian.little); // AudioFormat = 1 (PCM)
  header.setUint16(22, numChannels, Endian.little);
  header.setUint32(24, sampleRate, Endian.little);
  header.setUint32(28, byteRate, Endian.little);
  header.setUint16(32, blockAlign, Endian.little);
  header.setUint16(34, bitsPerSample, Endian.little);
  // "data"
  header.setUint8(36, 0x64);
  header.setUint8(37, 0x61);
  header.setUint8(38, 0x74);
  header.setUint8(39, 0x61);
  header.setUint32(40, dataSize, Endian.little);

  final output = Uint8List(44 + dataSize);
  output.setRange(0, 44, header.buffer.asUint8List());
  output.setRange(44, 44 + dataSize, pcmBytes);
  return output;
}

class TtsManager {
  TtsManager({required this._api});

  final ApiClient _api;
  final Map<String, Future<Uint8List>> _audioCache =
      <String, Future<Uint8List>>{};
  AudioPlayer? _player;
  FlutterTts? _fallbackTts;
  int _sequence = 0;

  Future<Uint8List> _getCachedWav(String text) {
    final existing = _audioCache[text];
    if (existing != null) return existing;
    final future = _api.synthesizeTts(text).catchError((Object err) {
      _audioCache.remove(text);
      throw err;
    });
    _audioCache[text] = future;
    return future;
  }

  Future<void> stop() async {
    _sequence += 1;
    try {
      await _player?.stop();
    } catch (_) {}
    try {
      await _fallbackTts?.stop();
    } catch (_) {}
  }

  Future<void> speak(String rawText, {VoidCallback? onPlaybackStart}) async {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return;

    await stop();
    final requestId = ++_sequence;

    try {
      final wavBytes = await _getCachedWav(trimmed);
      if (requestId != _sequence) return;
      _player ??= AudioPlayer();
      final completer = Completer<void>();
      StreamSubscription<void>? sub;
      sub = _player!.onPlayerComplete.listen((_) {
        sub?.cancel();
        if (!completer.isCompleted) completer.complete();
      });
      await _player!.play(BytesSource(wavBytes, mimeType: 'audio/wav'));
      onPlaybackStart?.call();
      await completer.future.timeout(
        const Duration(seconds: 120),
        onTimeout: () {},
      );
      await sub.cancel();
      return;
    } catch (providerErr) {
      if (requestId != _sequence) return;
      final fallbackOk = await _speakDeviceFallback(
        trimmed,
        requestId: requestId,
        onPlaybackStart: onPlaybackStart,
      );
      if (!fallbackOk) rethrow;
    }
  }

  Future<bool> _speakDeviceFallback(
    String content, {
    required int requestId,
    VoidCallback? onPlaybackStart,
  }) async {
    final plain = speechTextFromMarkdown(content);
    if (plain.isEmpty) return false;
    try {
      _fallbackTts ??= FlutterTts();
      await _fallbackTts!.setLanguage('tr-TR');
      await _fallbackTts!.awaitSpeakCompletion(true);
      if (requestId != _sequence) return true;
      onPlaybackStart?.call();
      await _fallbackTts!.speak(plain);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> dispose() async {
    await stop();
    await _player?.dispose();
    _player = null;
  }
}

class OneShotVoiceRecorder {
  OneShotVoiceRecorder({required this._api});

  final ApiClient _api;
  AudioRecorder? _recorder;
  SpeechToText? _backupSpeech;
  String _backupTranscript = '';
  String? _recordingPath;
  bool _isRecording = false;

  bool get isRecording => _isRecording;

  Future<void> start() async {
    if (_isRecording) return;
    _backupTranscript = '';
    _recorder ??= AudioRecorder();
    final hasPermission = await _recorder!.hasPermission();
    if (!hasPermission) {
      throw const ApiError(403, 'Mikrofon izni verilmedi.');
    }

    // Start optional device speech recognition backup in parallel.
    try {
      _backupSpeech ??= SpeechToText();
      final ready = await _backupSpeech!.initialize();
      if (ready) {
        await _backupSpeech!.listen(
          listenOptions: SpeechListenOptions(localeId: 'tr_TR'),
          onResult: (SpeechRecognitionResult result) {
            if (result.recognizedWords.trim().isNotEmpty) {
              _backupTranscript = result.recognizedWords.trim();
            }
          },
        );
      }
    } catch (_) {
      // Backup recognition is optional.
    }

    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/cuzdan_stt_${DateTime.now().millisecondsSinceEpoch}.wav';
    _recordingPath = path;
    await _recorder!.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: _kInputSampleRate,
        numChannels: 1,
      ),
      path: path,
    );
    _isRecording = true;
  }

  Future<String> stopAndTranscribe() async {
    if (!_isRecording) return '';
    _isRecording = false;
    String? path;
    try {
      path = await _recorder?.stop();
    } catch (_) {
      path = _recordingPath;
    }
    try {
      await _backupSpeech?.stop();
    } catch (_) {}

    final targetPath = path ?? _recordingPath;
    _recordingPath = null;

    if (targetPath != null && !kIsWeb) {
      final file = File(targetPath);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        try {
          await file.delete();
        } catch (_) {}
        if (bytes.length > 44) {
          try {
            final transcript = await _api.transcribeAudio(
              bytes: bytes,
              filename: 'ses-kaydi.wav',
              contentType: 'audio/wav',
            );
            if (transcript.trim().isNotEmpty) return transcript.trim();
          } catch (err) {
            if (_backupTranscript.isNotEmpty) return _backupTranscript;
            rethrow;
          }
        }
      }
    }

    if (_backupTranscript.isNotEmpty) return _backupTranscript;
    throw const ApiError(422, 'Ses kaydı konuşma içermiyor.');
  }

  Future<void> abort() async {
    _isRecording = false;
    try {
      await _recorder?.cancel();
    } catch (_) {}
    try {
      await _backupSpeech?.cancel();
    } catch (_) {}
  }

  Future<void> dispose() async {
    await abort();
    await _recorder?.dispose();
    _recorder = null;
  }
}

typedef CoachTurnBridge = Future<String> Function(String message);

class GeminiLiveMobileSession {
  GeminiLiveMobileSession({
    required this.token,
    required this.model,
    required this.voiceName,
    required this.delegateCoachTurn,
    this.onStatusChanged,
    this.onError,
  });

  final String token;
  final String model;
  final String voiceName;
  final CoachTurnBridge delegateCoachTurn;
  final void Function(String status)? onStatusChanged;
  final void Function(String message)? onError;

  WebSocketChannel? _channel;
  StreamSubscription<Object?>? _wsSub;
  AudioRecorder? _recorder;
  StreamSubscription<Uint8List>? _micSub;
  AudioPlayer? _player;
  final List<int> _turnPcmBuffer = <int>[];
  Timer? _flushTimer;
  bool _closed = false;

  Future<void> start() async {
    onStatusChanged?.call('connecting');
    _recorder = AudioRecorder();
    final granted = await _recorder!.hasPermission();
    if (!granted) {
      throw const ApiError(403, 'Canlı ses için mikrofon izni gerekli.');
    }

    final wsUri = Uri.parse(
      '$_kGeminiLiveWsUrl?access_token=${Uri.encodeQueryComponent(token)}',
    );
    _channel = WebSocketChannel.connect(wsUri);
    await _channel!.ready;

    _wsSub = _channel!.stream.listen(
      (Object? raw) {
        _handleSocketEvent(raw);
      },
      onError: (_) {
        if (!_closed) {
          onError?.call('Canlı sesli sohbet bağlantısı kesildi.');
        }
      },
      onDone: () {
        if (!_closed) onStatusChanged?.call('closed');
      },
    );

    _sendJson(<String, Object?>{
      'setup': <String, Object?>{
        'model': 'models/$model',
        'generationConfig': <String, Object?>{
          'responseModalities': <String>['AUDIO'],
          'speechConfig': <String, Object?>{
            'voiceConfig': <String, Object?>{
              'prebuiltVoiceConfig': <String, Object?>{'voiceName': voiceName},
            },
          },
        },
        'inputAudioTranscription': <String, Object?>{},
        'outputAudioTranscription': <String, Object?>{},
        'systemInstruction': <String, Object?>{
          'parts': <Map<String, Object?>>[
            <String, Object?>{'text': _kLiveSystemPrompt},
          ],
        },
        'tools': <Map<String, Object?>>[
          <String, Object?>{
            'functionDeclarations': <Map<String, Object?>>[
              <String, Object?>{
                'name': _kCoachToolName,
                'description': "Current authenticated user's voice turn must be delegated to the existing scoped finance coach.",
                'parameters': <String, Object?>{
                  'type': 'OBJECT',
                  'properties': <String, Object?>{
                    'message': <String, Object?>{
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
    });

    final stream = await _recorder!.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: _kInputSampleRate,
        numChannels: 1,
      ),
    );
    _micSub = stream.listen((Uint8List pcmChunk) {
      if (_closed || pcmChunk.isEmpty) return;
      _sendJson(<String, Object?>{
        'realtimeInput': <String, Object?>{
          'audio': <String, Object?>{
            'data': base64Encode(pcmChunk),
            'mimeType': 'audio/pcm;rate=$_kInputSampleRate',
          },
        },
      });
    });

    onStatusChanged?.call('listening');
  }

  void _sendJson(Map<String, Object?> message) {
    try {
      _channel?.sink.add(jsonEncode(message));
    } catch (_) {}
  }

  Future<void> _handleSocketEvent(Object? raw) async {
    if (_closed) return;
    String text;
    if (raw is String) {
      text = raw;
    } else if (raw is List<int>) {
      text = utf8.decode(raw);
    } else {
      return;
    }

    Map<String, Object?> decoded;
    try {
      final parsed = jsonDecode(text);
      if (parsed is! Map) return;
      decoded = parsed.map((Object? k, Object? v) => MapEntry(k.toString(), v));
    } catch (_) {
      return;
    }

    final serverContent = decoded['serverContent'];
    if (serverContent is Map) {
      if (serverContent['interrupted'] == true) {
        _turnPcmBuffer.clear();
        await _player?.stop();
      }
      final modelTurn = serverContent['modelTurn'];
      if (modelTurn is Map && modelTurn['parts'] is List) {
        for (final part in modelTurn['parts'] as List<Object?>) {
          if (part is Map && part['inlineData'] is Map) {
            final data = (part['inlineData'] as Map<Object?, Object?>)['data'];
            if (data is String && data.isNotEmpty) {
              _turnPcmBuffer.addAll(base64Decode(data));
              _scheduleAudioFlush();
            }
          }
        }
      }
      if (serverContent['turnComplete'] == true && _turnPcmBuffer.isNotEmpty) {
        _flushTimer?.cancel();
        await _flushAudioBuffer();
      }
    }

    final toolCall = decoded['toolCall'];
    if (toolCall is Map && toolCall['functionCalls'] is List) {
      final calls = toolCall['functionCalls'] as List<Object?>;
      final responses = <Map<String, Object?>>[];
      for (final callRaw in calls) {
        if (callRaw is! Map) continue;
        final id = callRaw['id']?.toString();
        final name = callRaw['name']?.toString() ?? _kCoachToolName;
        final args = callRaw['args'];
        final userMessage = (args is Map && args['message'] is String)
            ? (args['message'] as String).trim()
            : '';
        if (name != _kCoachToolName || userMessage.isEmpty) {
          responses.add(<String, Object?>{
            'id': ?id,
            'name': name,
            'response': <String, Object?>{
              'error': 'Kullanıcı mesajı anlaşılamadı.',
            },
          });
          continue;
        }
        try {
          final assistantText = await delegateCoachTurn(userMessage);
          responses.add(<String, Object?>{
            'id': ?id,
            'name': name,
            'response': <String, Object?>{'assistant_text': assistantText},
          });
        } catch (_) {
          responses.add(<String, Object?>{
            'id': ?id,
            'name': name,
            'response': <String, Object?>{'error': 'Koç yanıtı hazırlanamadı.'},
          });
        }
      }
      if (responses.isNotEmpty) {
        _sendJson(<String, Object?>{
          'toolResponse': <String, Object?>{'functionResponses': responses},
        });
      }
    }
  }

  void _scheduleAudioFlush() {
    _flushTimer?.cancel();
    _flushTimer = Timer(const Duration(milliseconds: 280), () {
      _flushAudioBuffer();
    });
  }

  Future<void> _flushAudioBuffer() async {
    if (_closed || _turnPcmBuffer.length < 2) return;
    final bytes = Uint8List.fromList(_turnPcmBuffer);
    _turnPcmBuffer.clear();
    final wav = wrapPcm16InWav(bytes, sampleRate: _kOutputSampleRate);
    _player ??= AudioPlayer();
    try {
      await _player!.play(BytesSource(wav, mimeType: 'audio/wav'));
    } catch (_) {}
  }

  Future<void> stop() async {
    _closed = true;
    _flushTimer?.cancel();
    _turnPcmBuffer.clear();
    try {
      await _micSub?.cancel();
    } catch (_) {}
    try {
      await _recorder?.stop();
      await _recorder?.dispose();
    } catch (_) {}
    _sendJson(<String, Object?>{
      'realtimeInput': <String, Object?>{'audioStreamEnd': true},
    });
    try {
      await _wsSub?.cancel();
      await _channel?.sink.close();
    } catch (_) {}
    try {
      await _player?.stop();
      await _player?.dispose();
    } catch (_) {}
    onStatusChanged?.call('closed');
  }
}

/// Hands-free Cascade VAD recorder using `AudioRecorder.onAmplitudeChanged`.
class CascadeUtteranceDetector {
  CascadeUtteranceDetector({
    required this.onSpeechStarted,
    required this.onUtteranceFileReady,
    required this.onEmptyOrError,
  });

  final VoidCallback onSpeechStarted;
  final void Function(Uint8List wavBytes) onUtteranceFileReady;
  final VoidCallback onEmptyOrError;

  AudioRecorder? _recorder;
  StreamSubscription<Amplitude>? _ampSub;
  String? _currentPath;
  bool _active = false;
  bool _speechDetected = false;
  int _speechFrames = 0;
  DateTime? _speechStartAt;
  DateTime? _silenceStartAt;
  double _noiseFloorLinear = 0.012;

  Future<void> startListeningTurn() async {
    await stopCurrentCapture();
    _recorder ??= AudioRecorder();
    final hasPerm = await _recorder!.hasPermission();
    if (!hasPerm) {
      throw const ApiError(403, 'Mikrofon izni verilmedi.');
    }

    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/cuzdan_cascade_${DateTime.now().millisecondsSinceEpoch}.wav';
    _currentPath = path;
    _active = true;
    _speechDetected = false;
    _speechFrames = 0;
    _speechStartAt = null;
    _silenceStartAt = null;

    await _recorder!.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: _kInputSampleRate,
        numChannels: 1,
      ),
      path: path,
    );

    _ampSub = _recorder!
        .onAmplitudeChanged(const Duration(milliseconds: 110))
        .listen(_onAmplitude);
  }

  void _onAmplitude(Amplitude amp) {
    if (!_active) return;
    // Convert dBFS (-160..0) to linear amplitude (0..1).
    final db = amp.current.isFinite ? amp.current.clamp(-90.0, 0.0) : -90.0;
    final linear = math.pow(10.0, db / 20.0).toDouble();
    final threshold = math.max(0.022, _noiseFloorLinear * 2.8);
    final hasSpeech = linear >= threshold;
    final now = DateTime.now();

    if (!_speechDetected) {
      if (hasSpeech) {
        _speechFrames += 1;
        if (_speechFrames >= 3) {
          _speechDetected = true;
          _speechStartAt = now;
          _silenceStartAt = null;
          onSpeechStarted();
        }
      } else {
        _speechFrames = 0;
        _noiseFloorLinear = _noiseFloorLinear * 0.94 + linear * 0.06;
      }
      return;
    }

    if (hasSpeech) {
      _silenceStartAt = null;
    } else {
      _silenceStartAt ??= now;
      final silenceMs = now.difference(_silenceStartAt!).inMilliseconds;
      final recordedMs = _speechStartAt == null
          ? 0
          : now.difference(_speechStartAt!).inMilliseconds;
      if (silenceMs >= 950 && recordedMs >= 550) {
        _finishUtterance();
      }
    }
  }

  Future<void> _finishUtterance() async {
    if (!_active) return;
    _active = false;
    await _ampSub?.cancel();
    _ampSub = null;

    String? path;
    try {
      path = await _recorder?.stop();
    } catch (_) {
      path = _currentPath;
    }
    final resolved = path ?? _currentPath;
    _currentPath = null;
    if (resolved == null || kIsWeb) {
      onEmptyOrError();
      return;
    }
    final file = File(resolved);
    if (!await file.exists()) {
      onEmptyOrError();
      return;
    }
    final bytes = await file.readAsBytes();
    try {
      await file.delete();
    } catch (_) {}
    if (bytes.length < 4000) {
      onEmptyOrError();
      return;
    }
    onUtteranceFileReady(bytes);
  }

  Future<void> stopCurrentCapture() async {
    _active = false;
    await _ampSub?.cancel();
    _ampSub = null;
    try {
      await _recorder?.cancel();
    } catch (_) {}
    final leftover = _currentPath;
    _currentPath = null;
    if (leftover != null && !kIsWeb) {
      try {
        final f = File(leftover);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
  }

  Future<void> dispose() async {
    await stopCurrentCapture();
    await _recorder?.dispose();
    _recorder = null;
  }
}
