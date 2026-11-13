import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Microphone capture for `/api/stt`.
///
/// Records AAC/M4A, which both OpenRouter (chirp-3) and the direct Gemini path
/// accept (Gemini normalizes unsupported containers server-side).
class VoiceRecorder {
  final AudioRecorder _recorder = AudioRecorder();
  String? _path;

  bool get isRecording => _path != null;

  Future<bool> start() async {
    try {
      if (!await _recorder.hasPermission()) return false;
      final directory = await getTemporaryDirectory();
      final path =
          '${directory.path}/cuzdan_ses_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 96000,
          sampleRate: 44100,
          numChannels: 1,
        ),
        path: path,
      );
      _path = path;
      return true;
    } catch (_) {
      _path = null;
      return false;
    }
  }

  Future<Uint8List?> stop() async {
    final path = _path;
    _path = null;
    if (path == null) return null;
    try {
      final result = await _recorder.stop();
      final file = File(result ?? path);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      return null;
    }
  }

  Future<void> cancel() async {
    _path = null;
    try {
      await _recorder.cancel();
    } catch (_) {
      // Recorder may already be stopped.
    }
  }

  Future<void> dispose() => _recorder.dispose();
}
