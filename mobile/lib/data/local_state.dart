/// Chat session state — mobile counterpart of `frontend/lib/chat-session.ts`.
///
/// The web keeps the active conversation id in sessionStorage and a pending
/// cross-page message with a 5-minute TTL. The mobile app is a single
/// process, so an in-memory notifier is the faithful equivalent.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  String? build() => null;

  void rememberActiveConversationId(String? id) {
    state = id;
  }

  void clear() => state = null;
}

final activeConversationIdProvider =
    NotifierProvider<ChatSessionController, String?>(
        ChatSessionController.new);

class PendingChatController extends Notifier<PendingChatMessage?> {
  @override
  PendingChatMessage? build() => null;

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
        PendingChatController.new);

/// Learn progress — mirrors `localStorage["cuzdan-kocu.learn.progress"]`.
class LearnProgressController extends Notifier<Set<String>> {
  @override
  Set<String> build() => {};

  void markStarted(String lessonId) {
    state = {...state, lessonId};
  }
}

final learnProgressProvider =
    NotifierProvider<LearnProgressController, Set<String>>(
        LearnProgressController.new);

/// Weekly quiz state — mirrors `localStorage["cuzdan-kocu.weekly-quiz"]`.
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
  @override
  WeeklyQuizState? build() => null;

  void answer({required String weekId, required int answeredIndex, required bool correct}) {
    state = WeeklyQuizState(
      weekId: weekId,
      answeredIndex: answeredIndex,
      correct: correct,
    );
  }
}

final weeklyQuizProvider =
    NotifierProvider<WeeklyQuizController, WeeklyQuizState?>(
        WeeklyQuizController.new);

/// Bell "seen" insight ids — mirrors `localStorage["cuzdan-kocu.bell-seen"]`.
class BellSeenController extends Notifier<Set<String>> {
  @override
  Set<String> build() => {};

  void markSeen(Iterable<String> ids) {
    state = {...state, ...ids};
  }
}

final bellSeenProvider = NotifierProvider<BellSeenController, Set<String>>(
    BellSeenController.new);

/// Theme mode preference.
class ThemeModeController extends Notifier<ThemeModeNotifierState> {
  @override
  ThemeModeNotifierState build() => const ThemeModeNotifierState();

  void toggle() {
    final next =
        state.mode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    state = ThemeModeNotifierState(mode: next);
  }
}

class ThemeModeNotifierState {
  final ThemeMode mode;
  const ThemeModeNotifierState({this.mode = ThemeMode.light});
}

final themeModeProvider =
    NotifierProvider<ThemeModeController, ThemeModeNotifierState>(
        ThemeModeController.new);

/// Email summary toggle (mock, local-only) — mirrors web's localStorage flag.
class EmailSummaryController extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;
}

final emailSummaryEnabledProvider =
    NotifierProvider<EmailSummaryController, bool>(EmailSummaryController.new);
