import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/models/chat_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';

/// One archived conversation in the list: start and last-message dates, message
/// count, the first user message as preview, and quick actions. Tapping the row
/// opens the thread.
class HistoryConversationTile extends StatelessWidget {
  const HistoryConversationTile({
    super.key,
    required this.conversation,
    required this.isDeleting,
    required this.onOpen,
    required this.onResume,
    required this.onDelete,
  });

  final ConversationListItem conversation;
  final bool isDeleting;
  final VoidCallback onOpen;
  final VoidCallback onResume;

  /// Null while another conversation is being deleted.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final preview = conversation.preview?.trim() ?? '';
    return Material(
      color: palette.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(palette.radius),
        side: BorderSide(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: HistoryDateLines(conversation: conversation, withTime: false),
                        ),
                        const SizedBox(width: 8),
                        HistoryCountPill('${conversation.messageCount} mesaj'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      preview.isEmpty ? 'Sohbet başlığı yok' : preview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Bu sohbeti sürdür',
                onPressed: onResume,
                icon: const Icon(Icons.play_arrow_rounded),
              ),
              if (isDeleting)
                const SizedBox.square(
                  dimension: 48,
                  child: Center(
                    child: SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              else
                IconButton(
                  tooltip: 'Sohbeti sil',
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The "Başladı" and "Son mesaj" lines. The archive row shows dates only; the
/// thread summary adds the time.
class HistoryDateLines extends StatelessWidget {
  const HistoryDateLines({super.key, required this.conversation, this.withTime = true});

  final ConversationListItem conversation;
  final bool withTime;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    final lastMessageAt = conversation.lastMessageAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text('Başladı ${_stamp(conversation.startedAt)}', style: style),
        if (lastMessageAt != null) Text('Son mesaj ${_stamp(lastMessageAt)}', style: style),
      ],
    );
  }

  String _stamp(DateTime instant) => withTime ? formatDateTime(instant) : formatDate(instant);
}

/// Small rounded count label, e.g. "3 mesaj".
class HistoryCountPill extends StatelessWidget {
  const HistoryCountPill(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(color: palette.muted, borderRadius: BorderRadius.circular(999)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(label, style: Theme.of(context).textTheme.labelMedium),
      ),
    );
  }
}
