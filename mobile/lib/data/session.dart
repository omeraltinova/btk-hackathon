/// Session controller — mobile counterpart of the web's NextAuth session +
/// `active-profile` mechanism.
///
/// - Main login token (parent/individual/child) persisted in secure storage.
/// - Active child profile (parent switched via family screen) persisted
///   separately; while set, every API call uses the child token and the UI
///   renders kid mode when `age_status == 'minor'`.
library;

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api_client.dart';
import 'models.dart';

class SessionState {
  final AuthUser? user;
  final String? token;
  final AuthUser? activeProfileUser;
  final String? activeProfileToken;
  final bool restoring;

  const SessionState({
    this.user,
    this.token,
    this.activeProfileUser,
    this.activeProfileToken,
    this.restoring = true,
  });

  bool get isLoggedIn => token != null && user != null;

  /// Effective identity: active child profile overrides the session user.
  AuthUser get effectiveUser => activeProfileUser ?? user!;

  bool get hasActiveProfile => activeProfileToken != null;

  bool get isKid => effectiveUser.isMinor;

  SessionState copyWith({
    AuthUser? user,
    String? token,
    bool clearUser = false,
    bool clearToken = false,
    AuthUser? activeProfileUser,
    String? activeProfileToken,
    bool clearActiveProfile = false,
    bool? restoring,
  }) =>
      SessionState(
        user: clearUser ? null : (user ?? this.user),
        token: clearToken ? null : (token ?? this.token),
        activeProfileUser:
            clearActiveProfile ? null : (activeProfileUser ?? this.activeProfileUser),
        activeProfileToken: clearActiveProfile
            ? null
            : (activeProfileToken ?? this.activeProfileToken),
        restoring: restoring ?? this.restoring,
      );
}

class SessionController extends Notifier<SessionState> {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  static const _tokenKey = 'cuzdan-kocu.token';
  static const _userKey = 'cuzdan-kocu.user';
  static const _activeProfileKey = 'cuzdan-kocu.active-profile';

  @override
  SessionState build() {
    restore();
    return const SessionState();
  }

  Future<void> restore() async {
    try {
      final token = await _storage.read(key: _tokenKey);
      final userRaw = await _storage.read(key: _userKey);
      final activeRaw = await _storage.read(key: _activeProfileKey);

      AuthUser? activeUser;
      String? activeToken;
      if (activeRaw != null) {
        try {
          final decoded = jsonDecode(activeRaw) as Map<String, dynamic>;
          activeToken = decoded['backendToken'] as String?;
          activeUser = AuthUser.fromJson(decoded['user'] as Map<String, dynamic>);
        } catch (_) {
          await _storage.delete(key: _activeProfileKey);
        }
      }

      if (token != null && userRaw != null) {
        final user = AuthUser.fromJson(jsonDecode(userRaw) as Map<String, dynamic>);
        state = SessionState(
          user: user,
          token: token,
          activeProfileUser: activeUser,
          activeProfileToken: activeToken,
          restoring: false,
        );
      } else {
        state = SessionState(restoring: false);
      }
    } catch (_) {
      state = SessionState(restoring: false);
    }
  }

  String? get effectiveToken =>
      state.activeProfileToken ?? state.token;

  /// The main (parent/individual) token — used by family/account endpoints
  /// that must not run under a child-profile override.
  String? get parentToken => state.token;

  Future<void> applyTokenResponse(TokenResponse response) async {
    await _storage.write(key: _tokenKey, value: response.accessToken);
    await _storage.write(key: _userKey, value: jsonEncode(response.user.toJson()));
    // A fresh login clears any leftover child-profile override.
    await _storage.delete(key: _activeProfileKey);
    state = SessionState(
      user: response.user,
      token: response.accessToken,
      restoring: false,
    );
  }

  Future<void> updateSessionUser(AuthUser user) async {
    await _storage.write(key: _userKey, value: jsonEncode(user.toJson()));
    if (state.activeProfileToken == null) {
      state = state.copyWith(user: user);
    }
  }

  Future<void> setActiveProfile(TokenResponse response) async {
    await _storage.write(
      key: _activeProfileKey,
      value: jsonEncode({
        'backendToken': response.accessToken,
        'user': response.user.toJson(),
      }),
    );
    state = state.copyWith(
      activeProfileUser: response.user,
      activeProfileToken: response.accessToken,
    );
  }

  Future<void> clearActiveProfile() async {
    await _storage.delete(key: _activeProfileKey);
    state = state.copyWith(clearActiveProfile: true);
  }

  Future<void> logout() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
    await _storage.delete(key: _activeProfileKey);
    state = const SessionState(restoring: false);
  }
}

final sessionProvider =
    NotifierProvider<SessionController, SessionState>(SessionController.new);

/// Login/register/logout/switch helpers bound to the API.
class AuthService {
  final ApiClient api;

  AuthService(this.api);

  Future<TokenResponse> register({
    required String email,
    required String password,
    required String name,
    required String role,
    String? birthDate,
    String financeLevel = 'beginner',
  }) async {
    final data = await api.post<Map<String, dynamic>>('/api/auth/register',
        body: {
          'email': email,
          'password': password,
          'name': name,
          'role': role,
          if (birthDate != null) 'birth_date': birthDate,
          'finance_level': financeLevel,
        });
    return TokenResponse.fromJson(data);
  }

  Future<TokenResponse> login(String email, String password) async {
    final data = await api.post<Map<String, dynamic>>('/api/auth/login',
        body: {'email': email, 'password': password});
    return TokenResponse.fromJson(data);
  }

  Future<List<DemoAccount>> demoAccounts() async {
    final data =
        await api.get<List<dynamic>>('/api/auth/demo-accounts');
    return data
        .map((e) => DemoAccount.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<AuthUser> me() async {
    final data = await api.get<Map<String, dynamic>>('/api/auth/me');
    return AuthUser.fromJson(data);
  }

  Future<AuthUser> updateMe(Map<String, dynamic> payload) async {
    final data =
        await api.patch<Map<String, dynamic>>('/api/auth/me', body: payload);
    return AuthUser.fromJson(data);
  }

  Future<void> deleteAccount(String currentPassword) async {
    await api.delete('/api/auth/me', body: {'current_password': currentPassword});
  }

  /// POST /api/family/switch/{child_id} — requires the PARENT token even when
  /// an active profile is set, so we override the token explicitly.
  Future<TokenResponse> switchToChild(String childId, String parentToken) async {
    api.tokenOverride = parentToken;
    try {
      final data = await api
          .post<Map<String, dynamic>>('/api/family/switch/$childId');
      return TokenResponse.fromJson(data);
    } finally {
      api.tokenOverride = null;
    }
  }
}

final authService = Provider<AuthService>(
    (ref) => AuthService(ref.watch(apiClientProvider)));
