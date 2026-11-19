import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:record/record.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'wav_encoder.dart';

typedef RunCoachTurn = Future<String> Function(String message);

const String _geminiLiveWsBase =
    'wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1alpha.GenerativeService.BidiGenerateContentConstrained';

/// Manages direct Gemini Live bi-directional PCM audio session over WebSocket
/// matching `frontend/lib/live-voice.ts`.
class GeminiLiveVoiceSession {
  GeminiLiveVoiceSession({
    required this.token,
    required this.model,
    required this.voiceName,
    required this.onStatus,
    required this.onError,
    required this.runCoachTurn,
  });

  final String token;
  final String model;
  final String voiceName;
  final void Function(String status) onStatus; // connecting | listening | closed
  final void Function(String message) onError;
  final RunCoachTurn runCoachTurn;

  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _wsSub;
  StreamSubscription<Uint8List>? _micSub;
  StreamSubscription<void>? _playerDoneSub;

  final BytesBuilder _outPcmBuffer = BytesBuilder(copy: false);
  final Queue<Uint8List> _wavPlaybackQueue = Queue<Uint8List>();
  Timer? _flushAudioTimer;
  bool _isPlayingQueue = false;
  bool _closed = false;

  Future<void> start() async {
    onStatus('connecting');
    final allowed = await _recorder.hasPermission();
    if (!allowed) {
      throw Exception('Mikrofon izni verilmedi.');
    }

    final uri = Uri.parse('$_geminiLiveWsBase?access_token=${Uri.encodeComponent(token)}');
    final channel = WebSocketChannel.connect(uri);
    _channel = channel;

    final setupCompleter = Completer<void>();

    _playerDoneSub = _player.onPlayerComplete.listen((_) {
      _isPlayingQueue = false;
      _playNextChunk();
    });

    _wsSub = channel.stream.listen(
      (rawMessage) async {
        try {
          final text = rawMessage is String
              ? rawMessage
              : utf8.decode(rawMessage as List<int>);
          final data = jsonDecode(text);
          if (data is! Map<String, dynamic>) return;

          if (data.containsKey('setupComplete') && !setupCompleter.isCompleted) {
            setupCompleter.complete();
            return;
          }

          if (data['toolCall'] is Map) {
            final calls = (data['toolCall']['functionCalls'] as List?) ?? const [];
            for (final call in calls) {
              if (call is Map && call['name'] == 'continue_coach_turn') {
                final callId = call['id']?.toString() ?? '';
                final args = call['args'];
                final msg = args is Map ? (args['message']?.toString() ?? '') : '';
                unawaited(_handleCoachTurn(callId, msg));
              }
            }
          }

          if (data['serverContent'] is Map) {
            final sc = Map<String, dynamic>.from(data['serverContent'] as Map);
            if (sc['interrupted'] == true) {
              await _clearPlaybackQueue();
            }
            if (sc['modelTurn'] is Map && sc['modelTurn']['parts'] is List) {
              for (final part in (sc['modelTurn']['parts'] as List)) {
                if (part is Map &&
                    part['inlineData'] is Map &&
                    (part['inlineData']['mimeType']?.toString().startsWith('audio/pcm') ?? false)) {
                  final b64 = part['inlineData']['data']?.toString();
                  if (b64 != null && b64.isNotEmpty) {
                    _enqueuePcm24k(base64Decode(b64));
                  }
                }
              }
            }
            if (sc['turnComplete'] == true) {
              _flushOutPcm();
            }
          }
        } catch (err) {
          onError('Canlı ses verisi işlenemedi.');
        }
      },
      onError: (_) {
        if (!setupCompleter.isCompleted) {
          setupCompleter.completeError(Exception('Canlı ses oturumuna bağlanılamadı.'));
        } else if (!_closed) {
          onError('Canlı ses oturumu kesildi.');
        }
      },
      onDone: () {
        if (!setupCompleter.isCompleted) {
          setupCompleter.completeError(Exception('Canlı ses oturumu kapandı.'));
        } else if (!_closed) {
          onStatus('closed');
        }
      },
    );

    final normalizedModel = model.startsWith('models/') ? model : 'models/$model';
    channel.sink.add(
      jsonEncode(<String, dynamic>{
        'setup': <String, dynamic>{
          'model': normalizedModel,
          'generationConfig': <String, dynamic>{
            'responseModalities': ['AUDIO'],
            'speechConfig': <String, dynamic>{
              'voiceConfig': <String, dynamic>{
                'prebuiltVoiceConfig': <String, dynamic>{'voiceName': voiceName},
              },
            },
          },
          'inputAudioTranscription': <String, dynamic>{},
          'outputAudioTranscription': <String, dynamic>{},
          'tools': <Map<String, dynamic>>[
            <String, dynamic>{
              'functionDeclarations': <Map<String, dynamic>>[
                <String, dynamic>{
                  'name': 'continue_coach_turn',
                  'description':
                      'Kullanıcının bütçe, işlem, fiş, abonelik, hedef veya finansal eğitim sorusunu yetkili Cüzdan Koçu ajanına ilet ve sohbet akışına yaz.',
                  'parameters': <String, dynamic>{
                    'type': 'object',
                    'properties': <String, dynamic>{
                      'message': <String, dynamic>{
                        'type': 'string',
                        'description': 'Kullanıcının tam isteği.',
                      },
                    },
                    'required': ['message'],
                  },
                },
              ],
            },
          ],
        },
      }),
    );

    await setupCompleter.future.timeout(
      const Duration(seconds: 12),
      onTimeout: () => throw Exception('Canlı ses oturumu zaman aşımına uğradı.'),
    );

    final micStream = await _recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
      ),
    );
    _micSub = micStream.listen((chunk) {
      if (_closed || chunk.isEmpty) return;
      _channel?.sink.add(
        jsonEncode(<String, dynamic>{
          'realtimeInput': <String, dynamic>{
            'audio': <String, dynamic>{
              'data': base64Encode(chunk),
              'mimeType': 'audio/pcm;rate=16000',
            },
          },
        }),
      );
    });

    onStatus('listening');
  }

  Future<void> _handleCoachTurn(String callId, String message) async {
    try {
      final responseText = await runCoachTurn(message);
      _channel?.sink.add(
        jsonEncode(<String, dynamic>{
          'toolResponse': <String, dynamic>{
            'functionResponses': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': callId,
                'name': 'continue_coach_turn',
                'response': <String, dynamic>{'response': responseText},
              },
            ],
          },
        }),
      );
    } catch (err) {
      _channel?.sink.add(
        jsonEncode(<String, dynamic>{
          'toolResponse': <String, dynamic>{
            'functionResponses': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': callId,
                'name': 'continue_coach_turn',
                'response': <String, dynamic>{'error': err.toString()},
              },
            ],
          },
        }),
      );
    }
  }

  void _enqueuePcm24k(Uint8List pcmBytes) {
    _outPcmBuffer.add(pcmBytes);
    // Buffer ~350ms (24000 * 2 * 0.35 = 16800 bytes) for smooth mobile WAV playback.
    if (_outPcmBuffer.length >= 16800) {
      _flushOutPcm();
    } else {
      _flushAudioTimer ??= Timer(const Duration(milliseconds: 280), _flushOutPcm);
    }
  }

  void _flushOutPcm() {
    _flushAudioTimer?.cancel();
    _flushAudioTimer = null;
    if (_outPcmBuffer.length == 0) return;
    final raw = _outPcmBuffer.takeBytes();
    final wav = wrapPcm16AsWav(raw, sampleRate: 24000, channels: 1);
    _wavPlaybackQueue.addLast(wav);
    if (!_isPlayingQueue) {
      _playNextChunk();
    }
  }

  Future<void> _playNextChunk() async {
    if (_closed || _isPlayingQueue || _wavPlaybackQueue.isEmpty) return;
    _isPlayingQueue = true;
    final wav = _wavPlaybackQueue.removeFirst();
    try {
      await _player.play(BytesSource(wav, mimeType: 'audio/wav'));
    } catch (_) {
      _isPlayingQueue = false;
      if (_wavPlaybackQueue.isNotEmpty) {
        unawaited(_playNextChunk());
      }
    }
  }

  Future<void> _clearPlaybackQueue() async {
    _flushAudioTimer?.cancel();
    _flushAudioTimer = null;
    _outPcmBuffer.clear();
    _wavPlaybackQueue.clear();
    _isPlayingQueue = false;
    try {
      await _player.stop();
    } catch (_) {}
  }

  Future<void> stop() async {
    _closed = true;
    await _micSub?.cancel();
    _micSub = null;
    try {
      await _recorder.stop();
    } catch (_) {}
    await _recorder.dispose();
    await _wsSub?.cancel();
    _wsSub = null;
    try {
      await _channel?.sink.close();
    } catch (_) {}
    _channel = null;
    await _clearPlaybackQueue();
    await _playerDoneSub?.cancel();
    await _player.dispose();
    onStatus('closed');
  }
}

/// Captures WAV audio via PCM16 microphone streaming for `/api/stt` (one-shot mic)
/// and Cascade VAD voice loop (automatic speech detection + trailing silence end).
class VoiceAudioCapture {
  AudioRecorder? _recorder;
  StreamSubscription<Uint8List>? _streamSub;
  BytesBuilder? _recordedPcm;
  bool _isCapturing = false;

  bool get isCapturing => _isCapturing;

  Future<bool> hasPermission() async {
    final rec = _recorder ??= AudioRecorder();
    return rec.hasPermission();
  }

  /// Starts manual microphone capture until `stopAndBuildWav()` is called.
  Future<void> startManualCapture() async {
    await cancel();
    final rec = AudioRecorder();
    _recorder = rec;
    final allowed = await rec.hasPermission();
    if (!allowed) {
      await rec.dispose();
      _recorder = null;
      throw Exception('Mikrofon izni verilmedi.');
    }

    final pcmBuffer = BytesBuilder(copy: false);
    _recordedPcm = pcmBuffer;
    final stream = await rec.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
      ),
    );
    _isCapturing = true;
    _streamSub = stream.listen((chunk) {
      if (_isCapturing && chunk.isNotEmpty) {
        pcmBuffer.add(chunk);
      }
    });
  }

  Future<Uint8List?> stopAndBuildWav() async {
    _isCapturing = false;
    await _streamSub?.cancel();
    _streamSub = null;
    try {
      await _recorder?.stop();
    } catch (_) {}
    await _recorder?.dispose();
    _recorder = null;
    final pcm = _recordedPcm?.takeBytes();
    _recordedPcm = null;
    if (pcm == null || pcm.isEmpty) return null;
    return wrapPcm16AsWav(pcm, sampleRate: 16000, channels: 1);
  }

  /// Starts Cascade VAD capture: calls `onSpeechStart` once sustained voice crosses
  /// adaptive noise threshold, and emits complete WAV upon trailing silence.
  Future<void> startCascadeTurn({
    required void Function() onSpeechStart,
    required void Function(Uint8List wavBytes) onTurnCaptured,
    required void Function(String err) onError,
  }) async {
    await cancel();
    final rec = AudioRecorder();
    _recorder = rec;
    final allowed = await rec.hasPermission();
    if (!allowed) {
      await rec.dispose();
      _recorder = null;
      onError('Mikrofon izni verilmedi.');
      return;
    }

    // Thresholds matching frontend ChatStream.tsx
    const minRms = 0.018;
    const noiseMultiplier = 3.2;
    const noiseAlpha = 0.04;
    const minSpeechFrames = 3;
    const silenceDuration = Duration(milliseconds: 950);
    const minRecordingDuration = Duration(milliseconds: 550);

    var noiseFloor = 0.0;
    var speechFrames = 0;
    var speechStarted = false;
    DateTime? silenceSince;
    DateTime? startedAt;
    final preRoll = Queue<Uint8List>();
    final utteranceBuffer = BytesBuilder(copy: false);

    try {
      final stream = await rec.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
        ),
      );
      _isCapturing = true;
      _streamSub = stream.listen(
        (chunk) async {
          if (!_isCapturing || chunk.isEmpty) return;
          final rms = computePcm16Rms(chunk);

          if (!speechStarted) {
            preRoll.addLast(chunk);
            while (preRoll.length > 6) {
              preRoll.removeFirst();
            }
            noiseFloor = noiseFloor == 0
                ? rms
                : noiseFloor * (1 - noiseAlpha) + rms * noiseAlpha;
            final threshold = noiseFloor * noiseMultiplier > minRms
                ? noiseFloor * noiseMultiplier
                : minRms;

            if (rms >= threshold) {
              speechFrames += 1;
              if (speechFrames >= minSpeechFrames) {
                speechStarted = true;
                startedAt = DateTime.now();
                silenceSince = null;
                for (final pre in preRoll) {
                  utteranceBuffer.add(pre);
                }
                preRoll.clear();
                onSpeechStart();
              }
            } else {
              speechFrames = 0;
            }
          } else {
            utteranceBuffer.add(chunk);
            final threshold = (noiseFloor * 2.2) > (minRms * 0.8)
                ? noiseFloor * 2.2
                : minRms * 0.8;
            final now = DateTime.now();
            if (rms >= threshold) {
              silenceSince = null;
            } else {
              silenceSince ??= now;
              if (now.difference(silenceSince!) >= silenceDuration &&
                  startedAt != null &&
                  now.difference(startedAt!) >= minRecordingDuration) {
                final raw = utteranceBuffer.takeBytes();
                await cancel();
                if (raw.length > 3200) {
                  onTurnCaptured(wrapPcm16AsWav(raw, sampleRate: 16000, channels: 1));
                }
              }
            }
          }
        },
        onError: (_) => onError('Ses akışı okunamadı.'),
      );
    } catch (err) {
      await cancel();
      onError('Mikrofon başlatılamadı.');
    }
  }

  Future<void> cancel() async {
    _isCapturing = false;
    await _streamSub?.cancel();
    _streamSub = null;
    try {
      await _recorder?.stop();
    } catch (_) {}
    await _recorder?.dispose();
    _recorder = null;
    _recordedPcm = null;
  }
}
