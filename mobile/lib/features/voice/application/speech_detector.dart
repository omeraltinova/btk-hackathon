import 'dart:math' as math;

// Thresholds mirror CASCADE_* in frontend/components/ChatStream.tsx. Frames are
// 32 ms of 16 kHz mono audio, so counts are frames and durations are milliseconds.
const int kVadFrameMs = 32;
const int kVadFrameSamples = 512;
const double kVadMinRms = 0.018;
const double kVadNoiseMultiplier = 3.2;
const double kVadNoiseAlpha = 0.04;
const int kVadMinSpeechFrames = 4;
const int kVadSilenceMs = 950;
const int kVadMinRecordingMs = 550;
const int kVadMinVoicedFrames = 8;
const int kVadMaxRecordingMs = 60000;
const int kVadPreRollMs = 300;

enum VadSignal { none, speechStarted, speechEnded }

/// Adaptive noise-floor voice activity detector over per-frame RMS values.
/// Pure Dart: it never touches the microphone, so it can be unit tested.
class SpeechDetector {
  double _noiseFloor = 0;
  int _leadingFrames = 0;
  bool _speaking = false;
  int _silenceMs = 0;
  int _elapsedMs = 0;
  int _voicedFrames = 0;
  int _lastVoicedFrames = 0;

  /// True when the last finished utterance has enough voiced frames to be sent.
  /// Shorter bursts (coughs, clicks) are dropped without calling the STT API.
  bool get lastUtteranceIsValid => _lastVoicedFrames >= kVadMinVoicedFrames;

  VadSignal push(double rms) {
    final threshold = math.max(kVadMinRms, _noiseFloor * kVadNoiseMultiplier);
    final hasSpeech = rms >= threshold;
    var signal = VadSignal.none;
    if (_speaking) {
      _elapsedMs += kVadFrameMs;
      if (hasSpeech) {
        _silenceMs = 0;
        _voicedFrames++;
      } else {
        _silenceMs += kVadFrameMs;
      }
      final endedBySilence = _silenceMs >= kVadSilenceMs && _elapsedMs >= kVadMinRecordingMs;
      if (endedBySilence || _elapsedMs >= kVadMaxRecordingMs) {
        signal = VadSignal.speechEnded;
        _lastVoicedFrames = _voicedFrames;
        _resetUtterance();
      }
    } else if (hasSpeech) {
      _leadingFrames++;
      if (_leadingFrames >= kVadMinSpeechFrames) {
        _speaking = true;
        _voicedFrames = _leadingFrames;
        _elapsedMs = _leadingFrames * kVadFrameMs;
        _silenceMs = 0;
        signal = VadSignal.speechStarted;
      }
    } else {
      _leadingFrames = 0;
    }
    if (!hasSpeech) {
      _noiseFloor = _noiseFloor == 0
          ? rms
          : _noiseFloor * (1 - kVadNoiseAlpha) + rms * kVadNoiseAlpha;
    }
    return signal;
  }

  /// Forgets the current utterance but keeps the learned noise floor.
  void resetUtterance() => _resetUtterance();

  /// Starts a new capture session: the noise floor is learned again.
  void reset() {
    _noiseFloor = 0;
    _resetUtterance();
  }

  void _resetUtterance() {
    _speaking = false;
    _leadingFrames = 0;
    _silenceMs = 0;
    _elapsedMs = 0;
    _voicedFrames = 0;
  }
}
