import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/features/chat/application/chat_state.dart';
import 'package:cuzdan_kocu/features/chat/presentation/chat_approval_card.dart';
import 'package:cuzdan_kocu/features/chat/presentation/chat_attachment_view.dart';
import 'package:cuzdan_kocu/features/chat/presentation/chat_message_text.dart';
import 'package:cuzdan_kocu/features/voice/presentation/speak_button.dart';

const String _assistantLabel = 'Cüzdan Koçu';
const String _userLabel = 'Sen';
const String _placeholder = 'Yanıt hazırlanıyor...';
const String _retryLabel = 'Tekrar dene';

/// One message. The Koç answer sits on a receipt tape with its attachments,
/// approval card and read-aloud button; the user's message sits on a primary bubble.
class ChatMessageBubble extends StatelessWidget {
  const ChatMessageBubble({
    super.key,
    required this.bubble,
    required this.disabled,
    required this.onApprovalDecision,
    this.onRetry,
  });

  final ChatBubble bubble;
  final bool disabled;
  final void Function(ChatApprovalRequest approval, bool approved) onApprovalDecision;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return bubble.isUser ? _userBubble(context) : _assistantBubble(context);
  }

  Widget _assistantBubble(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final approval = bubble.approval;
    final showsPlaceholder = bubble.isStreaming && bubble.text.isEmpty;
    final canSpeak = !bubble.isStreaming && !bubble.isError && bubble.text.trim().isNotEmpty;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: palette.primary,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
              bottomLeft: Radius.circular(16),
              bottomRight: Radius.circular(8),
            ),
          ),
          child: Icon(Icons.smart_toy_outlined, size: 20, color: palette.primaryForeground),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ReceiptTape(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(child: Text(_assistantLabel, style: textTheme.labelMedium)),
                    if (canSpeak) SpeakButton(messageId: bubble.id, text: bubble.text),
                  ],
                ),
                const SizedBox(height: 8),
                if (bubble.isError)
                  Text(
                    bubble.text,
                    style: textTheme.bodyMedium?.copyWith(color: palette.destructive),
                  )
                else if (showsPlaceholder)
                  Text(
                    _placeholder,
                    style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
                  )
                else if (bubble.text.isNotEmpty)
                  ChatMessageText(text: bubble.text, isUser: false),
                for (final attachment in bubble.attachments) ...<Widget>[
                  const SizedBox(height: 12),
                  ChatAttachmentView(attachment: attachment),
                ],
                if (approval != null) ...<Widget>[
                  const SizedBox(height: 12),
                  ChatApprovalCard(
                    approval: approval,
                    disabled: disabled,
                    onDecision: (approved) => onApprovalDecision(approval, approved),
                  ),
                ],
                if (bubble.isError && onRetry != null) ...<Widget>[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh),
                    label: const Text(_retryLabel),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _userBubble(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final maxWidth = MediaQuery.sizeOf(context).width * 0.82;
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.primary,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(22),
              topRight: Radius.circular(22),
              bottomLeft: Radius.circular(22),
              bottomRight: Radius.circular(10),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  _userLabel,
                  style: textTheme.labelMedium?.copyWith(color: palette.primaryForeground),
                ),
                const SizedBox(height: 6),
                ChatMessageText(text: bubble.text, isUser: true),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
