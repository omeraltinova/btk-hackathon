import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/api/api_exception.dart';
import '../core/storage/token_store.dart';
import '../models/auth.dart';
import '../services/api_service.dart';

/// Cross-screen data invalidation. Mutations call [bump]; screens listen and
/// reload when their visible tab becomes active.
class RefreshBus extends ChangeNotifier {
  int version = 0;

  void bump() {
    version++;
    notifyListeners();
  }
}

class PendingChat {
  const PendingChat({
    required this.message,
    required this.source,
    this.title,
    this.startNew = true,
    this.createdAt,
  });

  final String message;
  final String source;
  final String? title;
  final bool startNew;
  final DateTime? createdAt;

  bool get isExpired {
    final created = createdAt;
    if (created == null) return false;
    return DateTime.now().difference(created).inMinutes > 5;
  }
}

/// Root application state: auth session, active child profile, theme, local
/// preferences and one-shot navigation handoffs.
class AppState extends ChangeNotifier {
  AppState({required this.api, required this.store, required this.refreshBus}) {
    api.api.tokenProvider = () => effectiveToken;
    api.parentApi.tokenProvider = () => _token;
    api.api.onUnauthorized = _handleUnauthorized;
    api.parentApi.onUnauthorized = _handleUnauthorized;
  }

  final ApiService api;
  final TokenStore store;
  final RefreshBus refreshBus;

  AuthUser? _user;
  String? _token;
  AuthUser? _activeUser;
  String? _activeToken;

  ThemeMode _themeMode = ThemeMode.light;
  bool _booted = false;
  bool _busy = false;
  String? _authError;
  Set<String> _startedLessons = <String>{};
  bool _weeklyEmail = false;
  bool _onboardingSeen = false;
  PendingChat? _pendingChat;
  String? _resumeConversationId;
  int _chatRequestVersion = 0;

  /// Incremented whenever another screen hands a message/conversation to chat.
  int get chatRequestVersion => _chatRequestVersion;

  AuthUser? get user => _user;
  String? get token => _token;
  AuthUser? get activeUser => _activeUser;
  AuthUser? get effectiveUser => _activeUser ?? _user;
  String? get effectiveToken => _activeToken ?? _token;
  bool get booted => _booted;
  bool get busy => _busy;
  String? get authError => _authError;
  ThemeMode get themeMode => _themeMode;
  bool get isDark => _themeMode == ThemeMode.dark;
  bool get isLoggedIn => _token != null && _user != null;
  bool get hasActiveChildProfile => _activeUser != null;
  bool get isKid => effectiveUser?.ageStatus == 'minor';
  bool get isParent => _user?.role == 'parent';
  bool get isIndividual => _user?.role == 'individual';
  bool get canManageFamily => isParent;
  Set<String> get startedLessons => Set.unmodifiable(_startedLessons);
  bool get weeklyEmail => _weeklyEmail;
  bool get onboardingSeen => _onboardingSeen;
  PendingChat? get pendingChat => _pendingChat;
  String? get resumeConversationId => _resumeConversationId;

  String get displayName => effectiveUser?.name ?? '';
  String get familyName {
    final name = displayName.trim();
    if (name.isEmpty) return 'Aile';
    final parts = name.split(RegExp(r'\s+'));
    return parts.length > 1 ? parts.last : name;
  }

  Future<void> bootstrap() async {
    final savedBaseUrl = store.baseUrl;
    if (savedBaseUrl != null && savedBaseUrl.isNotEmpty) {
      api.api.baseUrl = savedBaseUrl;
      api.parentApi.baseUrl = savedBaseUrl;
    }
    _themeMode = store.themeMode == 'dark' ? ThemeMode.dark : ThemeMode.light;
    _startedLessons = store.startedLessons;
    _weeklyEmail = store.weeklyEmail;
    _onboardingSeen = store.onboardingSeen;

    final savedToken = store.token;
    final savedUser = store.userJson;
    if (savedToken != null && savedUser != null) {
      try {
        _token = savedToken;
        _user = AuthUser.fromJson(
          jsonDecode(savedUser) as Map<String, dynamic>,
        );
        final activeToken = store.activeToken;
        final activeUser = store.activeUserJson;
        if (activeToken != null && activeUser != null) {
          _activeToken = activeToken;
          _activeUser = AuthUser.fromJson(
            jsonDecode(activeUser) as Map<String, dynamic>,
          );
        }
        // Refresh the profile from the server; a stale token logs the user out.
        final fresh = await api.me();
        _user = fresh;
        await store.saveSession(savedToken, jsonEncode(fresh.toJson()));
      } on ApiException catch (error) {
        if (error.isUnauthorized) {
          await store.clearSession();
          _token = null;
          _user = null;
          _activeToken = null;
          _activeUser = null;
        }
      } catch (_) {
        // Offline boot keeps the cached session; individual screens surface
        // their own retry states.
      }
    }
    _booted = true;
    notifyListeners();
  }

  Future<bool> login(String email, String password) async {
    _busy = true;
    _authError = null;
    notifyListeners();
    try {
      final response = await api.login(email.trim(), password);
      await _applySession(response);
      return true;
    } on ApiException catch (error) {
      _authError = error.message;
      return false;
    } catch (_) {
      _authError = 'Giriş yapılamadı, tekrar dener misin?';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
    required String role,
    String? birthDate,
  }) async {
    _busy = true;
    _authError = null;
    notifyListeners();
    try {
      final response = await api.register(
        name: name,
        email: email,
        password: password,
        role: role,
        birthDate: birthDate,
      );
      await _applySession(response);
      return true;
    } on ApiException catch (error) {
      _authError = error.message;
      return false;
    } catch (_) {
      _authError = 'Hesap oluşturulamadı, tekrar dener misin?';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> _applySession(TokenResponse response) async {
    _token = response.accessToken;
    _user = response.user;
    _activeToken = null;
    _activeUser = null;
    await store.saveSession(_token!, jsonEncode(_user!.toJson()));
    await store.clearActiveProfile();
    refreshBus.bump();
  }

  void _handleUnauthorized() {
    // A stale child-profile token must not destroy the parent session.
    if (_activeToken != null) {
      clearActiveProfile();
      return;
    }
    if (_token == null) return;
    logout();
  }

  Future<void> logout() async {
    await store.clearSession();
    _token = null;
    _user = null;
    _activeToken = null;
    _activeUser = null;
    _authError = null;
    notifyListeners();
  }

  Future<void> switchProfile(String childId) async {
    final response = await api.switchChild(childId);
    _activeToken = response.accessToken;
    _activeUser = response.user;
    await store.saveActiveProfile(
      _activeToken!,
      jsonEncode(_activeUser!.toJson()),
    );
    refreshBus.bump();
    notifyListeners();
  }

  Future<void> clearActiveProfile() async {
    _activeToken = null;
    _activeUser = null;
    await store.clearActiveProfile();
    refreshBus.bump();
    notifyListeners();
  }

  Future<void> updateUser(AuthUser updated) async {
    _user = updated;
    if (_activeUser?.id == updated.id) _activeUser = updated;
    if (_token != null) {
      await store.saveSession(_token!, jsonEncode(updated.toJson()));
    }
    notifyListeners();
  }

  void setAuthError(String? message) {
    _authError = message;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await store.setThemeMode(mode == ThemeMode.dark ? 'dark' : 'light');
    notifyListeners();
  }

  Future<void> toggleTheme() => setThemeMode(
    _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
  );

  Future<void> markLessonStarted(String id) async {
    _startedLessons.add(id);
    await store.addStartedLesson(id);
    notifyListeners();
  }

  Future<void> setWeeklyEmail(bool value) async {
    _weeklyEmail = value;
    await store.setWeeklyEmail(value);
    notifyListeners();
  }

  Future<void> markOnboardingSeen() async {
    _onboardingSeen = true;
    await store.setOnboardingSeen(true);
    notifyListeners();
  }

  Future<void> setBaseUrl(String value) async {
    api.api.baseUrl = value;
    api.parentApi.baseUrl = value;
    await store.setBaseUrl(value);
    notifyListeners();
  }

  void setPendingChat(PendingChat pending) {
    _pendingChat = pending;
    _chatRequestVersion++;
    notifyListeners();
  }

  PendingChat? consumePendingChat() {
    final pending = _pendingChat;
    _pendingChat = null;
    if (pending != null) notifyListeners();
    return pending;
  }

  void setResumeConversation(String? id) {
    _resumeConversationId = id;
    _chatRequestVersion++;
    notifyListeners();
  }

  String? consumeResumeConversation() {
    final id = _resumeConversationId;
    _resumeConversationId = null;
    return id;
  }
}
