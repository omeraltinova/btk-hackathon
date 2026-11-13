import 'dart:async';
import 'dart:typed_data';

import 'package:record/record.dart';

import '../data/pcm_wav.dart';
import '../data/voice_failure.dart';
import 'speech_detector.dart';

const int _kFrameBytes = kVadFrameSamples * 2;
const int _kPreRollBytes = kVadPreRollMs * kVoiceSampleRate ~/ 1000 * 2;

/// Raw 16 kHz mono PCM capture. The cascade loop and Gemini Live share this config.
const RecordConfig kVoicePcmConfig = RecordConfig(
  encoder: AudioEncoder.pcm16bits,
  sampleRate: kVoiceSampleRate,
  numChannels: 1,
  noiseSuppress: true,
);

/// Continuous microphone capture for the cascade loop. Streams PCM from the recorder,
/// runs [SpeechDetector] on 32 ms frames and reports one finished utterance at a time.
/// The stream is closed between utterances, so the mic is off while the coach answers.
class CascadeCapture {
  CascadeCapture({
    required this.recorder,
    required this.onSpeechStarted,
    required this.onUtterance,
    required this.onDiscarded,
    required this.onFailure,
  });

  final AudioRecorder recorder;
  final void Function() onSpeechStarted;
  final void Function(Uint8List pcm) onUtterance;

  /// A burst that was too short to send. Capture keeps running.
  final void Function() onDiscarded;
  final void Function() onFailure;
  final SpeechDetector _detector = SpeechDetector();
  final BytesBuilder _pending = BytesBuilder();
  final List<Uint8List> _preRoll = <Uint8List>[];
  int _preRollBytes = 0;
  BytesBuilder? _utterance;
  StreamSubscription<Uint8List>? _subscription;

  /// Bumped by [stop] so a start that is still in flight cancels itself.
  int _token = 0;

  /// Opens the microphone. Throws [VoiceFailure] when recording is not possible.
  Future<void> begin() async {
    if (_subscription != null) return;
    final token = ++_token;
    if (!await recorder.hasPermission()) throw const VoiceFailure(kMicStartFailure);
    if (token != _token) return;
    final Stream<Uint8List> stream;
    try {
      stream = await recorder.startStream(kVoicePcmConfig);
    } catch (_) {
      throw const VoiceFailure(kMicStartFailure);
    }
    if (token != _token) {
      await recorder.stop().catchError((Object _) => null);
      return;
    }
    _detector.reset();
    _subscription = stream.listen(
      _handleChunk,
      onError: _handleStreamError,
      onDone: _handleStreamDone,
      cancelOnError: true,
    );
  }

  /// Closes the microphone and discards any partial utterance.
  Future<void> stop() async {
    _token++;
    _utterance = null;
    _pending.clear();
    _preRoll.clear();
    _preRollBytes = 0;
    _detector.resetUtterance();
    final subscription = _subscription;
    _subscription = null;
    if (subscription == null) return;
    await subscription.cancel();
    await recorder.stop().catchError((Object _) => null);
  }

  void dispose() => unawaited(stop());

  void _handleChunk(Uint8List chunk) {
    _pending.add(chunk);
    if (_pending.length < _kFrameBytes) return;
    final bytes = _pending.takeBytes();
    var offset = 0;
    while (_subscription != null && bytes.lengthInBytes - offset >= _kFrameBytes) {
      _handleFrame(Uint8List.sublistView(bytes, offset, offset + _kFrameBytes));
      offset += _kFrameBytes;
    }
    if (_subscription != null && offset < bytes.lengthInBytes) {
      _pending.add(Uint8List.sublistView(bytes, offset));
    }
  }

  void _handleFrame(Uint8List frame) {
    final signal = _detector.push(pcm16Rms(frame));
    if (signal == VadSignal.speechStarted) {
      // Start from the pre-roll so the first syllables are not clipped.
      final started = BytesBuilder();
      for (final chunk in _preRoll) {
        started.add(chunk);
      }
      _preRoll.clear();
      _preRollBytes = 0;
      _utterance = started;
      onSpeechStarted();
    }
    final utterance = _utterance;
    if (utterance != null) {
      utterance.add(frame);
    } else {
      _rememberPreRoll(frame);
    }
    if (signal == VadSignal.speechEnded) _completeUtterance();
  }

  void _rememberPreRoll(Uint8List frame) {
    _preRoll.add(frame);
    _preRollBytes += frame.lengthInBytes;
    while (_preRollBytes > _kPreRollBytes && _preRoll.isNotEmpty) {
      _preRollBytes -= _preRoll.removeAt(0).lengthInBytes;
    }
  }

  /// Too-short bursts are dropped without an STT call and capture keeps running.
  void _completeUtterance() {
    final utterance = _utterance;
    _utterance = null;
    if (utterance == null) return;
    if (!_detector.lastUtteranceIsValid) {
      onDiscarded();
      return;
    }
    final pcm = utterance.takeBytes();
    unawaited(stop());
    onUtterance(pcm);
  }

  void _handleStreamError(Object error, StackTrace stackTrace) => _fail();

  void _handleStreamDone() => _fail();

  void _fail() {
    if (_subscription == null) return;
    unawaited(stop());
    onFailure();
  }
}
