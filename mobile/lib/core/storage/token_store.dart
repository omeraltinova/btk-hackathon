import 'package:shared_preferences/shared_preferences.dart';

/// Local persistence for auth tokens, active child profile and UI prefs.
///
/// NOTE: `shared_preferences` is used for hackathon simplicity. In a production
/// build the JWT should move to Keychain/Keystore (`flutter_secure_storage`);
/// see `docs/mobile.md`.
class TokenStore {
  TokenStore(this._prefs);

  final SharedPreferences _prefs;

  static const _tokenKey = 'cuzdan.token';
  static const _userKey = 'cuzdan.user';
  static const _activeTokenKey = 'cuzdan.activeToken';
  static const _activeUserKey = 'cuzdan.activeUser';
  static const _baseUrlKey = 'cuzdan.baseUrl';
  static const _themeKey = 'cuzdan.theme';
  static const _weeklyEmailKey = 'cuzdan.weeklyEmail';
  static const _startedLessonsKey = 'cuzdan.startedLessons';
  static const _onboardingKey = 'cuzdan.onboardingSeen';

  static Future<TokenStore> create() async {
    final prefs = await SharedPreferences.getInstance();
    return TokenStore(prefs);
  }

  String? get token => _prefs.getString(_tokenKey);
  String? get userJson => _prefs.getString(_userKey);
  String? get activeToken => _prefs.getString(_activeTokenKey);
  String? get activeUserJson => _prefs.getString(_activeUserKey);
  String? get baseUrl => _prefs.getString(_baseUrlKey);
  String get themeMode => _prefs.getString(_themeKey) ?? 'light';
  bool get weeklyEmail => _prefs.getBool(_weeklyEmailKey) ?? false;
  bool get onboardingSeen => _prefs.getBool(_onboardingKey) ?? false;

  Set<String> get startedLessons =>
      (_prefs.getStringList(_startedLessonsKey) ?? const <String>[]).toSet();

  Future<void> saveSession(String token, String userJson) async {
    await _prefs.setString(_tokenKey, token);
    await _prefs.setString(_userKey, userJson);
  }

  Future<void> saveActiveProfile(String token, String userJson) async {
    await _prefs.setString(_activeTokenKey, token);
    await _prefs.setString(_activeUserKey, userJson);
  }

  Future<void> clearActiveProfile() async {
    await _prefs.remove(_activeTokenKey);
    await _prefs.remove(_activeUserKey);
  }

  Future<void> clearSession() async {
    await _prefs.remove(_tokenKey);
    await _prefs.remove(_userKey);
    await clearActiveProfile();
  }

  Future<void> setBaseUrl(String value) => _prefs.setString(_baseUrlKey, value);
  Future<void> setThemeMode(String value) => _prefs.setString(_themeKey, value);
  Future<void> setWeeklyEmail(bool value) =>
      _prefs.setBool(_weeklyEmailKey, value);
  Future<void> setOnboardingSeen(bool value) =>
      _prefs.setBool(_onboardingKey, value);

  Future<void> addStartedLesson(String id) async {
    final current = startedLessons..add(id);
    await _prefs.setStringList(_startedLessonsKey, current.toList()..sort());
  }
}
