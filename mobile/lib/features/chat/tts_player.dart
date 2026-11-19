/// Singleton TTS player — mobile counterpart of the web's `lib/tts.ts`.
///
/// - Fetches WAV bytes through the provider TTS endpoint (callback-injected
///   so no service dependency is hard-wired here) and plays them via
///   just_audio; a new play stops the previous one.
/// - Caches synthesized audio per text.
/// - Falls back to device flutter_tts (tr-TR) when the provider request
///   fails, after stripping markdown from the text.
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

class TtsPlayer {
  TtsPlayer._();

  static final TtsPlayer instance = TtsPlayer._();

  /// Convenience factory so callers can treat it as the singleton.
  factory TtsPlayer() => instance;

  /// True while device playback is running — lets the voice panel switch
  /// from "Yanıt sese çevriliyor" to "Yanıt sesli okunuyor".
  final ValueNotifier<bool> isPlaying = ValueNotifier<bool>(false);

  final Map<String, Uint8List> _cache = {};
  final Map<String, File> _files = {};
  AudioPlayer? _player;
  FlutterTts? _flutterTts;
  bool _fallbackReady = false;
  int _generation = 0;

  /// Plays [text]; [fetch] returns WAV bytes for the provider TTS API.
  Future<void> play(
    String text, {
    required Future<Uint8List> Function(String text) fetch,
  }) async {
    final content = text.trim();
    if (content.isEmpty) return;

    // Invalidate pending fetches as well as playback from the previous turn.
    final generation = ++_generation;
    await _stopPlayback(generation);
    if (generation != _generation) return;

    Uint8List bytes;
    try {
      final cached = _cache[content];
      if (cached != null) {
        bytes = cached;
      } else {
        bytes = await fetch(content);
        if (generation != _generation) return;
        _cache[content] = bytes;
      }
    } catch (_) {
      if (generation == _generation) {
        await _playDeviceFallback(content, generation);
      }
      return;
    }

    try {
      final file = await _tempFileFor(content, bytes);
      if (generation != _generation) return;
      final player = _player ??= AudioPlayer();
      await player.setFilePath(file.path);
      if (generation != _generation) return;
      isPlaying.value = true;
      await player.play();
    } catch (_) {
      if (generation == _generation) {
        await _playDeviceFallback(content, generation);
      }
    } finally {
      if (generation == _generation) isPlaying.value = false;
    }
  }

  Future<void> stop() => _stopPlayback(++_generation);

  Future<void> _stopPlayback(int generation) async {
    try {
      await _player?.stop();
    } catch (_) {}
    try {
      await _flutterTts?.stop();
    } catch (_) {}
    if (generation == _generation) isPlaying.value = false;
  }

  Future<void> dispose() async {
    await stop();
    try {
      await _player?.dispose();
    } catch (_) {}
    _player = null;
    _cache.clear();
    _files.clear();
  }

  Future<File> _tempFileFor(String content, Uint8List bytes) async {
    final existing = _files[content];
    if (existing != null && existing.existsSync()) return existing;
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/tts-${content.hashCode.abs()}.wav');
    if (!file.existsSync()) {
      await file.writeAsBytes(bytes, flush: true);
    }
    _files[content] = file;
    return file;
  }

  Future<void> _playDeviceFallback(String content, int generation) async {
    final speech = speechTextFromMarkdown(content);
    if (speech.isEmpty) return;
    try {
      final tts = _flutterTts ??= FlutterTts();
      if (!_fallbackReady) {
        await tts.setLanguage('tr-TR');
        if (generation != _generation) return;
        await tts.awaitSpeakCompletion(true);
        if (generation != _generation) return;
        _fallbackReady = true;
      }
      if (generation != _generation) return;
      isPlaying.value = true;
      await tts.speak(speech);
    } catch (_) {
      // Device synthesis unavailable — nothing else to try.
    } finally {
      if (generation == _generation) isPlaying.value = false;
    }
  }

  /// Strips markdown for speech synthesis (port of `speechTextFromMarkdown`).
  static String speechTextFromMarkdown(String content) => content
      .replaceAll(RegExp(r'!\[[^\]]*\]\([^)]+\)'), '')
      .replaceAllMapped(
        RegExp(r'\[([^\]]+)\]\([^)]+\)'),
        (match) => match[1] ?? '',
      )
      .replaceAll(RegExp(r'^\s*#{1,6}\s+', multiLine: true), '')
      .replaceAll(RegExp(r'^\s*(?:[-*]|\d+\.)\s+', multiLine: true), '')
      .replaceAll(RegExp(r'[*_`>]'), '')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

/// Global singleton used across the chat feature.
final ttsPlayer = TtsPlayer.instance;
