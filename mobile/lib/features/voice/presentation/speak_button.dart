import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/widgets/feedback.dart';

import '../application/tts_playback_controller.dart';
import '../data/voice_failure.dart';

// SHARED API (owned by the voice feature). Plays a provider-backed TTS audio for
// one assistant message, with caching. Keep the constructor stable.
class SpeakButton extends ConsumerWidget {
  const SpeakButton({super.key, required this.messageId, required this.text});

  final String messageId;
  final String text;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phase = ref.watch(
      ttsPlaybackProvider.select(
        (playback) => playback.messageId == messageId ? playback.phase : null,
      ),
    );
    final isLoading = phase == TtsPlaybackPhase.loading;
    final isPlaying = phase == TtsPlaybackPhase.playing;
    final Widget icon = isLoading
        ? const SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(
            isPlaying ? Icons.stop_circle_outlined : Icons.volume_up_outlined,
            size: 18,
          );
    return IconButton(
      tooltip: isPlaying ? 'Yanıtı durdur' : 'Yanıtı sesli oku',
      visualDensity: VisualDensity.compact,
      onPressed: text.trim().isEmpty ? null : () => _toggle(context, ref),
      icon: icon,
    );
  }

  Future<void> _toggle(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(ttsPlaybackProvider.notifier).toggle(messageId, text);
    } catch (error) {
      if (!context.mounted) return;
      showAppMessage(
        context,
        failureMessage(error, fallback: kTtsFailure),
        isError: true,
      );
    }
  }
}
