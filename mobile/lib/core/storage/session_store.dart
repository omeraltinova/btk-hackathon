import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/auth_models.dart';

/// Sign-in state persisted between launches. Tokens go to the platform keychain
/// or keystore; they are never written to plain preferences.
class StoredSession {
  const StoredSession({
    required this.token,
    required this.user,
    this.activeToken,
    this.activeUser,
  });

  final String token;
  final AuthUser user;
  final String? activeToken;
  final AuthUser? activeUser;
}

class SessionStore {
  SessionStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            mOptions: MacOsOptions(usesDataProtectionKeychain: false),
          );

  static const String _tokenKey = 'session.token';
  static const String _userKey = 'session.user';
  static const String _activeTokenKey = 'session.active_token';
  static const String _activeUserKey = 'session.active_user';

  final FlutterSecureStorage _storage;

  Future<StoredSession?> read() async {
    final token = await _storage.read(key: _tokenKey);
    final userJson = await _storage.read(key: _userKey);
    if (token == null || userJson == null) return null;
    final user = _decodeUser(userJson);
    if (user == null) return null;

    final activeToken = await _storage.read(key: _activeTokenKey);
    final activeUserJson = await _storage.read(key: _activeUserKey);
    final activeUser = activeUserJson == null ? null : _decodeUser(activeUserJson);
    return StoredSession(
      token: token,
      user: user,
      activeToken: activeUser == null ? null : activeToken,
      activeUser: activeUser,
    );
  }

  /// Stores a parent or individual session and clears any stale child profile.
  Future<void> writeSession(String token, AuthUser user) async {
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(key: _userKey, value: jsonEncode(user.toJson()));
    await clearActiveProfile();
  }

  Future<void> writeActiveProfile(String token, AuthUser user) async {
    await _storage.write(key: _activeTokenKey, value: token);
    await _storage.write(key: _activeUserKey, value: jsonEncode(user.toJson()));
  }

  Future<void> writeUser(AuthUser user) async {
    await _storage.write(key: _userKey, value: jsonEncode(user.toJson()));
  }

  Future<void> writeActiveUser(AuthUser user) async {
    await _storage.write(key: _activeUserKey, value: jsonEncode(user.toJson()));
  }

  Future<void> clearActiveProfile() async {
    await _storage.delete(key: _activeTokenKey);
    await _storage.delete(key: _activeUserKey);
  }

  Future<void> clear() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
    await clearActiveProfile();
  }

  AuthUser? _decodeUser(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return AuthUser.fromJson(decoded);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
    return null;
  }
}

final sessionStoreProvider = Provider<SessionStore>((ref) => SessionStore());
