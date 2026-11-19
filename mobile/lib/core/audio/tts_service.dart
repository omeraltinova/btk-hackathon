import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

import '../network/api_client.dart';
import 'wav_encoder.dart';

/// Plays coach replies aloud using `/api/tts` WAV synthesis with an LRU/FIFO cache
/// matching `frontend/lib/tts.ts`.
class TtsService {
  TtsService(this._api);

  final ApiClient _api;
  final AudioPlayer _player = AudioPlayer();
  final LinkedHashMap<String, Uint8List> _cache = LinkedHashMap<String, Uint8List>();
  static const int _maxCacheEntries = 20;

  Completer<void>? _activePlayback;
  int _playbackToken = 0;

  Future<void> stop() async {
    _playbackToken += 1;
    final active = _activePlayback;
    _activePlayback = null;
    try {
      await _player.stop();
    } catch (_) {}
    if (active != null && !active.isCompleted) {
      active.complete();
    }
  }

  Future<void> speak(
    String rawText, {
    VoidCallback? onPlaybackStart,
  }) async {
    final prepared = prepareTtsText(rawText);
    if (prepared.isEmpty) return;

    await stop();
    final myToken = _playbackToken;

    Uint8List? audioBytes = _cache[prepared];
    if (audioBytes == null) {
      audioBytes = await _api.downloadBytes(
        '/api/tts',
        method: 'POST',
        body: <String, dynamic>{'text': prepared},
      );
      if (_cache.length >= _maxCacheEntries) {
        _cache.remove(_cache.keys.first);
      }
      _cache[prepared] = audioBytes;
    }

    if (myToken != _playbackToken) return;

    final completer = Completer<void>();
    _activePlayback = completer;

    late StreamSubscription<void> doneSub;
    doneSub = _player.onPlayerComplete.listen((_) {
      doneSub.cancel();
      if (_activePlayback == completer && !completer.isCompleted) {
        _activePlayback = null;
        completer.complete();
      }
    });

    onPlaybackStart?.call();
    try {
      await _player.play(BytesSource(audioBytes, mimeType: 'audio/wav'));
      await completer.future;
    } catch (err) {
      await doneSub.cancel();
      if (_activePlayback == completer) _activePlayback = null;
      rethrow;
    }
  }

  Future<void> dispose() async {
    await stop();
    await _player.dispose();
  }
}

typedef VoidCallback = void Function();
