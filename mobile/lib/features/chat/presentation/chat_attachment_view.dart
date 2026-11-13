import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/models/chat_models.dart';

// SHARED API (owned by the chat core feature). Renders one persisted attachment
// (chart, concept image or report download card). Keep the constructor stable.
class ChatAttachmentView extends StatelessWidget {
  const ChatAttachmentView({super.key, required this.attachment});

  final ConversationAttachment attachment;

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}
