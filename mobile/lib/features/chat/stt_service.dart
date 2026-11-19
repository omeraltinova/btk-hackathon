/// Speech-to-text service — recorder (record package, m4a/AAC-LC) plus an
/// on-device fallback recognizer (speech_to_text) used when the provider
/// STT endpoint fails, mirroring the web's SpeechRecognition fallback.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Turkish mic/permission error messages (exact web strings).
class SttException implements Exception {
  final String message;
  const SttException(this.message);

  @override
  String toString() => message;
}

class SttRecording {
  final Uint8List bytes;
  final String filename;
  final String contentType;

  const SttRecording({
    required this.bytes,
    required this.filename,
    required this.contentType,
  });
}

class SttService {
  static const micStartError = 'Mikrofon kaydı başlatılamadı.';
  static const unsupportedError = 'Bu cihaz sesli giriş desteklemiyor.';

  final AudioRecorder _recorder = AudioRecorder();
  final StreamController<double> _amplitudeCtrl =
      StreamController<double>.broadcast();
  StreamSubscription<Amplitude>? _amplitudePump;

  SpeechToText? _speech;
  bool _recording = false;
  String? _path;

  /// Shared singleton — both the push-to-talk composer and the voice panel
  /// go through the same recorder so they never fight over the microphone.
  static final SttService instance = SttService();

  bool get isRecording => _recording;

  /// Amplitude stream in dBFS while recording (negative values, 0 = loudest).
  /// Broadcast because the record package exposes a single-subscription
  /// stream that must be pumped once and re-listened across turns.
  Stream<double> get amplitudeStream {
    _amplitudePump ??= _recorder
        .onAmplitudeChanged(const Duration(milliseconds: 100))
        .listen(
          (amplitude) => _amplitudeCtrl.add(amplitude.current),
          onError: (Object error) => _amplitudeCtrl.addError(error),
        );
    return _amplitudeCtrl.stream;
  }

  /// Starts a new m4a (AAC-LC) recording in the temp directory.
  /// Throws [SttException] with a Turkish message on permission failures.
  Future<void> startRecording() async {
    if (_recording) return;
    var permitted = false;
    try {
      // hasPermission() requests the permission when not yet granted.
      permitted = await _recorder.hasPermission();
    } catch (_) {
      throw const SttException(unsupportedError);
    }
    if (!permitted) {
      throw const SttException(micStartError);
    }
    try {
      final dir = await getTemporaryDirectory();
      _path =
          '${dir.path}/ses-kaydi-${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: _path!,
      );
      _recording = true;
    } catch (_) {
      _path = null;
      throw const SttException(micStartError);
    }
  }

  /// Stops the recording and reads the captured audio.
  /// Returns null when nothing usable was recorded.
  Future<SttRecording?> stopRecording() async {
    if (!_recording) return null;
    _recording = false;
    final expected = _path;
    _path = null;
    try {
      final path = await _recorder.stop();
      final file = File(path ?? expected ?? '');
      if (!await file.exists()) return null;
      try {
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty) return null;
        return SttRecording(
          bytes: bytes,
          filename: 'ses-kaydi.m4a',
          contentType: 'audio/mp4',
        );
      } finally {
        await file.delete();
      }
    } catch (_) {
      return null;
    }
  }

  /// Stops and discards the current recording.
  Future<void> cancelRecording() async {
    if (!_recording) return;
    _recording = false;
    _path = null;
    try {
      await _recorder.cancel();
    } catch (_) {}
  }

  /// On-device single-shot recognition (tr_TR) — provider STT fallback.
  /// Returns null when the device recognizer is unavailable or fails.
  Future<String?> recognizeOnDevice() async {
    final speech = _speech ??= SpeechToText();
    var available = false;
    try {
      available = await speech.initialize();
    } catch (_) {
      available = false;
    }
    if (!available) return null;

    final completer = Completer<String?>();
    try {
      await speech.listen(
        onResult: (event) {
          if (event.finalResult && !completer.isCompleted) {
            completer.complete(event.recognizedWords);
          }
        },
        listenOptions: SpeechListenOptions(
          localeId: 'tr_TR',
          partialResults: false,
        ),
      );
    } catch (_) {
      return null;
    }

    const timeout = Duration(seconds: 15);
    final result = await completer.future.timeout(
      timeout,
      onTimeout: () => null,
    );
    try {
      await speech.stop();
    } catch (_) {}
    if (!completer.isCompleted) {
      completer.complete(null);
    }
    return result;
  }

  Future<void> dispose() async {
    await _amplitudePump?.cancel();
    _amplitudePump = null;
    await _amplitudeCtrl.close();
    _recording = false;
    _path = null;
    try {
      await _recorder.dispose();
    } catch (_) {}
  }
}

/// Shared recorder instance used by the chat composer and voice panel.
final sttService = SttService.instance;
