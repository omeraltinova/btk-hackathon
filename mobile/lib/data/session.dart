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
  }) => SessionState(
    user: clearUser ? null : (user ?? this.user),
    token: clearToken ? null : (token ?? this.token),
    activeProfileUser: clearActiveProfile
        ? null
        : (activeProfileUser ?? this.activeProfileUser),
    activeProfileToken: clearActiveProfile
        ? null
        : (activeProfileToken ?? this.activeProfileToken),
    restoring: restoring ?? this.restoring,
  );
}

/// Secure storage boundary, injectable for deterministic session lifecycle tests.
class SessionStorage {
  const SessionStorage();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  Future<String?> read(String key) => _storage.read(key: key);
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);
  Future<void> delete(String key) => _storage.delete(key: key);
}

final sessionStorageProvider = Provider<SessionStorage>(
  (ref) => const SessionStorage(),
);

class SessionController extends Notifier<SessionState> {
  static const _tokenKey = 'cuzdan-kocu.token';
  static const _userKey = 'cuzdan-kocu.user';
  static const _activeProfileKey = 'cuzdan-kocu.active-profile';

  Future<void> _pendingWrite = Future<void>.value();
  int _sessionGeneration = 0;
  int _profileGeneration = 0;

  SessionStorage get _storage => ref.read(sessionStorageProvider);

  // Secure storage writes must complete in the order they were requested.
  Future<void> _serialize(Future<void> Function() operation) {
    final result = _pendingWrite.then((_) => operation());
    _pendingWrite = result.catchError((Object _) {});
    return result;
  }

  @override
  SessionState build() {
    restore();
    return const SessionState();
  }

  Future<void> restore() async {
    final generation = _sessionGeneration;
    try {
      final token = await _storage.read(_tokenKey);
      final userRaw = await _storage.read(_userKey);
      final activeRaw = await _storage.read(_activeProfileKey);
      if (generation != _sessionGeneration) return;

      if (token == null || token.isEmpty || userRaw == null) {
        state = const SessionState(restoring: false);
        return;
      }
      final user = AuthUser.fromJson(
        jsonDecode(userRaw) as Map<String, dynamic>,
      );
      AuthUser? activeUser;
      String? activeToken;
      var invalidProfile = false;
      if (activeRaw != null) {
        try {
          final decoded = jsonDecode(activeRaw) as Map<String, dynamic>;
          final profileToken = decoded['backendToken'] as String?;
          final profileUser = AuthUser.fromJson(
            decoded['user'] as Map<String, dynamic>,
          );
          if (decoded['parentUserId'] != user.id ||
              user.role != 'parent' ||
              profileUser.role != 'child' ||
              profileToken == null ||
              profileToken.isEmpty) {
            invalidProfile = true;
          } else {
            activeToken = profileToken;
            activeUser = profileUser;
          }
        } catch (_) {
          invalidProfile = true;
        }
      }
      state = SessionState(
        user: user,
        token: token,
        activeProfileUser: activeUser,
        activeProfileToken: activeToken,
        restoring: false,
      );
      if (invalidProfile) {
        final profileGeneration = _profileGeneration;
        try {
          await _serialize(() async {
            if (generation == _sessionGeneration &&
                profileGeneration == _profileGeneration) {
              await _storage.delete(_activeProfileKey);
            }
          });
        } catch (_) {
          // An invalid cached profile is ignored even if cleanup fails.
        }
      }
    } catch (_) {
      if (generation == _sessionGeneration) {
        state = const SessionState(restoring: false);
      }
    }
  }

  String? get effectiveToken => state.activeProfileToken ?? state.token;

  /// The main token is used by family and account endpoints.
  String? get parentToken => state.token;

  Future<void> applyTokenResponse(TokenResponse response) {
    final generation = ++_sessionGeneration;
    _profileGeneration++;
    return _serialize(() async {
      await _storage.write(_tokenKey, response.accessToken);
      await _storage.write(_userKey, jsonEncode(response.user.toJson()));
      await _storage.delete(_activeProfileKey);
      if (generation == _sessionGeneration) {
        state = SessionState(
          user: response.user,
          token: response.accessToken,
          restoring: false,
        );
      }
    });
  }

  Future<void> updateSessionUser(AuthUser user, {String? expectedToken}) {
    final generation = _sessionGeneration;
    final token = expectedToken ?? state.token;
    return _serialize(() async {
      if (generation != _sessionGeneration ||
          token == null ||
          state.token != token ||
          state.user?.id != user.id) {
        return;
      }
      await _storage.write(_userKey, jsonEncode(user.toJson()));
      if (generation == _sessionGeneration &&
          state.token == token &&
          state.user?.id == user.id) {
        state = state.copyWith(user: user);
      }
    });
  }

  Future<void> setActiveProfile(
    TokenResponse response, {
    String? expectedParentToken,
  }) {
    final generation = _sessionGeneration;
    final parentToken = expectedParentToken ?? state.token;
    final parentId = state.user?.id;
    if (parentToken == null ||
        state.token != parentToken ||
        parentId == null ||
        state.user?.role != 'parent' ||
        response.user.role != 'child' ||
        response.accessToken.isEmpty) {
      return Future<void>.value();
    }
    final profileGeneration = ++_profileGeneration;
    return _serialize(() async {
      if (generation != _sessionGeneration ||
          profileGeneration != _profileGeneration ||
          state.token != parentToken ||
          state.user?.id != parentId ||
          state.user?.role != 'parent' ||
          response.user.role != 'child') {
        return;
      }
      await _storage.write(
        _activeProfileKey,
        jsonEncode({
          'backendToken': response.accessToken,
          'parentUserId': parentId,
          'user': response.user.toJson(),
        }),
      );
      if (generation == _sessionGeneration &&
          profileGeneration == _profileGeneration &&
          state.token == parentToken &&
          state.user?.id == parentId) {
        state = state.copyWith(
          activeProfileUser: response.user,
          activeProfileToken: response.accessToken,
        );
      }
    });
  }

  Future<void> clearActiveProfile() {
    final generation = _sessionGeneration;
    final profileGeneration = ++_profileGeneration;
    return _serialize(() async {
      if (generation != _sessionGeneration ||
          profileGeneration != _profileGeneration) {
        return;
      }
      await _storage.delete(_activeProfileKey);
      if (generation == _sessionGeneration &&
          profileGeneration == _profileGeneration) {
        state = state.copyWith(clearActiveProfile: true);
      }
    });
  }

  Future<void> logout() {
    final generation = ++_sessionGeneration;
    _profileGeneration++;
    return _serialize(() async {
      await _storage.delete(_tokenKey);
      await _storage.delete(_userKey);
      await _storage.delete(_activeProfileKey);
      if (generation == _sessionGeneration) {
        state = const SessionState(restoring: false);
      }
    });
  }
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(
  SessionController.new,
);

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
    final data = await api.post<Map<String, dynamic>>(
      '/api/auth/register',
      body: {
        'email': email,
        'password': password,
        'name': name,
        'role': role,
        if (birthDate != null) 'birth_date': birthDate,
        'finance_level': financeLevel,
      },
    );
    return TokenResponse.fromJson(data);
  }

  Future<TokenResponse> login(String email, String password) async {
    final data = await api.post<Map<String, dynamic>>(
      '/api/auth/login',
      body: {'email': email, 'password': password},
    );
    return TokenResponse.fromJson(data);
  }

  Future<List<DemoAccount>> demoAccounts() async {
    final data = await api.get<List<dynamic>>('/api/auth/demo-accounts');
    return data
        .map((e) => DemoAccount.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<AuthUser> me() async {
    final data = await api.get<Map<String, dynamic>>('/api/auth/me');
    return AuthUser.fromJson(data);
  }

  Future<AuthUser> updateMe(Map<String, dynamic> payload) async {
    final data = await api.patch<Map<String, dynamic>>(
      '/api/auth/me',
      body: payload,
    );
    return AuthUser.fromJson(data);
  }

  Future<void> deleteAccount(String currentPassword) async {
    await api.delete(
      '/api/auth/me',
      body: {'current_password': currentPassword},
    );
  }

  /// POST /api/family/switch/{child_id} — requires the PARENT token even when
  /// an active profile is set, so we override the token explicitly.
  Future<TokenResponse> switchToChild(
    String childId,
    String parentToken,
  ) async {
    final parentApi = ApiClient(api.session, tokenOverride: parentToken);
    final data = await parentApi.post<Map<String, dynamic>>(
      '/api/family/switch/$childId',
    );
    return TokenResponse.fromJson(data);
  }
}

final authService = Provider<AuthService>(
  (ref) => AuthService(ref.watch(apiClientProvider)),
);
