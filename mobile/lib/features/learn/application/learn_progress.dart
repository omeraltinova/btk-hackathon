import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/storage/app_preferences.dart';

/// Same key as the web (`cuzdan-kocu.learn.progress`). The web badge shelf reads it there.
const String learnProgressStorageKey = 'cuzdan-kocu.learn.progress';

/// Ids of lessons the user has started. "Started" is not "completed"; it is local to this device.
class LearnProgressController extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    final saved = ref.read(sharedPreferencesProvider).getStringList(learnProgressStorageKey);
    return <String>{...?saved};
  }

  void markStarted(String lessonId) {
    if (state.contains(lessonId)) return;
    state = <String>{...state, lessonId};
    unawaited(
      ref.read(sharedPreferencesProvider).setStringList(learnProgressStorageKey, state.toList()),
    );
  }
}

final learnProgressProvider = NotifierProvider<LearnProgressController, Set<String>>(
  LearnProgressController.new,
);
