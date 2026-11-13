import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/features/chat/application/chat_controller.dart';

import '../application/voice_hint_controller.dart';
import '../application/voice_mic_controller.dart';
import '../application/voice_session_controller.dart';
import '../application/voice_session_machine.dart';
import '../data/voice_failure.dart';
import 'voice_status_copy.dart';

// SHARED API (owned by the voice feature). Controls placed around the chat
// composer: press-to-record mic, the live voice session toggle and the inline
// status strip shown while a session runs. Keep the constructors stable.

class VoiceMicButton extends ConsumerWidget {
  const VoiceMicButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phase = ref.watch(voiceMicProvider);
    final session = ref.watch(voiceSessionProvider);
    final chatBusy = ref.watch(chatControllerProvider.select((chat) => chat.isStreaming));
    final isRecording = phase == VoiceMicPhase.recording;
    final isTranscribing = phase == VoiceMicPhase.transcribing;
    final blocked =
        session.isOpen || session.isOpening || isTranscribing || (chatBusy && !isRecording);
    return IconButton(
      tooltip: switch (phase) {
        VoiceMicPhase.idle => 'Sesli yaz',
        VoiceMicPhase.recording => 'Ses kaydını durdur',
        VoiceMicPhase.transcribing => 'Ses yazıya çevriliyor',
      },
      color: isRecording ? context.palette.primary : null,
      onPressed: blocked ? null : () => _toggle(context, ref),
      icon: isTranscribing
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(isRecording ? Icons.mic : Icons.mic_none),
    );
  }

  Future<void> _toggle(BuildContext context, WidgetRef ref) async {
    ref.read(voiceHintProvider.notifier).dismiss();
    try {
      await ref.read(voiceMicProvider.notifier).toggle();
    } catch (error) {
      if (!context.mounted) return;
      showAppMessage(
        context,
        failureMessage(error, fallback: kSttFailure),
        isError: true,
      );
    }
  }
}

/// Headphones button: opens or closes the live voice session.
class VoiceSessionButton extends ConsumerWidget {
  const VoiceSessionButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(voiceSessionProvider);
    final micPhase = ref.watch(voiceMicProvider);
    final chatBusy = ref.watch(chatControllerProvider.select((chat) => chat.isStreaming));
    final palette = context.palette;
    final isActive = session.isOpen;
    final isBusy =
        session.isOpening ||
        session.phase == VoicePhase.connecting ||
        session.phase == VoicePhase.thinking;
    final enabled =
        isActive || (!chatBusy && micPhase == VoiceMicPhase.idle && !session.isOpening);
    return IconButton(
      tooltip: _tooltip(session),
      style: IconButton.styleFrom(
        foregroundColor: isActive ? palette.primary : null,
        backgroundColor: isActive ? palette.primary.withValues(alpha: 0.1) : null,
        side: isActive ? BorderSide(color: palette.primary) : null,
      ),
      onPressed: enabled ? () => _toggleSession(ref) : null,
      icon: isBusy
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.headphones_outlined),
    );
  }

  /// Closes the voice tip for good, then opens or closes the session.
  void _toggleSession(WidgetRef ref) {
    ref.read(voiceHintProvider.notifier).dismiss();
    unawaited(ref.read(voiceSessionProvider.notifier).toggle());
  }

  String _tooltip(VoiceSessionState session) {
    if (session.mode == VoiceSessionMode.live) return 'Canlı sesli sohbeti kapat';
    if (session.isOpen) {
      return session.capturingSpeech ? 'Sesli sohbet kaydını durdur' : 'Sesli sohbeti kapat';
    }
    return 'Sesli sohbet başlat';
  }
}

/// Inline status above the composer while a session runs. It shows only status text and
/// controls; the answer and approval cards stay in the chat timeline. It also shows the
/// Turkish toasts for STT and TTS failures, because it is mounted whenever a session is open.
class VoiceSessionStrip extends ConsumerWidget {
  const VoiceSessionStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<VoiceNotice?>(voiceSessionProvider.select((session) => session.notice), (
      previous,
      notice,
    ) {
      if (notice == null || identical(notice, previous)) return;
      showAppMessage(context, notice.message, isError: true);
    });
    final session = ref.watch(voiceSessionProvider);
    if (!session.isOpen) return const SizedBox.shrink();
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final controller = ref.read(voiceSessionProvider.notifier);
    final isLive = session.mode == VoiceSessionMode.live;
    final canStopAnswer = session.phase == VoicePhase.speaking;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.card.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(palette.radius + 4),
          border: Border.all(color: palette.primary.withValues(alpha: 0.2)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: <Widget>[
              Icon(Icons.headphones_outlined, color: palette.primary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(voiceStatusTitle(session), style: textTheme.titleSmall),
                    Text(
                      voiceStatusDescription(session),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    if (!isLive) ..._cascadeControls(session, controller, canStopAnswer),
                    IconButton(
                      tooltip: 'Sesli koç oturumunu kapat',
                      visualDensity: VisualDensity.compact,
                      onPressed: controller.closeSession,
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _cascadeControls(
    VoiceSessionState session,
    VoiceSessionController controller,
    bool canStopAnswer,
  ) {
    final compact = ButtonStyle(visualDensity: VisualDensity.compact);
    return <Widget>[
      if (session.userPaused)
        FilledButton.icon(
          style: compact,
          onPressed: controller.toggleUserPause,
          icon: const Icon(Icons.mic, size: 18),
          label: const Text('Mikrofonu aç'),
        )
      else
        OutlinedButton.icon(
          style: compact,
          onPressed: controller.toggleUserPause,
          icon: const Icon(Icons.mic_off, size: 18),
          label: const Text('Mikrofonu kapat'),
        ),
      OutlinedButton.icon(
        style: compact,
        onPressed: canStopAnswer ? controller.stopAnswer : null,
        icon: const Icon(Icons.stop_rounded, size: 18),
        label: const Text('Yanıtı durdur'),
      ),
    ];
  }
}
