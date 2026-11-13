import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/storage/app_preferences.dart';

const String _seenKey = 'cuzdan-kocu.bell-seen';

/// Insight ids the user has already seen ("okundu" state), kept on this device.
/// Insight ids are unique per user, so one shared set is enough across profiles.
class SeenInsightsController extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    ref.watch(activeScopeProvider);
    final saved = ref.read(sharedPreferencesProvider).getStringList(_seenKey);
    return (saved ?? const <String>[]).toSet();
  }

  void markAll(Iterable<String> insightIds) {
    final next = <String>{...state, ...insightIds};
    if (next.length == state.length) return;
    state = next;
    unawaited(ref.read(sharedPreferencesProvider).setStringList(_seenKey, next.toList()));
  }
}

final seenInsightIdsProvider = NotifierProvider<SeenInsightsController, Set<String>>(
  SeenInsightsController.new,
);
