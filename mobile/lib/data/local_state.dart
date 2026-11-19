/// Chat session state — mobile counterpart of `frontend/lib/chat-session.ts`.
///
/// The web keeps the active conversation id in sessionStorage and a pending
/// cross-page message with a 5-minute TTL. The mobile app is a single
/// process, so an in-memory notifier is the faithful equivalent.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'session.dart';

final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

String? _profileKey(Ref ref, String name) {
  final userId = ref.watch(
    sessionProvider.select((s) => s.isLoggedIn ? s.effectiveUser.id : null),
  );
  return userId == null ? null : 'cuzdan.$userId.$name';
}

void _save(Future<bool> operation) {
  unawaited(operation.catchError((Object _) => false));
}

class PendingChatMessage {
  final String message;
  final String source; // "learn" | "dashboard"
  final String? title;
  final bool startNew;
  final DateTime createdAt;

  const PendingChatMessage({
    required this.message,
    required this.source,
    this.title,
    this.startNew = false,
    required this.createdAt,
  });

  bool get isExpired =>
      DateTime.now().difference(createdAt).inMilliseconds > 5 * 60 * 1000;
}

class ChatSessionController extends Notifier<String?> {
  @override
  String? build() {
    ref.watch(
      sessionProvider.select((s) => s.isLoggedIn ? s.effectiveUser.id : null),
    );
    return null;
  }

  void rememberActiveConversationId(String? id) {
    state = id;
  }

  void clear() => state = null;
}

final activeConversationIdProvider =
    NotifierProvider<ChatSessionController, String?>(ChatSessionController.new);

class PendingChatController extends Notifier<PendingChatMessage?> {
  @override
  PendingChatMessage? build() {
    ref.watch(
      sessionProvider.select((s) => s.isLoggedIn ? s.effectiveUser.id : null),
    );
    return null;
  }

  void setPendingChatMessage({
    required String message,
    required String source,
    String? title,
    bool startNew = false,
  }) {
    state = PendingChatMessage(
      message: message,
      source: source,
      title: title,
      startNew: startNew,
      createdAt: DateTime.now(),
    );
  }

  PendingChatMessage? takePendingChatMessage() {
    final pending = state;
    state = null;
    if (pending == null || pending.isExpired) return null;
    return pending;
  }

  void clear() => state = null;
}

final pendingChatMessageProvider =
    NotifierProvider<PendingChatController, PendingChatMessage?>(
      PendingChatController.new,
    );

/// Lesson progress is local to the active profile and survives app restarts.
class LearnProgressController extends Notifier<Set<String>> {
  String? _key;
  SharedPreferences? _prefs;

  @override
  Set<String> build() {
    _key = _profileKey(ref, 'learn');
    _prefs = ref.watch(sharedPreferencesProvider);
    return _key == null ? {} : (_prefs?.getStringList(_key!) ?? []).toSet();
  }

  void markStarted(String lessonId) {
    state = {...state, lessonId};
    if (_key != null && _prefs != null) {
      _save(_prefs!.setStringList(_key!, state.toList()));
    }
  }
}

final learnProgressProvider =
    NotifierProvider<LearnProgressController, Set<String>>(
      LearnProgressController.new,
    );

class WeeklyQuizState {
  final String weekId;
  final int answeredIndex;
  final bool correct;
  const WeeklyQuizState({
    required this.weekId,
    required this.answeredIndex,
    required this.correct,
  });
}

class WeeklyQuizController extends Notifier<WeeklyQuizState?> {
  String? _key;
  SharedPreferences? _prefs;
  @override
  WeeklyQuizState? build() {
    _key = _profileKey(ref, 'weekly-quiz-v2');
    _prefs = ref.watch(sharedPreferencesProvider);
    final raw = _key == null ? null : _prefs?.getString(_key!);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return WeeklyQuizState(
        weekId: json['weekId'] as String,
        answeredIndex: json['answeredIndex'] as int,
        correct: json['correct'] as bool,
      );
    } catch (_) {
      return null;
    }
  }

  void answer({
    required String weekId,
    required int answeredIndex,
    required bool correct,
  }) {
    state = WeeklyQuizState(
      weekId: weekId,
      answeredIndex: answeredIndex,
      correct: correct,
    );
    if (_key != null && _prefs != null) {
      _save(
        _prefs!.setString(
          _key!,
          jsonEncode({
            'weekId': weekId,
            'answeredIndex': answeredIndex,
            'correct': correct,
          }),
        ),
      );
    }
  }
}

final weeklyQuizProvider =
    NotifierProvider<WeeklyQuizController, WeeklyQuizState?>(
      WeeklyQuizController.new,
    );

class BellSeenController extends Notifier<Set<String>> {
  String? _key;
  SharedPreferences? _prefs;
  @override
  Set<String> build() {
    _key = _profileKey(ref, 'bell-seen');
    _prefs = ref.watch(sharedPreferencesProvider);
    return _key == null ? {} : (_prefs?.getStringList(_key!) ?? []).toSet();
  }

  void markSeen(Iterable<String> ids) {
    state = {...state, ...ids};
    if (_key != null && _prefs != null) {
      _save(_prefs!.setStringList(_key!, state.toList()));
    }
  }
}

final bellSeenProvider = NotifierProvider<BellSeenController, Set<String>>(
  BellSeenController.new,
);

class ThemeModeController extends Notifier<ThemeModeNotifierState> {
  @override
  ThemeModeNotifierState build() => ThemeModeNotifierState(
    mode:
        ref.watch(sharedPreferencesProvider)?.getBool('cuzdan.dark-theme') ==
            true
        ? ThemeMode.dark
        : ThemeMode.light,
  );

  void toggle() {
    final next = state.mode == ThemeMode.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    state = ThemeModeNotifierState(mode: next);
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs != null) {
      _save(prefs.setBool('cuzdan.dark-theme', next == ThemeMode.dark));
    }
  }
}

class ThemeModeNotifierState {
  final ThemeMode mode;
  const ThemeModeNotifierState({this.mode = ThemeMode.light});
}

final themeModeProvider =
    NotifierProvider<ThemeModeController, ThemeModeNotifierState>(
      ThemeModeController.new,
    );

/// This setting is a local demo, just like the web's weekly-email toggle.
class EmailSummaryController extends Notifier<bool> {
  String? _key;
  SharedPreferences? _prefs;
  @override
  bool build() {
    _key = _profileKey(ref, 'email-summary');
    _prefs = ref.watch(sharedPreferencesProvider);
    return _key == null ? false : (_prefs?.getBool(_key!) ?? false);
  }

  void toggle() {
    state = !state;
    if (_key != null && _prefs != null) _save(_prefs!.setBool(_key!, state));
  }
}

final emailSummaryEnabledProvider =
    NotifierProvider<EmailSummaryController, bool>(EmailSummaryController.new);
