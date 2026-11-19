import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

const _toolName = 'continue_coach_turn';
const _endpoint =
    'wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1alpha.GenerativeService.BidiGenerateContentConstrained';
const _instruction = '''Sen Cüzdan Koçu'nun gerçek zamanlı ses katmanısın.
- Her kullanıcı turunda önce continue_coach_turn aracını çağır.
- Kullanıcının söylediğini Türkçe, anlamı bozmadan "message" alanına yaz.
- Finansal veri, hesaplama, tavsiye, hedef, rapor veya uygulama durumu hakkında kendi başına cevap verme.
- Araçtan dönen "assistant_text" metnini doğal Türkçe ile seslendir; içerik ekleme, kapsam genişletme.
- Araç bir onay istediğini söylerse bunu açıkça aktar; işlemi onaylanmış gibi sunma.
- Kısa selamlaşmalar dahil tüm turları araç üzerinden geçir ki sohbet geçmişi korunabilsin.''';

/// PCM16 mono data in a WAV container, for the platform audio player.
Uint8List livePcmToWav(Uint8List pcm) {
  final out = Uint8List(44 + pcm.length);
  final data = ByteData.sublistView(out);
  void tag(int offset, String value) =>
      out.setRange(offset, offset + 4, ascii.encode(value));
  tag(0, 'RIFF');
  data.setUint32(4, 36 + pcm.length, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, 24000, Endian.little);
  data.setUint32(28, 48000, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  data.setUint32(40, pcm.length, Endian.little);
  out.setRange(44, out.length, pcm);
  return out;
}

Map<String, Object> liveSetup(String model, String voice) => {
  'setup': {
    'model': 'models/$model',
    'generationConfig': {
      'responseModalities': ['AUDIO'],
      'speechConfig': {
        'voiceConfig': {
          'prebuiltVoiceConfig': {'voiceName': voice},
        },
      },
    },
    'inputAudioTranscription': {},
    'outputAudioTranscription': {},
    'systemInstruction': {
      'parts': [
        {'text': _instruction},
      ],
    },
    'tools': [
      {
        'functionDeclarations': [
          {
            'name': _toolName,
            'description':
                "Current authenticated user's voice turn must be delegated to the existing scoped finance coach.",
            'parameters': {
              'type': 'OBJECT',
              'properties': {
                'message': {
                  'type': 'STRING',
                  'description':
                      "The user's spoken Turkish message, preserving intent.",
                },
              },
              'required': ['message'],
            },
          },
        ],
      },
    ],
  },
};

/// Platform adapters keep the live protocol independent of audio plugins.
abstract interface class LiveAudioInput {
  Future<bool> hasPermission();
  Future<Stream<Uint8List>> start();
  Future<void> dispose();
}

class _RecordInput implements LiveAudioInput {
  final _recorder = AudioRecorder();
  @override
  Future<bool> hasPermission() => _recorder.hasPermission();
  @override
  Future<Stream<Uint8List>> start() => _recorder.startStream(
    const RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: 16000,
      numChannels: 1,
      echoCancel: true,
      noiseSuppress: true,
      autoGain: true,
    ),
  );
  @override
  Future<void> dispose() => _recorder.dispose();
}

abstract interface class LiveAudioOutput {
  Future<void> setFilePath(String path);
  Future<void> play();
  Future<void> stop();
  Future<void> dispose();
}

class _JustAudioOutput implements LiveAudioOutput {
  final _player = AudioPlayer();
  @override
  Future<void> setFilePath(String path) async {
    await _player.setFilePath(path);
  }

  @override
  Future<void> play() => _player.play();
  @override
  Future<void> stop() => _player.stop();
  @override
  Future<void> dispose() => _player.dispose();
}

/// Live only transports audio; the authenticated backend coach handles every
/// finance turn and remains the sole authority for tools and approvals.
class LiveVoiceSession {
  LiveVoiceSession({
    required this.token,
    required this.model,
    required this.voice,
    required this.delegate,
    required this.onFailure,
    LiveAudioInput? input,
    LiveAudioOutput? output,
    Future<WebSocket> Function(Uri uri)? connect,
    Future<Directory> Function()? temporaryDirectory,
  }) : _recorder = input ?? _RecordInput(),
       _player = output ?? _JustAudioOutput(),
       _connect = connect ?? _connectWebSocket,
       _temporaryDirectory = temporaryDirectory ?? getTemporaryDirectory;

  static Future<WebSocket> _connectWebSocket(Uri uri) =>
      WebSocket.connect(uri.toString());
  final String token;
  final String model;
  final String voice;
  final Future<String> Function(String) delegate;
  final void Function() onFailure;
  final LiveAudioInput _recorder;
  final LiveAudioOutput _player;
  final Future<WebSocket> Function(Uri uri) _connect;
  final Future<Directory> Function() _temporaryDirectory;
  final _chunks = Queue<Uint8List>();
  WebSocket? _socket;
  StreamSubscription<Uint8List>? _microphone;
  Completer<void>? _ready;
  bool _closed = false;
  bool _failed = false;
  bool _playing = false;
  bool _muted = false;
  bool _started = false;
  int _playGeneration = 0;
  Future<void>? _closing;

  Future<void> start() async {
    if (!await _recorder.hasPermission()) {
      throw StateError('Mikrofon izni gerekli.');
    }
    if (_closed) throw StateError('Oturum kapandı.');
    final uri = Uri.parse(
      _endpoint,
    ).replace(queryParameters: {'access_token': token});
    _socket = await _connect(uri).timeout(const Duration(seconds: 15));
    if (_closed) {
      await _socket?.close();
      throw StateError('Oturum kapandı.');
    }
    _ready = Completer<void>();
    _socket!.listen(_receive, onError: (_) => _fail(), onDone: _fail);
    _send(liveSetup(model, voice));
    await _ready!.future.timeout(const Duration(seconds: 15));
    if (_closed || _failed) throw StateError('Oturum kapandı.');
    final audio = await _recorder.start();
    if (_closed || _failed) {
      await audio.listen((_) {}).cancel();
      throw StateError('Oturum kapandı.');
    }
    _microphone = audio.listen((bytes) {
      if (!_muted && !_closed && !_failed) {
        _send({
          'realtimeInput': {
            'audio': {
              'data': base64Encode(bytes),
              'mimeType': 'audio/pcm;rate=16000',
            },
          },
        });
      }
    }, onError: (_) => _fail());
    if (_closed || _failed) throw StateError('Oturum kapandı.');
    _started = true;
  }

  void _send(Object message) {
    if (!_closed && !_failed && _socket?.readyState == WebSocket.open) {
      _socket!.add(jsonEncode(message));
    }
  }

  void _receive(dynamic raw) {
    if (_closed || _failed) return;
    try {
      final decoded = jsonDecode(
        raw is String ? raw : utf8.decode(raw as List<int>),
      );
      if (decoded is! Map<String, dynamic>) return;
      if (decoded.containsKey('error')) {
        _fail();
        return;
      }
      if (decoded.containsKey('setupComplete') &&
          !(_ready?.isCompleted ?? true)) {
        _ready!.complete();
      }
      final content = decoded['serverContent'];
      if (content is Map<String, dynamic>) {
        if (content['interrupted'] == true) unawaited(stopPlayback());
        final turn = content['modelTurn'];
        final parts = turn is Map ? turn['parts'] : null;
        if (parts is List) {
          for (final part in parts) {
            final inline = part is Map ? part['inlineData'] : null;
            final audio = inline is Map ? inline['data'] : null;
            if (audio is String) _chunks.add(base64Decode(audio));
          }
          unawaited(_playChunks());
        }
      }
      final toolCall = decoded['toolCall'];
      final calls = toolCall is Map ? toolCall['functionCalls'] : null;
      if (calls is List) unawaited(_handleCalls(calls));
    } catch (_) {
      _fail();
    }
  }

  Future<void> _handleCalls(List<dynamic> calls) async {
    final responses = <Map<String, dynamic>>[];
    for (final call in calls) {
      if (_closed) return;
      if (call is! Map) continue;
      final name = call['name'];
      final args = call['args'];
      final message = args is Map ? args['message'] : null;
      Map<String, String> response;
      if (name != _toolName || message is! String || message.trim().isEmpty) {
        response = {'error': 'Kullanıcı mesajı anlaşılamadı.'};
      } else {
        try {
          final answer = await delegate(message.trim());
          response = {'assistant_text': answer};
        } catch (_) {
          response = {'error': 'Koç yanıtı hazırlanamadı.'};
        }
      }
      responses.add({
        'id': call['id'],
        'name': name ?? _toolName,
        'response': response,
      });
    }
    if (responses.isNotEmpty) {
      _send({
        'toolResponse': {'functionResponses': responses},
      });
    }
  }

  Future<void> _playChunks() async {
    if (_playing || _closed || _failed) return;
    _playing = true;
    final generation = _playGeneration;
    try {
      final dir = await _temporaryDirectory();
      while (!_closed &&
          !_failed &&
          generation == _playGeneration &&
          _chunks.isNotEmpty) {
        final file = File(
          '${dir.path}/live-${DateTime.now().microsecondsSinceEpoch}.wav',
        );
        try {
          await file.writeAsBytes(livePcmToWav(_chunks.removeFirst()));
          if (_closed || generation != _playGeneration) break;
          await _player.setFilePath(file.path);
          if (_closed || generation != _playGeneration) break;
          await _player.play();
        } finally {
          if (await file.exists()) await file.delete();
        }
      }
    } catch (_) {
      if (!_closed && generation == _playGeneration) _fail();
    } finally {
      _playing = false;
      if (!_closed && !_failed && _chunks.isNotEmpty) unawaited(_playChunks());
    }
  }

  Future<void> stopPlayback() async {
    _playGeneration++;
    _chunks.clear();
    try {
      await _player.stop();
    } catch (_) {
      if (!_closed) _fail();
    }
  }

  void setMuted(bool muted) => _muted = muted;

  void _fail() {
    if (_closed || _failed) return;
    _failed = true;
    if (!(_ready?.isCompleted ?? true)) {
      _ready!.completeError(StateError('Bağlantı kesildi.'));
    }
    if (_started) onFailure();
  }

  Future<void> close() => _closing ??= _close();

  Future<void> _close() async {
    if (_closed) return;
    _send({
      'realtimeInput': {'audioStreamEnd': true},
    });
    _closed = true;
    if (!(_ready?.isCompleted ?? true)) {
      _ready!.completeError(StateError('Oturum kapandı.'));
    }
    try {
      await _microphone?.cancel();
    } catch (_) {}
    try {
      await _recorder.dispose();
    } catch (_) {}
    await stopPlayback();
    try {
      await _player.dispose();
    } catch (_) {}
    try {
      await _socket?.close();
    } catch (_) {}
  }
}
