import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'api_service.dart';
import 'models.dart';

/// Authentication + active-profile store.
///
/// Mirrors the web combination of NextAuth session + `lib/active-profile.ts`:
/// - The parent/individual JWT lives in secure storage.
/// - Switching to a child profile stores the child [TokenResponse] and every
///   API call uses the child token until the parent switches back.
/// - [profileRevision] is a global reload signal (the web `ACTIVE_PROFILE_EVENT`).
class AuthStore extends ChangeNotifier {
  AuthStore({FlutterSecureStorage? secure, SharedPreferences? prefs})
      : _secure = secure ?? const FlutterSecureStorage() {
    // Assigned in the body (not via initializing formal) because private
    // named parameters cannot use `this._` formals.
    _prefs = prefs;
  }

  static const _tokenKey = 'cuzdan-kocu.token';
  static const _userKey = 'cuzdan-kocu.user';
  static const _profileTokenKey = 'cuzdan-kocu.active-profile-token';
  static const _profileUserKey = 'cuzdan-kocu.active-profile-user';

  final FlutterSecureStorage _secure;
  SharedPreferences? _prefs;

  late final ApiClient apiClient = ApiClient(getToken: activeToken);
  late final ApiService api = ApiService(apiClient);

  /// Parent-token-only service for family management (web `useActiveProfile:false`).
  late final ApiService parentApi = ApiService(
    ApiClient(getToken: () async => _token),
  );

  String? _token;
  AuthUser? _user;
  String? _profileToken;
  AuthUser? _profileUser;
  bool _ready = false;
  int _profileRevision = 0;

  bool get ready => _ready;

  /// True when a session (parent login) exists.
  bool get signedIn => _token != null && _user != null;

  /// Effective identity: active child profile ?? signed-in user.
  AuthUser? get currentUser => _profileUser ?? _user;

  AuthUser? get parentUser => _user;
  AuthUser? get activeProfile => _profileUser;
  bool get hasActiveProfile => _profileUser != null;

  bool get isKid => currentUser?.isKid ?? false;

  /// Bumped on sign-in/out and profile switches; screens reload on change.
  int get profileRevision => _profileRevision;

  Future<SharedPreferences> get prefs async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  Future<String?> activeToken() async => _profileToken ?? _token;

  Future<void> init() async {
    _token = await _secure.read(key: _tokenKey);
    final userRaw = await _secure.read(key: _userKey);
    _profileToken = await _secure.read(key: _profileTokenKey);
    final profileRaw = await _secure.read(key: _profileUserKey);
    try {
      if (userRaw != null) _user = decodeUser(userRaw);
      if (profileRaw != null) _profileUser = decodeUser(profileRaw);
    } catch (_) {
      await signOut();
    }
    if (_token == null || _user == null) {
      _token = null;
      _user = null;
      _profileToken = null;
      _profileUser = null;
    }
    _ready = true;
    notifyListeners();
  }

  Future<void> _persist() async {
    if (_token == null || _user == null) {
      await _secure.delete(key: _tokenKey);
      await _secure.delete(key: _userKey);
    } else {
      await _secure.write(key: _tokenKey, value: _token);
      await _secure.write(key: _userKey, value: encodeUser(_user!));
    }
    if (_profileToken == null || _profileUser == null) {
      await _secure.delete(key: _profileTokenKey);
      await _secure.delete(key: _profileUserKey);
    } else {
      await _secure.write(key: _profileTokenKey, value: _profileToken);
      await _secure.write(key: _profileUserKey, value: encodeUser(_profileUser!));
    }
  }

  void _bump() {
    _profileRevision++;
    notifyListeners();
  }

  Future<void> signInWithToken(TokenResponse response) async {
    _token = response.accessToken;
    _user = response.user;
    _profileToken = null;
    _profileUser = null;
    await _persist();
    _bump();
  }

  Future<void> refreshMe() async {
    if (!signedIn) return;
    try {
      _user = await parentApi.me();
      await _persist();
      notifyListeners();
    } on ApiError catch (e) {
      // Session expired server-side: drop local state so the login screen shows.
      if (e.status == 401) await signOut();
    }
  }

  Future<void> switchToChild(String childId) async {
    final response = await parentApi.switchProfile(childId);
    _profileToken = response.accessToken;
    _profileUser = response.user;
    await _persist();
    _bump();
  }

  Future<void> clearActiveProfile() async {
    _profileToken = null;
    _profileUser = null;
    await _persist();
    _bump();
  }

  /// Clears the active profile only when it matches [childId]
  /// (used after deleting that child).
  Future<void> clearActiveProfileIf(String childId) async {
    if (_profileUser?.id == childId) await clearActiveProfile();
  }

  Future<void> signOut() async {
    _token = null;
    _user = null;
    _profileToken = null;
    _profileUser = null;
    await _persist();
    _bump();
  }

  /// Runs [action], signing out on 401 so the auth gate redirects to login.
  Future<T> guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on ApiError catch (e) {
      if (e.status == 401) await signOut();
      rethrow;
    }
  }
}
