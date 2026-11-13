import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/storage/app_preferences.dart';

/// The one-time microphone tip above the Koç composer. It hides after eight seconds,
/// on its close button, or on the first mic or voice press, and never returns once seen.
/// The web keeps the same flag in localStorage under the same key.
class VoiceHintController extends Notifier<bool> {
  static const String _seenKey = 'cuzdan-kocu.voice-hint-shown';
  static const Duration _visibleFor = Duration(seconds: 8);

  Timer? _timer;

  @override
  bool build() {
    ref.onDispose(() => _timer?.cancel());
    if (ref.read(sharedPreferencesProvider).getString(_seenKey) != null) return false;
    _timer = Timer(_visibleFor, dismiss);
    return true;
  }

  void dismiss() {
    _timer?.cancel();
    _timer = null;
    if (!state) return;
    state = false;
    ref.read(sharedPreferencesProvider).setString(_seenKey, '1');
  }
}

final voiceHintProvider = NotifierProvider<VoiceHintController, bool>(VoiceHintController.new);
