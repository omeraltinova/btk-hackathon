import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_pcm_sound/flutter_pcm_sound.dart';
import 'package:record/record.dart' hide IosAudioCategory;
import 'package:web_socket_channel/web_socket_channel.dart';

import 'package:cuzdan_kocu/core/models/json_readers.dart';

import '../data/gemini_live_protocol.dart';
import '../data/voice_failure.dart';
import 'cascade_capture.dart';

const Duration _kSocketReadyTimeout = Duration(seconds: 10);

/// One Gemini Live session: WebSocket transport, 16 kHz PCM microphone upload and
/// 24 kHz PCM playback. The model delegates every coach turn through [coachTurn],
/// which goes through the existing chat stream, so tools and approvals are unchanged.
class GeminiLiveSession {
  GeminiLiveSession({
    required this.token,
    required this.model,
    required this.voiceName,
    required this.recorder,
    required this.coachTurn,
    required this.onDropped,
  });

  final String token;
  final String model;
  final String voiceName;
  final AudioRecorder recorder;
  final Future<String> Function(String message) coachTurn;

  /// Called once when the connection or microphone fails while the session is live.
  final void Function() onDropped;

  WebSocketChannel? _channel;
  StreamSubscription<Object?>? _socketSubscription;
  StreamSubscription<Uint8List>? _micSubscription;
  bool _socketOpen = false;
  bool _micRunning = false;
  bool _playbackReady = false;
  bool _closed = false;

  /// Connects, sends the setup message and starts the microphone. Throws [VoiceFailure]
  /// when any step fails; the caller then falls back to the cascade loop.
  Future<void> start() async {
    final channel = WebSocketChannel.connect(liveSocketUri(token));
    _channel = channel;
    try {
      await channel.ready.timeout(_kSocketReadyTimeout);
      _checkOpen();
      _socketOpen = true;
      _socketSubscription = channel.stream.listen(
        _handleSocketData,
        onError: _handleSocketError,
        onDone: _handleSocketLost,
        cancelOnError: true,
      );
      _send(buildLiveSetupMessage(model: model, voiceName: voiceName));
      await _startPlayback();
      _checkOpen();
      await _startMicrophone();
    } catch (_) {
      await stop();
      throw const VoiceFailure(kLiveStartFailure);
    }
  }

  /// Ends the session. Safe to call more than once, and while [start] is still running.
  Future<void> stop() async {
    _closed = true;
    final mic = _micSubscription;
    _micSubscription = null;
    await mic?.cancel();
    if (_micRunning) {
      _micRunning = false;
      await recorder.stop().catchError((Object _) => null);
    }
    final channel = _channel;
    if (channel != null) {
      _sendRaw(kLiveAudioStreamEndMessage);
      _socketOpen = false;
      await _socketSubscription?.cancel();
      _socketSubscription = null;
      await channel.sink.close().catchError((Object _) {});
      _channel = null;
    }
    await _stopPlayback();
  }

  void _checkOpen() {
    if (_closed) throw const VoiceFailure(kLiveStartFailure);
  }

  Future<void> _startMicrophone() async {
    if (!await recorder.hasPermission()) throw const VoiceFailure(kLiveStartFailure);
    _checkOpen();
    final stream = await recorder.startStream(kVoicePcmConfig);
    if (_closed) {
      // stop() ran while the recorder was starting; release the stream it could not see.
      await recorder.stop().catchError((Object _) => null);
      _checkOpen();
    }
    _micRunning = true;
    _micSubscription = stream.listen(
      (chunk) {
        if (!_closed && chunk.isNotEmpty) _send(buildLiveAudioMessage(chunk));
      },
      onError: _handleSocketError,
      onDone: _handleSocketLost,
    );
  }

  Future<void> _startPlayback() async {
    await FlutterPcmSound.setup(
      sampleRate: kLiveOutputSampleRate,
      channelCount: 1,
      iosAudioCategory: IosAudioCategory.playAndRecord,
    );
    _playbackReady = true;
  }

  Future<void> _stopPlayback() async {
    if (!_playbackReady) return;
    _playbackReady = false;
    await FlutterPcmSound.release();
  }

  /// Interruptions drop the queued reply: release the buffer and start it again.
  Future<void> _resetPlayback() async {
    if (!_playbackReady) return;
    await _stopPlayback();
    await _startPlayback();
  }

  Future<void> _playChunk(Uint8List pcm) async {
    final evenLength = pcm.lengthInBytes - pcm.lengthInBytes % 2;
    if (_closed || !_playbackReady || evenLength == 0) return;
    final samples = Uint8List.fromList(pcm.sublist(0, evenLength));
    await FlutterPcmSound.feed(PcmArrayInt16(bytes: samples.buffer.asByteData()));
  }

  void _handleSocketData(Object? data) {
    if (_closed) return;
    final text = switch (data) {
      String value => value,
      List<int> bytes => utf8.decode(bytes),
      _ => null,
    };
    final message = text == null ? null : decodeLiveFrame(text);
    if (message != null) unawaited(_handleServerMessage(message));
  }

  Future<void> _handleServerMessage(JsonMap message) async {
    if (liveMessageInterrupted(message)) await _resetPlayback();
    for (final chunk in liveAudioChunks(message)) {
      await _playChunk(chunk);
    }
    final calls = liveFunctionCalls(message);
    if (calls.isNotEmpty) await _answerCalls(calls);
  }

  Future<void> _answerCalls(List<LiveFunctionCall> calls) async {
    final results = await Future.wait(calls.map(_answerCall));
    _send(buildToolResponseMessage(results));
  }

  Future<LiveFunctionResult> _answerCall(LiveFunctionCall call) async {
    final message = call.message?.trim() ?? '';
    if (call.name != kCoachToolName || message.isEmpty) {
      return LiveFunctionResult(id: call.id, name: call.name, error: kLiveMessageUnclear);
    }
    try {
      final answer = await coachTurn(message);
      return LiveFunctionResult(id: call.id, name: call.name, assistantText: answer);
    } catch (_) {
      return LiveFunctionResult(id: call.id, name: call.name, error: kLiveAnswerFailed);
    }
  }

  void _send(JsonMap message) {
    if (_closed) return;
    _sendRaw(message);
  }

  void _sendRaw(JsonMap message) {
    if (!_socketOpen) return;
    _channel?.sink.add(jsonEncode(message));
  }

  void _handleSocketError(Object error, StackTrace stackTrace) => _handleSocketLost();

  void _handleSocketLost() {
    if (_closed) return;
    _socketOpen = false;
    onDropped();
  }
}
