import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/state/voice_controller.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Compact active Voice Coach session banner (Gemini Live or OpenRouter Cascade).
class VoiceSessionStrip extends StatelessWidget {
  const VoiceSessionStrip({
    super.key,
    required this.voice,
    required this.isStreaming,
    required this.onToggleMicPause,
    required this.onStopResponse,
    required this.onClose,
  });

  final VoiceState voice;
  final bool isStreaming;
  final VoidCallback onToggleMicPause;
  final VoidCallback onStopResponse;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    if (!voice.isVoiceChatActive) return const SizedBox.shrink();

    final c = context.colors;
    final isGemini = voice.voiceChatMode == VoiceChatMode.geminiLive;
    final isPausedByUser = voice.pauseReason == VoicePauseReason.user;
    final canStopResponse =
        !isGemini &&
        (isStreaming ||
            voice.voiceChatStatus == VoiceChatStatus.thinking ||
            voice.voiceChatStatus == VoiceChatStatus.synthesizing ||
            voice.voiceChatStatus == VoiceChatStatus.speaking);

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.primary.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: c.primary,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  isPausedByUser ? LucideIcons.micOff : LucideIcons.audioLines,
                  size: 16,
                  color: c.primaryForeground,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      voice.statusTitle,
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      voice.statusDescription,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: c.mutedForeground),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Sesli oturumu kapat',
                visualDensity: VisualDensity.compact,
                onPressed: onClose,
                icon: const Icon(LucideIcons.x, size: 18),
              ),
            ],
          ),
          if (voice.notice != null && voice.notice!.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              voice.notice!,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: c.destructive, fontWeight: FontWeight.w700),
            ),
          ],
          if (!isGemini) ...<Widget>[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: onToggleMicPause,
                  icon: Icon(
                    isPausedByUser ? LucideIcons.mic : LucideIcons.micOff,
                    size: 14,
                  ),
                  label: Text(
                    isPausedByUser ? 'Mikrofonu aç' : 'Mikrofonu kapat',
                  ),
                ),
                if (canStopResponse)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: c.destructive,
                    ),
                    onPressed: onStopResponse,
                    icon: const Icon(LucideIcons.square, size: 13),
                    label: const Text('Yanıtı durdur'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
