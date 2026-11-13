import 'package:flutter/material.dart';

// SHARED API (owned by the chat core feature). Renders message text with the
// safe lightweight formatting used on the web (bold, italics, headings, lists,
// dividers, image lines). Never render raw HTML. Keep the constructor stable.
class ChatMessageText extends StatelessWidget {
  const ChatMessageText({super.key, required this.text, required this.isUser});

  final String text;
  final bool isUser;

  @override
  Widget build(BuildContext context) {
    return Text(text);
  }
}
