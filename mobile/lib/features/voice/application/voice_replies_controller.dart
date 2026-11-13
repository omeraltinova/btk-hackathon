import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/auth/kid_mode.dart';

/// "Sesli oku": whether finished coach answers are read aloud. Kids start with it on, as
/// on the web. A profile switch that changes kid mode resets the choice to that default.
class VoiceRepliesController extends Notifier<bool> {
  @override
  bool build() => ref.watch(isKidModeProvider);

  void toggle() => state = !state;
}

final voiceRepliesProvider = NotifierProvider<VoiceRepliesController, bool>(
  VoiceRepliesController.new,
);
