import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';

class SessionStore {
  SessionStore(this._prefs);

  final SharedPreferences _prefs;

  static const _keyParentSession = 'cuzdan_kocu.parent_session';
  static const _keyActiveProfile = 'cuzdan_kocu.active_profile';
  static const _keyThemeMode = 'cuzdan_kocu.theme_mode';
  static const _keyApiBaseUrl = 'cuzdan_kocu.api_base_url';
  static const _keyOnboardingTour = 'cuzdan_kocu.onboarding_tour';
  static const _keyWeeklyQuiz = 'cuzdan_kocu.weekly_quiz';
  static const _keyLessonsProgress = 'cuzdan_kocu.learn_progress';
  static const _keyBellSeen = 'cuzdan_kocu.bell_seen';
  static const _keyEmailSummary = 'cuzdan_kocu.email_summary_enabled';
  static const _keyVoiceHint = 'cuzdan_kocu.voice_hint_shown';
  static const _keyActiveConversation = 'cuzdan_kocu.active_conversation_id';

  static Future<SessionStore> create() async {
    final prefs = await SharedPreferences.getInstance();
    return SessionStore(prefs);
  }

  static String defaultBaseUrl() {
    const defined = String.fromEnvironment('API_BASE_URL');
    if (defined.isNotEmpty) {
      return defined.replaceAll(RegExp(r'/+$'), '');
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://127.0.0.1:8000';
  }

  String get apiBaseUrl {
    final saved = _prefs.getString(_keyApiBaseUrl)?.trim();
    if (saved != null && saved.isNotEmpty) {
      return saved.replaceAll(RegExp(r'/+$'), '');
    }
    return defaultBaseUrl();
  }

  Future<void> setApiBaseUrl(String? url) async {
    final normalized = (url ?? '').trim().replaceAll(RegExp(r'/+$'), '');
    if (normalized.isEmpty) {
      await _prefs.remove(_keyApiBaseUrl);
    } else {
      await _prefs.setString(_keyApiBaseUrl, normalized);
    }
  }

  TokenResponse? readParentSession() {
    final raw = _prefs.getString(_keyParentSession);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final session = TokenResponse.fromJson(decoded);
        if (session.accessToken.isNotEmpty) return session;
      }
    } catch (_) {
      // Ignore corrupt cache.
    }
    return null;
  }

  Future<void> writeParentSession(TokenResponse? session) async {
    if (session == null) {
      await _prefs.remove(_keyParentSession);
    } else {
      await _prefs.setString(_keyParentSession, jsonEncode(session.toJson()));
    }
  }

  TokenResponse? readActiveProfile() {
    final raw = _prefs.getString(_keyActiveProfile);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final session = TokenResponse.fromJson(decoded);
        if (session.accessToken.isNotEmpty) return session;
      }
    } catch (_) {
      // Ignore corrupt cache.
    }
    return null;
  }

  Future<void> writeActiveProfile(TokenResponse? profile) async {
    if (profile == null) {
      await _prefs.remove(_keyActiveProfile);
    } else {
      await _prefs.setString(_keyActiveProfile, jsonEncode(profile.toJson()));
    }
  }

  ThemeMode readThemeMode() {
    final raw = _prefs.getString(_keyThemeMode);
    if (raw == 'dark') return ThemeMode.dark;
    return ThemeMode.light; // Default matches web: explicit Light theme.
  }

  Future<void> writeThemeMode(ThemeMode mode) async {
    await _prefs.setString(_keyThemeMode, mode == ThemeMode.dark ? 'dark' : 'light');
  }

  String? readOnboardingTourStatus() => _prefs.getString(_keyOnboardingTour);

  Future<void> writeOnboardingTourStatus(String status) async {
    await _prefs.setString(_keyOnboardingTour, status);
  }

  ({String weekId, int answeredIndex, bool correct})? readWeeklyQuizAnswer() {
    final raw = _prefs.getString(_keyWeeklyQuiz);
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final weekId = map['weekId']?.toString();
      final index = map['answeredIndex'];
      final correct = map['correct'] == true;
      if (weekId != null && index is int) {
        return (weekId: weekId, answeredIndex: index, correct: correct);
      }
    } catch (_) {}
    return null;
  }

  Future<void> writeWeeklyQuizAnswer({
    required String weekId,
    required int answeredIndex,
    required bool correct,
  }) async {
    await _prefs.setString(
      _keyWeeklyQuiz,
      jsonEncode(<String, dynamic>{
        'weekId': weekId,
        'answeredIndex': answeredIndex,
        'correct': correct,
      }),
    );
  }

  List<String> readStartedLessons() {
    return _prefs.getStringList(_keyLessonsProgress) ?? const [];
  }

  Future<void> writeStartedLessons(List<String> ids) async {
    await _prefs.setStringList(_keyLessonsProgress, ids.toSet().toList());
  }

  Set<String> readBellSeenIds() {
    return (_prefs.getStringList(_keyBellSeen) ?? const []).toSet();
  }

  Future<void> writeBellSeenIds(Set<String> ids) async {
    await _prefs.setStringList(_keyBellSeen, ids.toList());
  }

  bool readEmailSummaryEnabled() => _prefs.getBool(_keyEmailSummary) ?? false;

  Future<void> writeEmailSummaryEnabled(bool enabled) async {
    await _prefs.setBool(_keyEmailSummary, enabled);
  }

  bool readVoiceHintDismissed() => _prefs.getBool(_keyVoiceHint) ?? false;

  Future<void> writeVoiceHintDismissed(bool dismissed) async {
    await _prefs.setBool(_keyVoiceHint, dismissed);
  }

  String? readActiveConversationId() {
    final value = _prefs.getString(_keyActiveConversation);
    return (value == null || value.isEmpty) ? null : value;
  }

  Future<void> writeActiveConversationId(String? id) async {
    if (id == null || id.isEmpty) {
      await _prefs.remove(_keyActiveConversation);
    } else {
      await _prefs.setString(_keyActiveConversation, id);
    }
  }
}
