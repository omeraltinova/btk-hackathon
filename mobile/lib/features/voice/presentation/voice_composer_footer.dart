import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';

import '../application/voice_hint_controller.dart';
import '../application/voice_mic_controller.dart';
import '../application/voice_replies_controller.dart';
import '../application/voice_session_controller.dart';
import 'voice_status_copy.dart';

const String _voiceHintText = 'Mikrofona dokun, koça sesli soru sor.';
const String _hintCloseTooltip = 'İpucunu kapat';
const String _repliesOnLabel = 'Sesli oku açık';
const String _repliesOffLabel = 'Sesli oku kapalı';
const String _listeningStatus = 'Dinliyorum...';
const String _transcribingStatus = 'Ses yazıya çevriliyor...';
const String _readyStatus = 'Mikrofon hazır';

/// Row above the composer toolbar, as the web footer: the "Sesli oku" switch on the
/// left and the microphone or voice session status on the right.
class VoiceComposerFooter extends ConsumerWidget {
  const VoiceComposerFooter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final replies = ref.watch(voiceRepliesProvider);
    final session = ref.watch(voiceSessionProvider);
    final micPhase = ref.watch(voiceMicProvider);
    final status = session.isOpen
        ? voiceStatusTitle(session)
        : switch (micPhase) {
            VoiceMicPhase.recording => _listeningStatus,
            VoiceMicPhase.transcribing => _transcribingStatus,
            VoiceMicPhase.idle => _readyStatus,
          };
    return Row(
      children: <Widget>[
        TextButton.icon(
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            foregroundColor: palette.mutedForeground,
          ),
          onPressed: () => ref.read(voiceRepliesProvider.notifier).toggle(),
          icon: Icon(replies ? Icons.volume_up_outlined : Icons.volume_off_outlined, size: 16),
          label: Text(replies ? _repliesOnLabel : _repliesOffLabel),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            status,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
          ),
        ),
      ],
    );
  }
}

/// The one-time tip above the composer. [VoiceHintController] decides when it hides.
class VoiceHintBubble extends ConsumerWidget {
  const VoiceHintBubble({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(voiceHintProvider)) return const SizedBox.shrink();
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsets.only(left: 12, bottom: 8),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.card,
            borderRadius: BorderRadius.circular(palette.radius),
            border: Border.all(color: palette.primary.withValues(alpha: 0.35)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Flexible(child: Text(_voiceHintText, style: textTheme.labelMedium)),
                IconButton(
                  tooltip: _hintCloseTooltip,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => ref.read(voiceHintProvider.notifier).dismiss(),
                  icon: const Icon(Icons.close, size: 16),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
