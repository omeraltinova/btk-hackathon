import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import 'voice_providers.dart';

enum TtsPlaybackPhase { idle, loading, playing }

class TtsPlaybackState {
  const TtsPlaybackState({this.messageId, this.phase = TtsPlaybackPhase.idle});

  final String? messageId;
  final TtsPlaybackPhase phase;
}

class _TtsClip {
  const _TtsClip({required this.text, required this.path});

  final String text;
  final Future<String> path;
}

final ttsPlaybackProvider = NotifierProvider<TtsPlaybackController, TtsPlaybackState>(
  TtsPlaybackController.new,
);

/// Plays provider TTS (`POST /api/tts`) for assistant messages. One player serves every
/// SpeakButton and the voice session, so only one reply plays at a time. Audio is
/// memoized per message id: replaying a message never calls the provider again.
class TtsPlaybackController extends Notifier<TtsPlaybackState> {
  AudioPlayer? _player;
  final Map<String, _TtsClip> _clips = <String, _TtsClip>{};
  int _request = 0;
  int _fileSequence = 0;

  @override
  TtsPlaybackState build() {
    ref.onDispose(_dispose);
    return const TtsPlaybackState();
  }

  /// SpeakButton toggle: stops when this message is already playing, otherwise plays it.
  Future<void> toggle(String messageId, String text) async {
    if (state.messageId == messageId && state.phase != TtsPlaybackPhase.idle) {
      await stop();
      return;
    }
    await playClip(messageId, text);
  }

  /// Plays the clip for [messageId]. The future completes when playback ends, is
  /// stopped, or is replaced by another clip. Provider errors are rethrown.
  Future<void> playClip(String messageId, String text, {void Function()? onStarted}) async {
    final content = text.trim();
    final request = ++_request;
    await _halt();
    if (content.isEmpty) {
      state = const TtsPlaybackState();
      return;
    }
    state = TtsPlaybackState(messageId: messageId, phase: TtsPlaybackPhase.loading);
    try {
      final path = await _clipPath(messageId, content);
      if (request != _request) return;
      final player = _player ??= AudioPlayer();
      await player.setFilePath(path);
      if (request != _request) return;
      state = TtsPlaybackState(messageId: messageId, phase: TtsPlaybackPhase.playing);
      onStarted?.call();
      await player.play();
    } catch (_) {
      if (request == _request) state = const TtsPlaybackState();
      rethrow;
    }
    if (request == _request) state = const TtsPlaybackState();
  }

  /// Stops the current clip. Any pending [playClip] completes without an error.
  Future<void> stop() async {
    _request++;
    state = const TtsPlaybackState();
    await _halt();
  }

  Future<void> _halt() async {
    final player = _player;
    if (player == null) return;
    await player.stop();
  }

  Future<String> _clipPath(String messageId, String text) {
    final cached = _clips[messageId];
    if (cached != null && cached.text == text) return cached.path;
    final path = _synthesize(text);
    _clips[messageId] = _TtsClip(text: text, path: path);
    return path.catchError((Object error, StackTrace stackTrace) {
      // A failed request is not memoized, so the next tap calls the provider again.
      if (identical(_clips[messageId]?.path, path)) _clips.remove(messageId);
      Error.throwWithStackTrace(error, stackTrace);
    });
  }

  Future<String> _synthesize(String text) async {
    final audio = await ref.read(voiceRepositoryProvider).synthesize(text);
    final directory = await getTemporaryDirectory();
    final folder = Directory('${directory.path}/cuzdan-kocu-tts');
    await folder.create(recursive: true);
    _fileSequence++;
    final file = File('${folder.path}/reply-$_fileSequence.wav');
    await file.writeAsBytes(audio, flush: true);
    return file.path;
  }

  void _dispose() {
    _request++;
    final player = _player;
    _player = null;
    if (player != null) unawaited(player.dispose());
  }
}
