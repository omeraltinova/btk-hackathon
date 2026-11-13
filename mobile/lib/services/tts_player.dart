import 'dart:io';

import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import 'api_service.dart';

/// Provider-backed read-aloud with a local file cache.
///
/// Mirrors the web `/api/tts` flow: the backend returns WAV bytes, the app
/// plays them through `just_audio`. Repeated messages reuse the cached file.
class TtsPlayer {
  final AudioPlayer _player = AudioPlayer();
  final Map<String, String> _cache = <String, String>{};
  String? _activeText;

  bool get isPlaying => _player.playing;
  String? get activeText => _activeText;

  Future<void> speak(String text, ApiService api) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    await stop();
    try {
      final path = _cache[clean] ?? await _writeFile(clean, api);
      _cache[clean] = path;
      _activeText = clean;
      await _player.setFilePath(path);
      await _player.play();
    } catch (_) {
      _activeText = null;
    }
  }

  Future<String> _writeFile(String text, ApiService api) async {
    final bytes = await api.synthesize(text);
    final directory = await getTemporaryDirectory();
    final file = File(
      '${directory.path}/cuzdan_tts_${text.hashCode.abs()}.wav',
    );
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  Future<void> stop() async {
    _activeText = null;
    try {
      await _player.stop();
    } catch (_) {
      // Player may not be initialized yet.
    }
  }

  Future<void> dispose() async {
    await _player.dispose();
  }
}
