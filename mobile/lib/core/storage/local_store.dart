import 'dart:convert';

import 'package:cuzdan_kocu/models/auth_models.dart';
import 'package:cuzdan_kocu/models/chat_models.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persistence layer preserving all web storage keys (`cuzdan-kocu.*`) and
/// adding secure JWT token storage + custom backend URL override for mobile.
class LocalStore {
  LocalStore(this._prefs, {FlutterSecureStorage? secureStorage})
    : _secure = secureStorage ?? const FlutterSecureStorage();

  final SharedPreferences _prefs;
  final FlutterSecureStorage _secure;

  // Secure token keys
  static const String _kSessionToken = 'cuzdan-kocu.session-token';
  static const String _kActiveProfileToken = 'cuzdan-kocu.active-profile-token';

  // SharedPreferences keys (aligned with web)
  static const String kSessionUser = 'cuzdan-kocu.session-user';
  static const String kActiveProfileUser = 'cuzdan-kocu.active-profile.user';
  static const String kThemeMode = 'cuzdan-kocu.theme';
  static const String kApiBaseUrl = 'cuzdan-kocu.api-base-url';
  static const String kBellSeen = 'cuzdan-kocu.bell-seen';
  static const String kOnboardingTour = 'cuzdan-kocu.onboarding-tour';
  static const String kLearnProgress = 'cuzdan-kocu.learn.progress';
  static const String kWeeklyQuiz = 'cuzdan-kocu.weekly-quiz';
  static const String kVoiceHintShown = 'cuzdan-kocu.voice-hint-shown';
  static const String kEmailSummaryEnabled =
      'cuzdan-kocu.email-summary.enabled';
  static const String kActiveConversation =
      'cuzdan-kocu.chat.active-conversation';
  static const String kPendingChatMessage = 'cuzdan-kocu.chat.pending-message';

  // ---- Secure token helpers (with graceful fallback for tests/unsupported platforms) ----

  Future<void> _writeSecret(String key, String? value) async {
    try {
      if (value == null) {
        await _secure.delete(key: key);
      } else {
        await _secure.write(key: key, value: value);
      }
      await _prefs.remove('fallback.$key');
    } catch (_) {
      if (value == null) {
        await _prefs.remove('fallback.$key');
      } else {
        await _prefs.setString('fallback.$key', value);
      }
    }
  }

  Future<String?> _readSecret(String key) async {
    try {
      final val = await _secure.read(key: key);
      if (val != null) return val;
    } catch (_) {
      // Fallback below.
    }
    return _prefs.getString('fallback.$key');
  }

  // ---- Auth Session ----

  Future<void> saveSession(String token, AuthUser user) async {
    await _writeSecret(_kSessionToken, token);
    await _prefs.setString(kSessionUser, jsonEncode(user.toJson()));
  }

  Future<void> updateSessionUser(AuthUser user) async {
    await _prefs.setString(kSessionUser, jsonEncode(user.toJson()));
  }

  Future<String?> readSessionToken() => _readSecret(_kSessionToken);

  AuthUser? readSessionUser() {
    final raw = _prefs.getString(kSessionUser);
    if (raw == null || raw.isEmpty) return null;
    try {
      return AuthUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearSession() async {
    await _writeSecret(_kSessionToken, null);
    await _prefs.remove(kSessionUser);
    await clearActiveProfile();
    await clearActiveConversationId();
    await clearPendingChatMessage();
  }

  // ---- Active Child Profile ----

  Future<void> saveActiveProfile(ActiveChildProfile profile) async {
    await _writeSecret(_kActiveProfileToken, profile.backendToken);
    await _prefs.setString(
      kActiveProfileUser,
      jsonEncode(profile.user.toJson()),
    );
  }

  Future<ActiveChildProfile?> readActiveProfile() async {
    final token = await _readSecret(_kActiveProfileToken);
    final rawUser = _prefs.getString(kActiveProfileUser);
    if (token == null || token.isEmpty || rawUser == null || rawUser.isEmpty) {
      return null;
    }
    try {
      final user = AuthUser.fromJson(
        jsonDecode(rawUser) as Map<String, dynamic>,
      );
      return ActiveChildProfile(backendToken: token, user: user);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearActiveProfile() async {
    await _writeSecret(_kActiveProfileToken, null);
    await _prefs.remove(kActiveProfileUser);
  }

  // ---- Theme ----

  String? readThemeMode() => _prefs.getString(kThemeMode);

  Future<void> writeThemeMode(String mode) =>
      _prefs.setString(kThemeMode, mode);

  // ---- API Base URL Override ----

  String? readCustomApiUrl() => _prefs.getString(kApiBaseUrl);

  Future<void> writeCustomApiUrl(String? url) async {
    if (url == null || url.trim().isEmpty) {
      await _prefs.remove(kApiBaseUrl);
    } else {
      await _prefs.setString(kApiBaseUrl, url.trim());
    }
  }

  // ---- Notification Bell Seen IDs ----

  Set<String> readBellSeenIds() {
    final raw = _prefs.getString(kBellSeen);
    if (raw == null || raw.isEmpty) return <String>{};
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list.whereType<String>().toSet();
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> writeBellSeenIds(Set<String> ids) =>
      _prefs.setString(kBellSeen, jsonEncode(ids.toList()));

  // ---- Onboarding Tour ----

  String? readOnboardingStatus() => _prefs.getString(kOnboardingTour);

  Future<void> writeOnboardingStatus(String reason) =>
      _prefs.setString(kOnboardingTour, reason);

  // ---- Learn Progress ----

  List<String> readStartedLessonIds() {
    final raw = _prefs.getString(kLearnProgress);
    if (raw == null || raw.isEmpty) return const <String>[];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list.whereType<String>().toList();
    } catch (_) {
      return const <String>[];
    }
  }

  Future<void> writeStartedLessonIds(List<String> ids) =>
      _prefs.setString(kLearnProgress, jsonEncode(ids));

  // ---- Weekly Quiz ----

  Map<String, dynamic>? readWeeklyQuizAnswer() {
    final raw = _prefs.getString(kWeeklyQuiz);
    if (raw == null || raw.isEmpty) return null;
    try {
      final parsed = jsonDecode(raw);
      return parsed is Map<String, dynamic> ? parsed : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> writeWeeklyQuizAnswer({
    required String weekId,
    required int answeredIndex,
    required bool correct,
  }) => _prefs.setString(
    kWeeklyQuiz,
    jsonEncode(<String, dynamic>{
      'weekId': weekId,
      'answeredIndex': answeredIndex,
      'correct': correct,
    }),
  );

  // ---- Voice Hint ----

  bool readVoiceHintShown() => _prefs.getString(kVoiceHintShown) == '1';

  Future<void> markVoiceHintShown() => _prefs.setString(kVoiceHintShown, '1');

  // ---- Weekly Email Summary (mock preference) ----

  bool readEmailSummaryEnabled() =>
      _prefs.getString(kEmailSummaryEnabled) == 'on';

  Future<void> writeEmailSummaryEnabled(bool enabled) =>
      _prefs.setString(kEmailSummaryEnabled, enabled ? 'on' : 'off');

  // ---- Chat Session Handoff ----

  String? readActiveConversationId() => _prefs.getString(kActiveConversation);

  Future<void> writeActiveConversationId(String? id) async {
    if (id == null || id.isEmpty) {
      await _prefs.remove(kActiveConversation);
    } else {
      await _prefs.setString(kActiveConversation, id);
    }
  }

  Future<void> clearActiveConversationId() =>
      _prefs.remove(kActiveConversation);

  PendingChatMessage? readPendingChatMessage() {
    final raw = _prefs.getString(kPendingChatMessage);
    if (raw == null || raw.isEmpty) return null;
    try {
      final parsed = PendingChatMessage.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      if (parsed.message.trim().isEmpty || parsed.isExpired) {
        _prefs.remove(kPendingChatMessage);
        return null;
      }
      return parsed;
    } catch (_) {
      _prefs.remove(kPendingChatMessage);
      return null;
    }
  }

  Future<void> writePendingChatMessage({
    required String message,
    required String source,
    String? title,
    bool startNew = false,
  }) => _prefs.setString(
    kPendingChatMessage,
    jsonEncode(
      PendingChatMessage(
        message: message,
        source: source,
        title: title,
        startNew: startNew,
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
      ).toJson(),
    ),
  );

  Future<void> clearPendingChatMessage() => _prefs.remove(kPendingChatMessage);
}
