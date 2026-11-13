import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/models/chat_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/features/chat/presentation/chat_attachment_view.dart';
import 'package:cuzdan_kocu/features/chat/presentation/chat_message_text.dart';

/// Drops attachments that cannot render: an empty chart, or an image or report
/// without its URL. Mirrors `chatAttachmentsFromHistory` on the web.
bool historyAttachmentIsRenderable(ConversationAttachment attachment) => switch (attachment) {
  ChartAttachment(:final spec) => spec != null && spec.data.isNotEmpty,
  ImageAttachment(:final imageUrl) => imageUrl.trim().isNotEmpty,
  ReportAttachment(:final reportId, :final downloadUrl) =>
    reportId.isNotEmpty && downloadUrl.isNotEmpty,
  UnknownAttachment() => false,
};

/// One stored message: role badge and timestamp, then the text and any charts,
/// concept images or report cards. The coach speaks on a receipt-tape panel, the
/// user on a solid bubble, and tool results on a muted card, as on the web.
class HistoryMessageBubble extends StatelessWidget {
  const HistoryMessageBubble({super.key, required this.message});

  final ConversationMessage message;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isUser = message.role == 'user';
    final attachments = message.attachments.where(historyAttachmentIsRenderable);
    return Column(
      crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
          children: <Widget>[
            Flexible(
              child: HistoryRoleBadge(role: message.role, toolName: message.toolName),
            ),
            const SizedBox(width: 8),
            Text(formatDateTime(message.createdAt), style: textTheme.bodySmall),
          ],
        ),
        const SizedBox(height: 8),
        if (message.content.trim().isNotEmpty)
          _HistoryBubbleBody(role: message.role, text: message.content),
        for (final attachment in attachments) ...<Widget>[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ChatAttachmentView(attachment: attachment),
          ),
        ],
      ],
    );
  }
}

/// Small role pill: "Sen" (user), "Koç" (coach) or "Araç · tool name" (tool call).
class HistoryRoleBadge extends StatelessWidget {
  const HistoryRoleBadge({super.key, required this.role, this.toolName});

  final String role;
  final String? toolName;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final tool = toolName?.trim() ?? '';
    final label = switch (role) {
      'user' => 'Sen',
      'assistant' => 'Koç',
      _ => tool.isEmpty ? 'Araç' : 'Araç · $tool',
    };
    final (icon, background, foreground) = switch (role) {
      'user' => (Icons.person_outline, palette.primary.withValues(alpha: 0.15), palette.primary),
      'assistant' => (
        Icons.smart_toy_outlined,
        palette.accent.withValues(alpha: 0.3),
        palette.accentForeground,
      ),
      _ => (Icons.build_outlined, palette.muted, palette.mutedForeground),
    };
    return DecoratedBox(
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(999)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelMedium?.copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryBubbleBody extends StatelessWidget {
  const _HistoryBubbleBody({required this.role, required this.text});

  final String role;
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isUser = role == 'user';
    final content = ChatMessageText(text: text, isUser: isUser);
    if (role == 'assistant') {
      return ReceiptTape(padding: const EdgeInsets.fromLTRB(18, 20, 18, 20), child: content);
    }
    if (isUser) {
      return ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.84),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.primary,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(palette.radiusLarge),
              topRight: Radius.circular(palette.radiusLarge),
              bottomLeft: Radius.circular(palette.radiusLarge),
              bottomRight: const Radius.circular(6),
            ),
          ),
          child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), child: content),
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.muted.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(palette.radius),
        border: Border.all(color: palette.border.withValues(alpha: 0.4)),
      ),
      child: Padding(padding: const EdgeInsets.all(12), child: content),
    );
  }
}
