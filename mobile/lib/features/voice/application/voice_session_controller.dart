import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/models/misc_models.dart';
import 'package:cuzdan_kocu/features/chat/application/chat_controller.dart';

import '../data/gemini_live_protocol.dart';
import '../data/pcm_wav.dart';
import '../data/voice_failure.dart';
import 'cascade_capture.dart';
import 'gemini_live_session.dart';
import 'tts_playback_controller.dart';
import 'voice_providers.dart';
import 'voice_session_machine.dart';

const Duration _kLiveTurnTimeout = Duration(seconds: 120);

final voiceSessionProvider = NotifierProvider<VoiceSessionController, VoiceSessionState>(
  VoiceSessionController.new,
);

/// The newest assistant bubble and chat error before a turn started. Lets the loop
/// tell the new reply apart from text that was already on screen.
class _ChatSnapshot {
  const _ChatSnapshot({
    required this.assistantId,
    required this.assistantText,
    required this.error,
  });

  final String? assistantId;
  final String assistantText;
  final String? error;
}

/// The approval card still waiting for a decision, if any (the newest first).
String? _pendingApprovalId(ChatState chat) {
  for (final bubble in chat.messages.reversed) {
    final approval = bubble.approval;
    if (approval != null && approval.status == ChatApprovalStatus.pending) {
      return approval.approvalId;
    }
  }
  return null;
}

/// The headphones voice session. It uses Gemini Live when the backend mints a token and
/// the cascade loop (listen -> STT -> chat -> TTS -> listen) otherwise. Any failure while
/// setting up Live falls back to the cascade silently; toasts are reserved for STT and TTS.
class VoiceSessionController extends Notifier<VoiceSessionState> {
  /// Every async callback carries the generation it started in and is ignored once
  /// the session has been closed or has switched from Live to the cascade.
  int _generation = 0;
  CascadeCapture? _capture;
  GeminiLiveSession? _live;
  Timer? _restartTimer;
  Uint8List? _utterance;
  _ChatSnapshot? _turnSnapshot;
  _ChatSnapshot? _approvalSnapshot;
  Completer<void>? _chatIdleWaiter;

  @override
  VoiceSessionState build() {
    ref.listen<bool>(
      chatControllerProvider.select((chat) => chat.isStreaming),
      (_, streaming) => _onChatStreamingChanged(streaming),
    );
    // The chat must not call the voice session (that would be a provider cycle), so the
    // voice session watches the pending approval card instead.
    ref.listen<String?>(
      chatControllerProvider.select(_pendingApprovalId),
      (previous, next) {
        if (next != null && next != previous) onApprovalRequired();
      },
    );
    ref.onDispose(_teardown);
    return const VoiceSessionState();
  }

  /// Headphones button: opens the session, or closes it when it is already open.
  Future<void> toggle() async {
    if (state.isOpen) {
      await closeSession();
      return;
    }
    await start();
  }

  Future<void> start() async {
    if (state.isOpen || state.isOpening) return;
    if (ref.read(chatControllerProvider).isStreaming) return;
    final generation = ++_generation;
    _dispatch(const VoiceOpeningRequested());
    final session = await _loadSession();
    if (generation != _generation) return;
    if (session != null && _canUseLive(session)) {
      final liveStarted = await _startLive(generation, session);
      if (liveStarted || generation != _generation) return;
    }
    await _startCascade(generation);
  }

  /// `Mikrofonu kapat` / `Mikrofonu aç`. Cascade only.
  void toggleUserPause() => _dispatch(VoiceUserPauseChanged(isPaused: !state.userPaused));

  /// `Yanıtı durdur`: cancels the reply that is being read aloud.
  void stopAnswer() => _dispatch(const VoiceAnswerStopRequested());

  /// Called when the chat shows an approval card. The loop pauses until the approved
  /// turn starts, then speaks its answer and resumes listening.
  void onApprovalRequired() {
    if (!state.isOpen) return;
    _approvalSnapshot = _snapshotChat();
    _dispatch(const VoiceApprovalRequired());
  }

  Future<void> closeSession() async {
    _generation++;
    _restartTimer?.cancel();
    _restartTimer = null;
    _utterance = null;
    _turnSnapshot = null;
    _approvalSnapshot = null;
    _releaseChatWaiter();
    _capture?.dispose();
    _capture = null;
    final live = _live;
    _live = null;
    unawaited(live?.stop());
    _dispatch(const VoiceClosed());
    await ref.read(ttsPlaybackProvider.notifier).stop();
  }

  void _dispatch(VoiceEvent event) {
    final transition = reduceVoiceSession(state, event);
    state = transition.state;
    for (final command in transition.commands) {
      _execute(command);
    }
  }

  void _execute(VoiceCommand command) {
    switch (command) {
      case VoiceStartCapture(:final delayMs):
        _scheduleCapture(delayMs);
      case VoiceStopCapture():
        _restartTimer?.cancel();
        _restartTimer = null;
        unawaited(_capture?.stop());
      case VoiceTranscribe():
        final utterance = _utterance;
        _utterance = null;
        if (utterance != null) unawaited(_transcribe(_generation, utterance));
      case VoiceSendTurn(:final text):
        _turnSnapshot = _snapshotChat();
        unawaited(_sendToChat(_generation, text));
      case VoiceSpeakAnswer(:final messageId, :final text):
        unawaited(_speak(_generation, messageId, text));
      case VoiceStopPlayback():
        unawaited(ref.read(ttsPlaybackProvider.notifier).stop());
    }
  }

  Future<VoiceSessionResponse?> _loadSession() async {
    try {
      return await ref.read(voiceRepositoryProvider).createSession();
    } catch (_) {
      // Any failure (503 without provider keys, network, bad body) means the cascade.
      return null;
    }
  }

  bool _canUseLive(VoiceSessionResponse session) =>
      session.provider == 'gemini' && session.isRealtime && session.model != null;

  Future<bool> _startLive(int generation, VoiceSessionResponse session) async {
    final token = session.ephemeralToken;
    final model = session.model;
    if (token == null || model == null) return false;
    final live = GeminiLiveSession(
      token: token,
      model: model,
      voiceName: session.voiceName ?? kDefaultLiveVoice,
      recorder: ref.read(voiceRecorderProvider),
      coachTurn: _liveCoachTurn,
      onDropped: () => unawaited(_handleLiveDropped(generation)),
    );
    _live = live;
    _dispatch(const VoiceLiveStarted());
    try {
      await live.start();
    } catch (_) {
      if (identical(_live, live)) _live = null;
      await live.stop();
      return false;
    }
    if (generation != _generation) {
      await live.stop();
      return false;
    }
    _dispatch(const VoiceLiveOpened());
    return true;
  }

  /// A Live connection that drops mid-session continues in the cascade, silently.
  /// The generation is bumped first, so the stopped session cannot answer anymore.
  Future<void> _handleLiveDropped(int generation) async {
    if (generation != _generation || state.mode != VoiceSessionMode.live) return;
    final live = _live;
    _live = null;
    final fallback = ++_generation;
    await live?.stop();
    if (fallback != _generation) return;
    await _startCascade(fallback);
  }

  Future<void> _startCascade(int generation) async {
    _dispatch(const VoiceCascadeStarted());
    _capture?.dispose();
    final capture = CascadeCapture(
      recorder: ref.read(voiceRecorderProvider),
      onSpeechStarted: () => _onCaptureSpeechStarted(generation),
      onUtterance: (pcm) => _onCaptureUtterance(generation, pcm),
      onDiscarded: () => _onCaptureDiscarded(generation),
      onFailure: () => _onCaptureFailed(generation),
    );
    _capture = capture;
    try {
      await capture.begin();
    } catch (_) {
      if (generation == _generation) _dispatch(const VoiceCaptureFailed());
      return;
    }
    if (generation == _generation) _dispatch(const VoiceCaptureReady());
  }

  void _onCaptureSpeechStarted(int generation) {
    if (generation == _generation) _dispatch(const VoiceSpeechDetected());
  }

  void _onCaptureUtterance(int generation, Uint8List pcm) {
    if (generation != _generation) return;
    _utterance = pcm;
    _dispatch(const VoiceUtteranceReady());
  }

  void _onCaptureDiscarded(int generation) {
    if (generation == _generation) _dispatch(const VoiceUtteranceDiscarded());
  }

  void _onCaptureFailed(int generation) {
    if (generation == _generation) _dispatch(const VoiceCaptureFailed());
  }

  void _scheduleCapture(int delayMs) {
    _restartTimer?.cancel();
    _restartTimer = null;
    final generation = _generation;
    if (delayMs <= 0) {
      unawaited(_beginCapture(generation));
      return;
    }
    _restartTimer = Timer(Duration(milliseconds: delayMs), () {
      _restartTimer = null;
      unawaited(_beginCapture(generation));
    });
  }

  Future<void> _beginCapture(int generation) async {
    final capture = _capture;
    if (generation != _generation || capture == null) return;
    if (state.mode != VoiceSessionMode.cascade || state.phase != VoicePhase.listening) return;
    if (state.isBlocked) return;
    try {
      await capture.begin();
    } catch (_) {
      if (generation == _generation) _dispatch(const VoiceCaptureFailed());
    }
  }

  Future<void> _transcribe(int generation, Uint8List pcm) async {
    final repository = ref.read(voiceRepositoryProvider);
    String text;
    try {
      text = await repository.transcribe(pcm16ToWav(pcm));
    } catch (error) {
      if (generation == _generation) {
        _dispatch(VoiceTurnFailed(failureMessage(error, fallback: kSttFailure)));
      }
      return;
    }
    if (generation != _generation) return;
    if (text.isEmpty) {
      _dispatch(const VoiceTranscriptEmpty());
    } else {
      _dispatch(VoiceTranscriptReady(text));
    }
  }

  Future<void> _sendToChat(int generation, String text) async {
    try {
      await ref.read(chatControllerProvider.notifier).send(text);
    } catch (_) {
      // The chat thread shows its own error; the loop only has to return to listening.
      if (generation == _generation) _maybeChatIdle();
      return;
    }
    if (generation == _generation) _maybeChatIdle();
  }

  Future<void> _speak(int generation, String messageId, String text) async {
    try {
      await ref
          .read(ttsPlaybackProvider.notifier)
          .playClip(
            messageId,
            text,
            onStarted: () {
              if (generation == _generation) _dispatch(const VoicePlaybackStarted());
            },
          );
    } catch (error) {
      if (generation == _generation) {
        _dispatch(VoiceTtsFailed(failureMessage(error, fallback: kTurnTtsFailure)));
      }
      return;
    }
    if (generation == _generation) _dispatch(const VoicePlaybackEnded());
  }

  /// The chat finished or started streaming. Only a voice-driven turn advances the loop.
  void _onChatStreamingChanged(bool streaming) {
    if (!streaming) {
      _maybeChatIdle();
      _releaseChatWaiter();
      return;
    }
    if (state.mode == VoiceSessionMode.cascade &&
        state.phase == VoicePhase.paused &&
        state.approvalPending) {
      _turnSnapshot = _approvalSnapshot ?? _snapshotChat();
    }
    _dispatch(const VoiceChatBusy());
  }

  void _maybeChatIdle() {
    if (state.phase != VoicePhase.thinking) return;
    final chat = ref.read(chatControllerProvider);
    if (chat.isStreaming) return;
    final answer = _newAnswer(chat, _turnSnapshot);
    _dispatch(VoiceChatIdle(answerId: answer.id, answerText: answer.text));
  }

  /// Gemini Live's `continue_coach_turn` bridge: runs one scoped chat turn and returns its text.
  Future<String> _liveCoachTurn(String message) async {
    _turnSnapshot = _snapshotChat();
    await ref.read(chatControllerProvider.notifier).send(message);
    await _waitForChatIdle();
    final answer = _newAnswer(ref.read(chatControllerProvider), _turnSnapshot);
    if (answer.text.isEmpty) throw const VoiceFailure(kLiveAnswerFailed);
    return answer.text;
  }

  Future<void> _waitForChatIdle() async {
    if (!ref.read(chatControllerProvider).isStreaming) return;
    final waiter = _chatIdleWaiter ??= Completer<void>();
    await waiter.future.timeout(_kLiveTurnTimeout);
  }

  void _releaseChatWaiter() {
    final waiter = _chatIdleWaiter;
    _chatIdleWaiter = null;
    if (waiter != null && !waiter.isCompleted) waiter.complete();
  }

  _ChatSnapshot _snapshotChat() {
    final chat = ref.read(chatControllerProvider);
    final last = _lastAssistantBubble(chat.messages);
    return _ChatSnapshot(
      assistantId: last?.id,
      assistantText: last?.text ?? '',
      error: chat.error,
    );
  }

  /// The reply produced since [snapshot]. Empty when the turn failed or nothing new arrived.
  ({String? id, String text}) _newAnswer(ChatState chat, _ChatSnapshot? snapshot) {
    if (chat.error != null && chat.error != snapshot?.error) return (id: null, text: '');
    final last = _lastAssistantBubble(chat.messages);
    if (last == null) return (id: null, text: '');
    final previous = snapshot;
    if (previous != null &&
        previous.assistantId == last.id &&
        last.text.startsWith(previous.assistantText)) {
      return (id: last.id, text: last.text.substring(previous.assistantText.length).trim());
    }
    return (id: last.id, text: last.text.trim());
  }

  void _teardown() {
    _generation++;
    _restartTimer?.cancel();
    _restartTimer = null;
    _capture?.dispose();
    _capture = null;
    final live = _live;
    _live = null;
    unawaited(live?.stop());
    _releaseChatWaiter();
  }
}

ChatBubble? _lastAssistantBubble(List<ChatBubble> messages) {
  for (final bubble in messages.reversed) {
    if (!bubble.isUser) return bubble;
  }
  return null;
}
