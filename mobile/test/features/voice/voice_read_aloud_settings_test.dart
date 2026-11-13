import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuzdan_kocu/core/auth/kid_mode.dart';
import 'package:cuzdan_kocu/core/storage/app_preferences.dart';
import 'package:cuzdan_kocu/features/voice/application/voice_hint_controller.dart';
import 'package:cuzdan_kocu/features/voice/application/voice_replies_controller.dart';

void main() {
  test('kids start with read-aloud on, as on the web', () {
    final container = ProviderContainer(
      overrides: [isKidModeProvider.overrideWithValue(true)],
    );
    addTearDown(container.dispose);

    expect(container.read(voiceRepliesProvider), isTrue);
    container.read(voiceRepliesProvider.notifier).toggle();
    expect(container.read(voiceRepliesProvider), isFalse);
  });

  test('adults start with read-aloud off', () {
    final container = ProviderContainer(
      overrides: [isKidModeProvider.overrideWithValue(false)],
    );
    addTearDown(container.dispose);

    expect(container.read(voiceRepliesProvider), isFalse);
    container.read(voiceRepliesProvider.notifier).toggle();
    expect(container.read(voiceRepliesProvider), isTrue);
  });

  test('the voice tip is shown once, then stays hidden for good', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();

    final first = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(first.dispose);
    expect(first.read(voiceHintProvider), isTrue);
    first.read(voiceHintProvider.notifier).dismiss();
    expect(first.read(voiceHintProvider), isFalse);
    expect(prefs.getString('cuzdan-kocu.voice-hint-shown'), '1');

    final later = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(later.dispose);
    expect(later.read(voiceHintProvider), isFalse);
  });
}
