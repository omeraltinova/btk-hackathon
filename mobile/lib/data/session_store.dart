import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models/user.dart';

/// Persisted session state: base auth token + optional active child profile.
///
/// Mirrors the web's NextAuth session + `cuzdan-kocu.active-profile` storage:
/// - [baseToken]: the JWT of the logged-in parent/individual.
/// - [activeProfile]: when family-switch is used, the child's token + user.
///   All API calls prefer the active profile token.
class SessionStore {
  SessionStore._();

  static final SessionStore instance = SessionStore._();

  static const String _kBaseToken = 'cuzdan.baseToken';
  static const String _kBaseUser = 'cuzdan.baseUser';
  static const String _kActiveProfile = 'cuzdan.activeProfile';
  static const String _kThemeMode = 'cuzdan.themeMode';
  static const String _kAutoTts = 'cuzdan.autoTts';

  SharedPreferences? _prefs;

  Future<SharedPreferences> get _db async =>
      _prefs ??= await SharedPreferences.getInstance();

  // ---- Base session ----

  Future<String?> baseToken() async => (await _db).getString(_kBaseToken);

  Future<AuthUser?> baseUser() async {
    final String? raw = (await _db).getString(_kBaseUser);
    if (raw == null) return null;
    try {
      return AuthUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on FormatException {
      return null;
    }
  }

  Future<void> saveBaseSession(TokenResponse token) async {
    final SharedPreferences db = await _db;
    await db.setString(_kBaseToken, token.accessToken);
    await db.setString(_kBaseUser, jsonEncode(token.user.toJson()));
  }

  Future<void> clearBaseSession() async {
    final SharedPreferences db = await _db;
    await db.remove(_kBaseToken);
    await db.remove(_kBaseUser);
    await clearActiveProfile();
  }

  // ---- Active profile (family switch) ----

  Future<String?> backendToken() async {
    final SharedPreferences db = await _db;
    final String? active = db.getString('$_kActiveProfile.token');
    return active ?? db.getString(_kBaseToken);
  }

  /// The effective user (active child profile when set, else base user).
  Future<AuthUser?> effectiveUser() async {
    final SharedPreferences db = await _db;
    final String? raw = db.getString('$_kActiveProfile.user');
    if (raw != null) {
      try {
        return AuthUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } on FormatException {
        // fall through to base user
      }
    }
    return baseUser();
  }

  Future<bool> hasActiveProfile() async =>
      ((await _db).getString('$_kActiveProfile.token')) != null;

  Future<void> saveActiveProfile(TokenResponse token) async {
    final SharedPreferences db = await _db;
    await db.setString('$_kActiveProfile.token', token.accessToken);
    await db.setString('$_kActiveProfile.user', jsonEncode(token.user.toJson()));
  }

  Future<void> clearActiveProfile() async {
    final SharedPreferences db = await _db;
    await db.remove('$_kActiveProfile.token');
    await db.remove('$_kActiveProfile.user');
  }

  // ---- Preferences ----

  Future<ThemeModePref> themeMode() async {
    final String? raw = (await _db).getString(_kThemeMode);
    return ThemeModePref.values.firstWhere(
      (m) => m.name == raw,
      orElse: () => ThemeModePref.system,
    );
  }

  Future<void> saveThemeMode(ThemeModePref mode) async =>
      (await _db).setString(_kThemeMode, mode.name);

  Future<bool> autoTts() async => (await _db).getBool(_kAutoTts) ?? false;

  Future<void> saveAutoTts(bool value) async => (await _db).setBool(_kAutoTts, value);
}

enum ThemeModePref { system, light, dark }
