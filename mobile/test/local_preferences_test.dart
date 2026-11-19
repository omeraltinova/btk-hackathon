import 'package:cuzdan_kocu/data/local_state.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const adult = AuthUser(
  id: 'adult',
  email: 'adult@example.com',
  name: 'Ayşe',
  role: 'parent',
  financeLevel: 'beginner',
  isDemo: false,
);
const child = AuthUser(
  id: 'child',
  email: 'child@example.com',
  name: 'Elif',
  role: 'child',
  financeLevel: 'child',
  isDemo: false,
);

class PreferenceSession extends SessionController {
  @override
  SessionState build() =>
      const SessionState(user: adult, token: 'parent', restoring: false);
  void switchChild() => state = state.copyWith(
    activeProfileUser: child,
    activeProfileToken: 'child',
  );
  void switchParent() => state = state.copyWith(clearActiveProfile: true);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'preferences survive a restart and do not mix family profiles',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      ProviderContainer createContainer() => ProviderContainer(
        overrides: [
          sessionProvider.overrideWith(PreferenceSession.new),
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
      );
      var container = createContainer();
      container.read(learnProgressProvider.notifier).markStarted('faiz');
      container
          .read(weeklyQuizProvider.notifier)
          .answer(weekId: '2026-20', answeredIndex: 1, correct: true);
      container.read(bellSeenProvider.notifier).markSeen(['insight-1']);
      container.read(themeModeProvider.notifier).toggle();
      container.read(emailSummaryEnabledProvider.notifier).toggle();
      await Future<void>.delayed(Duration.zero);
      final session =
          container.read(sessionProvider.notifier) as PreferenceSession;
      session.switchChild();
      expect(container.read(learnProgressProvider), isEmpty);
      expect(container.read(weeklyQuizProvider), isNull);
      expect(container.read(bellSeenProvider), isEmpty);
      expect(container.read(emailSummaryEnabledProvider), isFalse);
      container.read(learnProgressProvider.notifier).markStarted('butce');
      session.switchParent();
      expect(container.read(learnProgressProvider), {'faiz'});
      await Future<void>.delayed(Duration.zero);
      container.dispose();
      container = createContainer();
      expect(container.read(learnProgressProvider), {'faiz'});
      expect(container.read(weeklyQuizProvider)?.answeredIndex, 1);
      expect(container.read(bellSeenProvider), {'insight-1'});
      expect(container.read(themeModeProvider).mode, ThemeMode.dark);
      expect(container.read(emailSummaryEnabledProvider), isTrue);
      container.dispose();
    },
  );
}
