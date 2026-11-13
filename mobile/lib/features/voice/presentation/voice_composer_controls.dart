import 'package:flutter/material.dart';

// SHARED API (owned by the voice feature). Controls placed around the chat
// composer: press-to-record mic, the live voice session toggle and the inline
// status strip shown while a session runs. Keep the constructors stable.

class VoiceMicButton extends StatelessWidget {
  const VoiceMicButton({super.key});

  @override
  Widget build(BuildContext context) {
    return const IconButton(onPressed: null, icon: Icon(Icons.mic_none));
  }
}

class VoiceSessionButton extends StatelessWidget {
  const VoiceSessionButton({super.key});

  @override
  Widget build(BuildContext context) {
    return const IconButton(onPressed: null, icon: Icon(Icons.headphones_outlined));
  }
}

class VoiceSessionStrip extends StatelessWidget {
  const VoiceSessionStrip({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}
