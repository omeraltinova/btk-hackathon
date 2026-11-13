import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../models/models.dart';

/// Persists the parent session and the family-switch active profile.
///
/// Mirrors `frontend/lib/active-profile.ts`: the parent identity lives in the
/// NextAuth session there; on mobile it lives in SharedPreferences. When a
/// parent switches into a child profile the child's JWT + user are stored
/// separately and API calls default to the active profile token, while
/// family-management calls opt out exactly like `useActiveProfile: false`.
class SessionStore {
  SessionStore._();

  static const _sessionKey = 'cuzdan-kocu.session';
  static const _activeProfileKey = 'cuzdan-kocu.active-profile';
  static const _themeKey = 'cuzdan-kocu.theme';
  static const _weeklyEmailKey = 'cuzdan-kocu.weekly-email-summary';
  static const _lessonProgressKey = 'cuzdan-kocu.learn.started-lessons';
  static const _pendingChatKey = 'cuzdan-kocu.chat.pending-message';
  static const _activeConversationKey = 'cuzdan-kocu.chat.active-conversation';

  static SharedPreferences? _prefs;

  static Future<SharedPreferences> get prefs async =>
      _prefs ??= await SharedPreferences.getInstance();

  // ---- Session (parent / individual login) --------------------------------

  static Future<void> saveSession(TokenResponse response) async {
    final p = await prefs;
    await p.setString(
      _sessionKey,
      jsonEncode({
        'access_token': response.accessToken,
        'user': response.user.toJson(),
      }),
    );
  }

  static Future<({String token, AuthUser user})?> readSession() async {
    final p = await prefs;
    final raw = p.getString(_sessionKey);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final token = json['access_token'] as String?;
      final userJson = json['user'];
      if (token == null || userJson is! Map) return null;
      return (
        token: token,
        user: AuthUser.fromJson(Map<String, dynamic>.from(userJson)),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearSession() async {
    final p = await prefs;
    await p.remove(_sessionKey);
  }

  // ---- Active profile (family switch → child) ------------------------------

  static Future<void> saveActiveProfile(TokenResponse response) async {
    final p = await prefs;
    await p.setString(
      _activeProfileKey,
      jsonEncode({
        'access_token': response.accessToken,
        'user': response.user.toJson(),
      }),
    );
  }

  static Future<({String token, AuthUser user})?> readActiveProfile() async {
    final p = await prefs;
    final raw = p.getString(_activeProfileKey);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final token = json['access_token'] as String?;
      final userJson = json['user'];
      if (token == null || userJson is! Map) return null;
      return (
        token: token,
        user: AuthUser.fromJson(Map<String, dynamic>.from(userJson)),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearActiveProfile() async {
    final p = await prefs;
    await p.remove(_activeProfileKey);
  }

  // ---- Preferences ----------------------------------------------------------

  static Future<String?> readThemeMode() async =>
      (await prefs).getString(_themeKey);

  static Future<void> saveThemeMode(String mode) async =>
      (await prefs).setString(_themeKey, mode);

  static Future<bool> readWeeklyEmailSummary() async =>
      (await prefs).getBool(_weeklyEmailKey) ?? false;

  static Future<void> saveWeeklyEmailSummary(bool value) async =>
      (await prefs).setBool(_weeklyEmailKey, value);

  static Future<Set<String>> readStartedLessons() async =>
      ((await prefs).getStringList(_lessonProgressKey) ?? const [])
          .toSet();

  static Future<void> saveStartedLessons(Set<String> keys) async =>
      (await prefs).setStringList(_lessonProgressKey, keys.toList());

  static Future<void> savePendingChatMessage(Map<String, dynamic> payload) async =>
      (await prefs).setString(_pendingChatKey, jsonEncode(payload));

  static Future<Map<String, dynamic>?> readPendingChatMessage() async {
    final raw = (await prefs).getString(_pendingChatKey);
    if (raw == null) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearPendingChatMessage() async =>
      (await prefs).remove(_pendingChatKey);

  static Future<void> saveActiveConversationId(String id) async =>
      (await prefs).setString(_activeConversationKey, id);

  static Future<String?> readActiveConversationId() async =>
      (await prefs).getString(_activeConversationKey);

  static Future<void> clearActiveConversationId() async =>
      (await prefs).remove(_activeConversationKey);
}
