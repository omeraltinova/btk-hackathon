import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/storage/session_store.dart';
import '../models/models.dart';

/// Central app state — the mobile counterpart of the web's
/// NextAuth session + `active-profile.ts` + `kid-mode.tsx` trio.
///
/// - [session] is the logged-in parent/individual identity.
/// - [activeProfile] is an optional family-switch child profile whose JWT is
///   used by default (mirrors `useActiveProfile: true`). Family management
///   calls opt out exactly like the web.
/// - [isKidMode] derives purely from `age_status == 'minor'` of the effective
///   identity — same trigger as `KidModeProvider`, adult children keep the
///   classic UI.
class AppState extends ChangeNotifier {
  AppState({String? apiBaseUrl})
      : api = ApiClient(
          baseUrl: apiBaseUrl ?? defaultApiBaseUrl,
          tokenProvider: _tokenProvider,
        );

  /// Backend origin. Build-time override:
  /// `flutter run --dart-define=API_URL=http://192.168.1.10:8000`
  /// Android emulator needs `http://10.0.2.2:8000` for the host's localhost.
  static const defaultApiBaseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://localhost:8000',
  );

  static ({String token, AuthUser user})? _session;
  static ({String token, AuthUser user})? _activeProfile;

  late final ApiClient api;

  ({String token, AuthUser user})? get session => _session;
  ({String token, AuthUser user})? get activeProfile => _activeProfile;

  /// Effective identity: active child profile wins, exactly like the web's
  /// `pickIdentity(active ?? session)`.
  AuthUser? get effectiveUser => _activeProfile?.user ?? _session?.user;

  bool get isLoggedIn => _session != null;
  bool get isKidMode => effectiveUser?.ageStatus == 'minor';
  bool get hasActiveChild => _activeProfile != null;

  ThemeMode _themeMode = ThemeMode.light;
  ThemeMode get themeMode => _themeMode;
  bool get isDark => _themeMode == ThemeMode.dark;

  bool _bootstrapped = false;
  bool get bootstrapped => _bootstrapped;

  // ---- Token provider for ApiClient ----------------------------------------

  static Future<String?> _tokenProvider({bool useActiveProfile = true}) async {
    if (useActiveProfile && _activeProfile != null) {
      return _activeProfile!.token;
    }
    return _session?.token;
  }

  // ---- Bootstrap ------------------------------------------------------------

  Future<void> bootstrap() async {
    _session = await SessionStore.readSession();
    _activeProfile = await SessionStore.readActiveProfile();
    final theme = await SessionStore.readThemeMode();
    _themeMode = theme == 'dark' ? ThemeMode.dark : ThemeMode.light;
    _bootstrapped = true;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await SessionStore.saveThemeMode(mode == ThemeMode.dark ? 'dark' : 'light');
    notifyListeners();
  }

  // ---- Auth ------------------------------------------------------------------

  Future<void> login(String email, String password) async {
    final response = await api.requestJson<TokenResponse>(
      '/api/auth/login',
      method: 'POST',
      body: {'email': email.trim(), 'password': password},
      useActiveProfile: false,
      fromJson: (j) => TokenResponse.fromJson(Map<String, dynamic>.from(j)),
    );
    _session = (token: response.accessToken, user: response.user);
    _activeProfile = null;
    await SessionStore.saveSession(response);
    await SessionStore.clearActiveProfile();
    notifyListeners();
  }

  Future<void> register({
    required String email,
    required String password,
    required String name,
    String? birthDate,
    String role = 'individual',
    String financeLevel = 'beginner',
  }) async {
    final response = await api.requestJson<TokenResponse>(
      '/api/auth/register',
      method: 'POST',
      body: {
        'email': email.trim(),
        'password': password,
        'name': name.trim(),
        'birth_date': ?birthDate,
        'role': role,
        'finance_level': financeLevel,
      },
      useActiveProfile: false,
      fromJson: (j) => TokenResponse.fromJson(Map<String, dynamic>.from(j)),
    );
    _session = (token: response.accessToken, user: response.user);
    _activeProfile = null;
    await SessionStore.saveSession(response);
    await SessionStore.clearActiveProfile();
    notifyListeners();
  }

  Future<List<DemoAccount>> fetchDemoAccounts() => api.requestJson(
        '/api/auth/demo-accounts',
        useActiveProfile: false,
        fromJson: (j) => (j as List)
            .map((e) => DemoAccount.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );

  Future<void> refreshUser() async {
    // Default useActiveProfile: true — the effective identity (active child
    // profile when present) is what /api/auth/me must return.
    final user = await api.requestJson<AuthUser>(
      '/api/auth/me',
      fromJson: (j) => AuthUser.fromJson(Map<String, dynamic>.from(j)),
    );
    if (_activeProfile != null) {
      _activeProfile = (token: _activeProfile!.token, user: user);
      await SessionStore.saveActiveProfile(
        TokenResponse(accessToken: _activeProfile!.token, user: user),
      );
    } else if (_session != null) {
      _session = (token: _session!.token, user: user);
      await SessionStore.saveSession(
        TokenResponse(accessToken: _session!.token, user: user),
      );
    }
    notifyListeners();
  }

  Future<void> updateMe(Map<String, dynamic> payload) async {
    final user = await api.requestJson<AuthUser>(
      '/api/auth/me',
      method: 'PATCH',
      body: payload,
      fromJson: (j) => AuthUser.fromJson(Map<String, dynamic>.from(j)),
    );
    if (_activeProfile != null) {
      _activeProfile = (token: _activeProfile!.token, user: user);
      await SessionStore.saveActiveProfile(
        TokenResponse(accessToken: _activeProfile!.token, user: user),
      );
    } else if (_session != null) {
      _session = (token: _session!.token, user: user);
      await SessionStore.saveSession(
        TokenResponse(accessToken: _session!.token, user: user),
      );
    }
    notifyListeners();
  }

  Future<void> deleteMe(String currentPassword) => api.requestJson<void>(
        '/api/auth/me',
        method: 'DELETE',
        body: {'current_password': currentPassword},
        useActiveProfile: false,
        fromJson: (_) {},
      );

  Future<void> logout() async {
    _session = null;
    _activeProfile = null;
    await SessionStore.clearSession();
    await SessionStore.clearActiveProfile();
    await SessionStore.clearActiveConversationId();
    notifyListeners();
  }

  // ---- Family switch -----------------------------------------------------------

  /// Parent switches into a child profile — stores the child JWT as the active
  /// profile, same contract as `setActiveProfile()` on the web.
  Future<void> switchToChild(String childId) async {
    final response = await api.requestJson<TokenResponse>(
      '/api/family/switch/$childId',
      method: 'POST',
      useActiveProfile: false,
      fromJson: (j) => TokenResponse.fromJson(Map<String, dynamic>.from(j)),
    );
    _activeProfile = (token: response.accessToken, user: response.user);
    await SessionStore.saveActiveProfile(response);
    notifyListeners();
  }

  Future<void> switchBackToParent() async {
    _activeProfile = null;
    await SessionStore.clearActiveProfile();
    notifyListeners();
  }
}
