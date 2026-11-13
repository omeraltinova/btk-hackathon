import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../data/api_client.dart';
import '../../data/repositories/coach_repos.dart';
import '../../providers/providers.dart';

/// Provider-backed TTS: POST /api/tts returns a WAV; we cache one blob per
/// message (mirroring the web's audio cache) and play via audioplayers.
class TtsService {
  TtsService(this._ref);

  final Ref _ref;
  final AudioPlayer _player = AudioPlayer();
  final Map<String, Uint8List> _cache = <String, Uint8List>{};
  String? _playingKey;

  /// Play the assistant reply; returns when playback finishes or fails.
  Future<void> speak(String messageKey, String markdown) async {
    final String text = stripMarkdown(markdown);
    if (text.isEmpty) return;
    try {
      if (_playingKey == messageKey) {
        await _player.resume();
        return;
      }
      Uint8List? audio = _cache[messageKey];
      if (audio == null) {
        final MediaRepository repo = _ref.read(mediaRepoProvider);
        try {
          audio = await repo.tts(text);
          _cache[messageKey] = audio;
        } on ApiException {
          return; // Provider TTS unavailable → stay silent (web parity).
        }
      }
      _playingKey = messageKey;
      await _player.stop();
      await _player.play(BytesSource(audio));
    } catch (_) {
      // Audio playback is best-effort; never crash the chat flow.
    }
  }

  Future<void> stop() async {
    _playingKey = null;
    try {
      await _player.stop();
    } catch (_) {}
  }

  /// Strip markdown so the voice reads clean text (mirrors web tts.ts).
  static String stripMarkdown(String content) => content
      .replaceAll(RegExp(r'!\[[^\]]*]\([^)]+\)'), '')
      .replaceAllMapped(
        RegExp(r'\[([^\]]+)]\([^)]+\)'),
        (Match m) => m.group(1) ?? '',
      )
      .replaceAll(RegExp(r'^\s*#{1,6}\s+', multiLine: true), '')
      .replaceAll(RegExp(r'^\s*(?:[-*]|\d+\.)\s+', multiLine: true), '')
      .replaceAll(RegExp(r'[*_`>]'), '')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();

  void dispose() {
    _player.dispose();
  }
}

final Provider<TtsService> ttsProvider = Provider<TtsService>((ref) {
  final TtsService service = TtsService(ref);
  ref.onDispose(service.dispose);
  return service;
});

/// Microphone recorder for the voice coach (STT → chat).
class VoiceRecorderService {
  VoiceRecorderService();

  final AudioRecorder _recorder = AudioRecorder();

  Future<bool> ensurePermission() async {
    return _recorder.hasPermission();
  }

  Future<void> start() async {
    if (!await _recorder.hasPermission()) {
      throw const VoiceException('Mikrofon izni yok.');
    }
    final Directory tmp = await getTemporaryDirectory();
    final String path =
        '${tmp.path}/kayit_${DateTime.now().millisecondsSinceEpoch}.wav';
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 16000,
        numChannels: 1,
      ),
      path: path,
    );
  }

  /// Stop and return the recorded WAV bytes for /api/stt.
  Future<Uint8List?> stopAndReturnBytes() async {
    if (!await _recorder.isRecording()) return null;
    final String? path = await _recorder.stop();
    if (path == null) return null;
    try {
      final File file = File(path);
      if (await file.exists()) return await file.readAsBytes();
      return null;
    } on FileSystemException {
      return null;
    }
  }

  Future<bool> get isRecording => _recorder.isRecording();

  void dispose() => _recorder.dispose();
}
class VoiceException implements Exception {
  const VoiceException(this.message);
  final String message;

  @override
  String toString() => message;
}

final Provider<VoiceRecorderService> voiceRecorderProvider = Provider<VoiceRecorderService>((ref) {
  final VoiceRecorderService service = VoiceRecorderService();
  ref.onDispose(service.dispose);
  return service;
});
