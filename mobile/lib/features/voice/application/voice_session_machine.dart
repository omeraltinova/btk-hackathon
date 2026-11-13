/// Pause before the microphone reopens after a spoken reply, so the tail of the
/// speaker output is not captured (CASCADE_RESTART_DELAY_MS in the web app).
const int kRestartDelayMs = 420;

enum VoiceSessionMode { off, cascade, live }

enum VoicePhase { idle, connecting, listening, transcribing, thinking, speaking, paused, closed }

class VoiceNotice {
  const VoiceNotice(this.message);

  final String message;
}

/// Everything the headphones session knows. Pure data; the controller owns I/O.
class VoiceSessionState {
  const VoiceSessionState({
    this.mode = VoiceSessionMode.off,
    this.phase = VoicePhase.idle,
    this.userPaused = false,
    this.approvalPending = false,
    this.capturingSpeech = false,
    this.speakReply = false,
    this.playbackStarted = false,
    this.notice,
  });

  final VoiceSessionMode mode;
  final VoicePhase phase;

  /// `Mikrofonu kapat`. Persists until the user reopens the microphone.
  final bool userPaused;

  /// An approval card waits in the chat. Temporary: cleared when the approved turn starts.
  final bool approvalPending;

  /// Speech was detected and the current utterance is being captured.
  final bool capturingSpeech;

  /// The turn in flight was started by voice, so its answer is read aloud.
  final bool speakReply;

  /// Audio is playing. False while the reply is still being synthesized.
  final bool playbackStarted;

  /// Latest Turkish error to show as a toast. A new object means a new message.
  final VoiceNotice? notice;

  bool get isOpen => mode != VoiceSessionMode.off;
  bool get isOpening => mode == VoiceSessionMode.off && phase == VoicePhase.connecting;

  /// The loop must not start listening while this is true.
  bool get isBlocked => userPaused || approvalPending;

  VoiceSessionState copyWith({
    VoiceSessionMode? mode,
    VoicePhase? phase,
    bool? userPaused,
    bool? approvalPending,
    bool? capturingSpeech,
    bool? speakReply,
    bool? playbackStarted,
    VoiceNotice? notice,
  }) => VoiceSessionState(
    mode: mode ?? this.mode,
    phase: phase ?? this.phase,
    userPaused: userPaused ?? this.userPaused,
    approvalPending: approvalPending ?? this.approvalPending,
    capturingSpeech: capturingSpeech ?? this.capturingSpeech,
    speakReply: speakReply ?? this.speakReply,
    playbackStarted: playbackStarted ?? this.playbackStarted,
    notice: notice ?? this.notice,
  );
}

sealed class VoiceEvent {
  const VoiceEvent();
}

final class VoiceOpeningRequested extends VoiceEvent {
  const VoiceOpeningRequested();
}

final class VoiceCascadeStarted extends VoiceEvent {
  const VoiceCascadeStarted();
}

final class VoiceLiveStarted extends VoiceEvent {
  const VoiceLiveStarted();
}

final class VoiceLiveOpened extends VoiceEvent {
  const VoiceLiveOpened();
}

final class VoiceCaptureReady extends VoiceEvent {
  const VoiceCaptureReady();
}

final class VoiceCaptureFailed extends VoiceEvent {
  const VoiceCaptureFailed();
}

final class VoiceSpeechDetected extends VoiceEvent {
  const VoiceSpeechDetected();
}

final class VoiceUtteranceReady extends VoiceEvent {
  const VoiceUtteranceReady();
}

final class VoiceUtteranceDiscarded extends VoiceEvent {
  const VoiceUtteranceDiscarded();
}

final class VoiceTranscriptReady extends VoiceEvent {
  const VoiceTranscriptReady(this.text);

  final String text;
}

final class VoiceTranscriptEmpty extends VoiceEvent {
  const VoiceTranscriptEmpty();
}

final class VoiceTurnFailed extends VoiceEvent {
  const VoiceTurnFailed(this.message);

  final String message;
}

/// The chat started streaming: a voice turn, an approval continuation, or a typed message.
final class VoiceChatBusy extends VoiceEvent {
  const VoiceChatBusy();
}

final class VoiceChatIdle extends VoiceEvent {
  const VoiceChatIdle({this.answerId, this.answerText = ''});

  final String? answerId;
  final String answerText;
}

final class VoicePlaybackStarted extends VoiceEvent {
  const VoicePlaybackStarted();
}

final class VoicePlaybackEnded extends VoiceEvent {
  const VoicePlaybackEnded();
}

final class VoiceTtsFailed extends VoiceEvent {
  const VoiceTtsFailed(this.message);

  final String message;
}

final class VoiceUserPauseChanged extends VoiceEvent {
  const VoiceUserPauseChanged({required this.isPaused});

  final bool isPaused;
}

final class VoiceApprovalRequired extends VoiceEvent {
  const VoiceApprovalRequired();
}

final class VoiceAnswerStopRequested extends VoiceEvent {
  const VoiceAnswerStopRequested();
}

final class VoiceClosed extends VoiceEvent {
  const VoiceClosed();
}

/// Side effects the controller performs after a transition. Never performed by the reducer.
sealed class VoiceCommand {
  const VoiceCommand();
}

final class VoiceStartCapture extends VoiceCommand {
  const VoiceStartCapture({this.delayMs = 0});

  final int delayMs;
}

final class VoiceStopCapture extends VoiceCommand {
  const VoiceStopCapture();
}

final class VoiceTranscribe extends VoiceCommand {
  const VoiceTranscribe();
}

final class VoiceSendTurn extends VoiceCommand {
  const VoiceSendTurn(this.text);

  final String text;
}

final class VoiceSpeakAnswer extends VoiceCommand {
  const VoiceSpeakAnswer({required this.messageId, required this.text});

  final String messageId;
  final String text;
}

final class VoiceStopPlayback extends VoiceCommand {
  const VoiceStopPlayback();
}

final class VoiceTransition {
  const VoiceTransition(this.state, [this.commands = const <VoiceCommand>[]]);

  final VoiceSessionState state;
  final List<VoiceCommand> commands;
}

/// Turn-taking rules of the voice session. Cascade order is
/// listen -> transcribe -> chat -> speak -> listen, and approvals pause the loop.
VoiceTransition reduceVoiceSession(VoiceSessionState state, VoiceEvent event) => switch (event) {
  VoiceOpeningRequested() => _onOpening(state),
  VoiceCascadeStarted() => const VoiceTransition(
    VoiceSessionState(mode: VoiceSessionMode.cascade, phase: VoicePhase.connecting),
  ),
  VoiceLiveStarted() => const VoiceTransition(
    VoiceSessionState(mode: VoiceSessionMode.live, phase: VoicePhase.connecting),
  ),
  VoiceLiveOpened() => _onLiveOpened(state),
  VoiceCaptureReady() => _onCaptureReady(state),
  VoiceCaptureFailed() => _onCaptureFailed(state),
  VoiceSpeechDetected() => _onSpeechDetected(state),
  VoiceUtteranceReady() => _onUtteranceReady(state),
  VoiceUtteranceDiscarded() => _onUtteranceDiscarded(state),
  VoiceTranscriptReady(:final text) => _onTranscriptReady(state, text),
  VoiceTranscriptEmpty() => _onTranscriptEmpty(state),
  VoiceTurnFailed(:final message) => _onTurnFailed(state, message),
  VoiceChatBusy() => _onChatBusy(state),
  VoiceChatIdle(:final answerId, :final answerText) => _onChatIdle(state, answerId, answerText),
  VoicePlaybackStarted() => _onPlaybackStarted(state),
  VoicePlaybackEnded() => _onPlaybackEnded(state),
  VoiceTtsFailed(:final message) => _onTtsFailed(state, message),
  VoiceUserPauseChanged(:final isPaused) => _onUserPauseChanged(state, isPaused),
  VoiceApprovalRequired() => _onApprovalRequired(state),
  VoiceAnswerStopRequested() => _onAnswerStopRequested(state),
  VoiceClosed() => const VoiceTransition(VoiceSessionState(phase: VoicePhase.closed)),
};

VoiceTransition _onOpening(VoiceSessionState state) {
  if (state.isOpen || state.isOpening) return VoiceTransition(state);
  return const VoiceTransition(VoiceSessionState(phase: VoicePhase.connecting));
}

VoiceTransition _onLiveOpened(VoiceSessionState state) {
  if (state.mode != VoiceSessionMode.live || state.phase != VoicePhase.connecting) {
    return VoiceTransition(state);
  }
  return VoiceTransition(state.copyWith(phase: VoicePhase.listening));
}

VoiceTransition _onCaptureReady(VoiceSessionState state) {
  if (state.mode != VoiceSessionMode.cascade || state.phase != VoicePhase.connecting) {
    return VoiceTransition(state);
  }
  if (state.isBlocked) {
    return VoiceTransition(
      state.copyWith(phase: VoicePhase.paused),
      const <VoiceCommand>[VoiceStopCapture()],
    );
  }
  return VoiceTransition(state.copyWith(phase: VoicePhase.listening));
}

/// A mic failure keeps the session open in the user-paused state, so `Mikrofonu aç` can retry.
/// It stays silent, like the web recorder error path; the strip explains the paused mic.
VoiceTransition _onCaptureFailed(VoiceSessionState state) {
  final microphoneActive =
      state.phase == VoicePhase.connecting ||
      state.phase == VoicePhase.listening ||
      state.phase == VoicePhase.paused;
  if (state.mode != VoiceSessionMode.cascade || !microphoneActive) {
    return VoiceTransition(state);
  }
  return VoiceTransition(
    state.copyWith(phase: VoicePhase.paused, userPaused: true, capturingSpeech: false),
  );
}

VoiceTransition _onSpeechDetected(VoiceSessionState state) {
  if (state.phase != VoicePhase.listening) return VoiceTransition(state);
  return VoiceTransition(state.copyWith(capturingSpeech: true));
}

VoiceTransition _onUtteranceReady(VoiceSessionState state) {
  if (state.phase != VoicePhase.listening) return VoiceTransition(state);
  return VoiceTransition(
    state.copyWith(phase: VoicePhase.transcribing, capturingSpeech: false),
    const <VoiceCommand>[VoiceTranscribe()],
  );
}

VoiceTransition _onUtteranceDiscarded(VoiceSessionState state) {
  if (state.phase != VoicePhase.listening) return VoiceTransition(state);
  return VoiceTransition(state.copyWith(capturingSpeech: false));
}

/// Thinking starts only after a real transcript, never on ambient noise.
VoiceTransition _onTranscriptReady(VoiceSessionState state, String text) {
  if (state.phase != VoicePhase.transcribing) return VoiceTransition(state);
  return VoiceTransition(
    state.copyWith(phase: VoicePhase.thinking, speakReply: true, playbackStarted: false),
    <VoiceCommand>[VoiceSendTurn(text)],
  );
}

VoiceTransition _onTranscriptEmpty(VoiceSessionState state) {
  if (state.phase != VoicePhase.transcribing) return VoiceTransition(state);
  return _resumeAfterTurn(state, delayMs: 0);
}

VoiceTransition _onTurnFailed(VoiceSessionState state, String message) {
  if (state.phase != VoicePhase.transcribing) return VoiceTransition(state);
  return _resumeAfterTurn(state.copyWith(notice: VoiceNotice(message)), delayMs: 0);
}

VoiceTransition _onChatBusy(VoiceSessionState state) {
  if (state.mode != VoiceSessionMode.cascade) return VoiceTransition(state);
  final listening = state.phase == VoicePhase.listening;
  final paused = state.phase == VoicePhase.paused;
  if (!listening && !paused) return VoiceTransition(state);
  // A chat turn that starts while an approval waits is the approved continuation.
  final continuation = paused && state.approvalPending;
  return VoiceTransition(
    state.copyWith(
      phase: VoicePhase.thinking,
      speakReply: continuation,
      approvalPending: false,
      capturingSpeech: false,
    ),
    listening ? const <VoiceCommand>[VoiceStopCapture()] : const <VoiceCommand>[],
  );
}

VoiceTransition _onChatIdle(VoiceSessionState state, String? answerId, String answerText) {
  if (state.mode != VoiceSessionMode.cascade || state.phase != VoicePhase.thinking) {
    return VoiceTransition(state);
  }
  final text = answerText.trim();
  if (state.speakReply && answerId != null && text.isNotEmpty) {
    return VoiceTransition(
      state.copyWith(phase: VoicePhase.speaking, playbackStarted: false),
      <VoiceCommand>[VoiceSpeakAnswer(messageId: answerId, text: text)],
    );
  }
  return _resumeAfterTurn(state, delayMs: 0);
}

VoiceTransition _onPlaybackStarted(VoiceSessionState state) {
  if (state.phase != VoicePhase.speaking) return VoiceTransition(state);
  return VoiceTransition(state.copyWith(playbackStarted: true));
}

VoiceTransition _onPlaybackEnded(VoiceSessionState state) {
  if (state.phase != VoicePhase.speaking) return VoiceTransition(state);
  return _resumeAfterTurn(state, delayMs: kRestartDelayMs);
}

VoiceTransition _onTtsFailed(VoiceSessionState state, String message) {
  if (state.phase != VoicePhase.speaking) return VoiceTransition(state);
  return _resumeAfterTurn(state.copyWith(notice: VoiceNotice(message)), delayMs: 0);
}

VoiceTransition _onUserPauseChanged(VoiceSessionState state, bool isPaused) {
  if (state.mode != VoiceSessionMode.cascade || state.userPaused == isPaused) {
    return VoiceTransition(state);
  }
  if (isPaused) {
    final muted = state.copyWith(userPaused: true);
    if (state.phase == VoicePhase.listening) {
      return VoiceTransition(
        muted.copyWith(phase: VoicePhase.paused, capturingSpeech: false),
        const <VoiceCommand>[VoiceStopCapture()],
      );
    }
    // During a turn the reply still finishes; the loop then stays paused.
    return VoiceTransition(muted);
  }
  final reopened = state.copyWith(userPaused: false);
  if (reopened.phase == VoicePhase.paused && !reopened.approvalPending) {
    return VoiceTransition(
      reopened.copyWith(phase: VoicePhase.listening),
      const <VoiceCommand>[VoiceStartCapture()],
    );
  }
  return VoiceTransition(reopened);
}

VoiceTransition _onApprovalRequired(VoiceSessionState state) {
  if (state.mode != VoiceSessionMode.cascade) return VoiceTransition(state);
  final pending = state.copyWith(approvalPending: true);
  if (state.phase == VoicePhase.listening) {
    return VoiceTransition(
      pending.copyWith(phase: VoicePhase.paused, capturingSpeech: false),
      const <VoiceCommand>[VoiceStopCapture()],
    );
  }
  return VoiceTransition(pending);
}

VoiceTransition _onAnswerStopRequested(VoiceSessionState state) {
  if (state.phase != VoicePhase.speaking) return VoiceTransition(state);
  return VoiceTransition(state, const <VoiceCommand>[VoiceStopPlayback()]);
}

/// Ends a turn: back to listening, or paused while the user pause or an approval holds.
VoiceTransition _resumeAfterTurn(VoiceSessionState state, {required int delayMs}) {
  final settled = state.copyWith(speakReply: false, playbackStarted: false, capturingSpeech: false);
  if (settled.isBlocked) {
    return VoiceTransition(settled.copyWith(phase: VoicePhase.paused));
  }
  return VoiceTransition(
    settled.copyWith(phase: VoicePhase.listening),
    <VoiceCommand>[VoiceStartCapture(delayMs: delayMs)],
  );
}
