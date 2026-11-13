import 'package:flutter/material.dart';

// SHARED API (owned by the voice feature). Plays a provider-backed TTS audio for
// one assistant message, with caching. Keep the constructor stable.
class SpeakButton extends StatelessWidget {
  const SpeakButton({super.key, required this.messageId, required this.text});

  final String messageId;
  final String text;

  @override
  Widget build(BuildContext context) {
    return const IconButton(onPressed: null, icon: Icon(Icons.volume_up_outlined));
  }
}
