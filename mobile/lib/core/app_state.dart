import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cross-screen UI state: theme mode + pending chat handoffs.
///
/// Mirrors the web `lib/chat-session.ts` pending-message mechanism (learn and
/// dashboard screens hand a prefilled prompt to the chat screen) and the
/// manual light/dark toggle (no system-following, like `next-themes`).
class PendingChatMessage {
  PendingChatMessage({
    required this.message,
    required this.source,
    this.title,
    this.startNew = false,
  });

  final String message;
  final String source; // learn | dashboard | goals
  final String? title;
  final bool startNew;
  final DateTime createdAt = DateTime.now();

  bool get expired =>
      DateTime.now().difference(createdAt) > const Duration(minutes: 5);
}

class AppState extends ChangeNotifier {
  static const _themeKey = 'cuzdan-kocu.theme';
  static const _tourKey = 'cuzdan-kocu.onboarding-tour';
  static const _bellKey = 'cuzdan-kocu.bell-seen';
  static const _learnProgressKey = 'cuzdan-kocu.learn.progress';
  static const _quizKey = 'cuzdan-kocu.weekly-quiz';
  static const _threadKey = 'cuzdan-kocu.active-thread';

  bool _dark = false;
  bool get dark => _dark;

  PendingChatMessage? _pending;
  PendingChatMessage? get pending => _pending;

  /// Tab index the shell should show (used for deep-links from notifications).
  int? _requestedTab;
  int? takeRequestedTab() {
    final tab = _requestedTab;
    _requestedTab = null;
    return tab;
  }

  void requestTab(int index) {
    _requestedTab = index;
    notifyListeners();
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _dark = prefs.getBool(_themeKey) ?? false;
    notifyListeners();
  }

  Future<void> toggleTheme() async {
    _dark = !_dark;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_themeKey, _dark);
    notifyListeners();
  }

  void rememberPendingChatMessage(PendingChatMessage message) {
    _pending = message;
    notifyListeners();
  }

  PendingChatMessage? takePendingChatMessage() {
    final message = _pending;
    _pending = null;
    if (message != null && message.expired) return null;
    return message;
  }

  // --- Small persisted helpers (mirrors web localStorage keys) ---

  static Future<bool> tourSeen() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_tourKey) ?? false;
  }

  static Future<void> markTourSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_tourKey, true);
  }

  static Future<Set<String>> bellSeenIds() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_bellKey)?.toSet() ?? {};
  }

  static Future<void> markBellSeen(Iterable<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getStringList(_bellKey)?.toSet() ?? {};
    current.addAll(ids);
    await prefs.setStringList(_bellKey, current.toList());
  }

  static Future<Set<String>> startedLessons() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_learnProgressKey)?.toSet() ?? {};
  }

  static Future<void> markLessonStarted(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getStringList(_learnProgressKey)?.toSet() ?? {};
    current.add(id);
    await prefs.setStringList(_learnProgressKey, current.toList());
  }

  static Future<String?> quizAnswer(String weekId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('$_quizKey.$weekId');
  }

  static Future<void> saveQuizAnswer(String weekId, int index) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_quizKey.$weekId', '$index');
  }

  static Future<String?> activeThreadId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_threadKey);
  }

  static Future<void> saveActiveThreadId(String? id) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      await prefs.remove(_threadKey);
    } else {
      await prefs.setString(_threadKey, id);
    }
  }
}
