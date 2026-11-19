import 'dart:async';

import 'package:flutter/material.dart';

import '../core/audio/tts_service.dart';
import '../core/models/models.dart';
import '../core/network/api_client.dart';
import '../core/storage/session_store.dart';

enum AppRoute {
  dashboard,
  transactions,
  incomeExpense,
  goals,
  learn,
  chat,
  chatHistory,
  family,
  account,
  memory,
}

@immutable
class PendingChatHandoff {
  const PendingChatHandoff({
    required this.message,
    required this.source,
    required this.title,
    this.startNew = true,
  });

  final String message;
  final String source;
  final String title;
  final bool startNew;
}

class AppState extends ChangeNotifier {
  AppState(this.store, {ApiClient? apiClient}) {
    _parentSession = store.readParentSession();
    _activeChildProfile = store.readActiveProfile();
    _themeMode = store.readThemeMode();
    _seenInsightIds = store.readBellSeenIds();
    api = apiClient ??
        ApiClient(
          baseUrlLookup: () => store.apiBaseUrl,
          tokenLookup: ({required bool useActiveProfile}) =>
              _resolveToken(useActiveProfile: useActiveProfile),
        );
    tts = TtsService(api);
  }

  final SessionStore store;
  late final ApiClient api;
  late final TtsService tts;

  TokenResponse? _parentSession;
  TokenResponse? _activeChildProfile;
  ThemeMode _themeMode = ThemeMode.light;
  AppRoute _currentRoute = AppRoute.dashboard;
  bool _goalsStartOnEnvelopes = false;
  PendingChatHandoff? _pendingChat;
  int _dataRevision = 0;

  // Shared notification center / proactive insights state
  List<ProactiveInsight> _insights = const [];
  bool _insightsLoading = false;
  String? _insightsError;
  Set<String> _seenInsightIds = <String>{};
  final Map<String, Timer> _pendingDismissTimers = <String, Timer>{};

  TokenResponse? get parentSession => _parentSession;
  TokenResponse? get activeChildProfile => _activeChildProfile;
  TokenResponse? get effectiveSession => _activeChildProfile ?? _parentSession;
  AuthUser? get activeUser => effectiveSession?.user;
  AuthUser? get parentUser => _parentSession?.user;
  bool get isAuthenticated => _parentSession != null;
  bool get isSwitchedChild =>
      _activeChildProfile != null && _activeChildProfile!.user.role == 'child';
  bool get isKidMode => activeUser?.isKid ?? false;
  ThemeMode get themeMode => _themeMode;
  String get apiBaseUrl => store.apiBaseUrl;
  AppRoute get currentRoute => _currentRoute;
  bool get goalsStartOnEnvelopes => _goalsStartOnEnvelopes;
  PendingChatHandoff? get pendingChat => _pendingChat;
  int get dataRevision => _dataRevision;

  List<ProactiveInsight> get activeInsights =>
      _insights.where((i) => !i.isDismissed).toList();
  bool get insightsLoading => _insightsLoading;
  String? get insightsError => _insightsError;
  Set<String> get seenInsightIds => _seenInsightIds;
  int get unseenInsightsCount =>
      activeInsights.where((i) => !_seenInsightIds.contains(i.id)).length;

  String? _resolveToken({required bool useActiveProfile}) {
    if (useActiveProfile && _activeChildProfile != null) {
      return _activeChildProfile!.accessToken;
    }
    return _parentSession?.accessToken;
  }

  void notifyDataChanged() {
    _dataRevision += 1;
    notifyListeners();
  }

  void navigateTo(AppRoute route, {bool envelopesTab = false}) {
    if (route == AppRoute.family && (isKidMode || activeUser?.role == 'individual')) {
      return;
    }
    if (route == AppRoute.incomeExpense && isKidMode) {
      return;
    }
    _goalsStartOnEnvelopes = envelopesTab;
    _currentRoute = route;
    notifyListeners();
  }

  void clearGoalsTabFlag() {
    _goalsStartOnEnvelopes = false;
  }

  void openChatWithPrompt(PendingChatHandoff handoff) {
    _pendingChat = handoff;
    if (handoff.startNew) {
      unawaited(store.writeActiveConversationId(null));
    }
    _currentRoute = AppRoute.chat;
    notifyListeners();
  }

  PendingChatHandoff? consumePendingChat() {
    final pending = _pendingChat;
    _pendingChat = null;
    return pending;
  }

  Future<void> setApiBaseUrl(String? url) async {
    await store.setApiBaseUrl(url);
    notifyListeners();
  }

  Future<void> toggleTheme() async {
    _themeMode = _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    await store.writeThemeMode(_themeMode);
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final tokenResp = await api.post<TokenResponse>(
      '/api/auth/login',
      (json) => TokenResponse.fromJson(Map<String, dynamic>.from(json as Map)),
      body: <String, dynamic>{
        'email': email.trim(),
        'password': password,
      },
      skipAuth: true,
    );
    await store.writeActiveProfile(null);
    await store.writeParentSession(tokenResp);
    _activeChildProfile = null;
    _parentSession = tokenResp;
    _currentRoute = AppRoute.dashboard;
    _dataRevision += 1;
    notifyListeners();
    unawaited(loadInsights());
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
    required String role,
    String? birthDate,
  }) async {
    final tokenResp = await api.post<TokenResponse>(
      '/api/auth/register',
      (json) => TokenResponse.fromJson(Map<String, dynamic>.from(json as Map)),
      body: <String, dynamic>{
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
        'role': role,
        if (birthDate != null && birthDate.isNotEmpty) 'birth_date': birthDate,
      },
      skipAuth: true,
    );
    await store.writeActiveProfile(null);
    await store.writeParentSession(tokenResp);
    _activeChildProfile = null;
    _parentSession = tokenResp;
    _currentRoute = AppRoute.dashboard;
    _dataRevision += 1;
    notifyListeners();
    unawaited(loadInsights());
  }

  Future<void> refreshCurrentSessionUser() async {
    if (!isAuthenticated) return;
    try {
      final user = await api.get<AuthUser>(
        '/api/auth/me',
        (json) => AuthUser.fromJson(Map<String, dynamic>.from(json as Map)),
        useActiveProfile: false,
      );
      if (_parentSession != null) {
        _parentSession = TokenResponse(
          accessToken: _parentSession!.accessToken,
          tokenType: _parentSession!.tokenType,
          expiresIn: _parentSession!.expiresIn,
          user: user,
        );
        await store.writeParentSession(_parentSession);
        notifyListeners();
      }
    } catch (_) {
      // Leave cached session intact on transient offline startup.
    }
  }

  Future<void> applyUpdatedParentUser(AuthUser updated) async {
    if (_parentSession == null) return;
    _parentSession = TokenResponse(
      accessToken: _parentSession!.accessToken,
      tokenType: _parentSession!.tokenType,
      expiresIn: _parentSession!.expiresIn,
      user: updated,
    );
    await store.writeParentSession(_parentSession);
    notifyListeners();
  }

  Future<void> switchToChildProfile(TokenResponse childSession) async {
    _activeChildProfile = childSession;
    await store.writeActiveProfile(childSession);
    await store.writeActiveConversationId(null);
    _dataRevision += 1;
    notifyListeners();
    unawaited(loadInsights());
  }

  Future<void> returnToParentProfile() async {
    _activeChildProfile = null;
    await store.writeActiveProfile(null);
    await store.writeActiveConversationId(null);
    _dataRevision += 1;
    notifyListeners();
    unawaited(loadInsights());
  }

  Future<void> logout() async {
    for (final timer in _pendingDismissTimers.values) {
      timer.cancel();
    }
    _pendingDismissTimers.clear();
    await tts.stop();
    await store.writeActiveProfile(null);
    await store.writeParentSession(null);
    await store.writeActiveConversationId(null);
    _activeChildProfile = null;
    _parentSession = null;
    _insights = const [];
    _currentRoute = AppRoute.dashboard;
    notifyListeners();
  }

  Future<void> loadInsights() async {
    if (!isAuthenticated) return;
    _insightsLoading = true;
    _insightsError = null;
    notifyListeners();
    try {
      final list = await api.get<List<ProactiveInsight>>(
        '/api/insights',
        (json) => (json as List)
            .map((e) => ProactiveInsight.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
      _insights = list.where((i) => !i.isDismissed).toList();
    } catch (err) {
      _insightsError = err is ApiError ? err.detail : 'İçgörüler yüklenemedi.';
    } finally {
      _insightsLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshInsights() async {
    if (!isAuthenticated) return;
    _insightsLoading = true;
    _insightsError = null;
    notifyListeners();
    try {
      final list = await api.post<List<ProactiveInsight>>(
        '/api/insights/refresh',
        (json) => (json as List)
            .map((e) => ProactiveInsight.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
      _insights = list.where((i) => !i.isDismissed).toList();
    } catch (err) {
      _insightsError = err is ApiError ? err.detail : 'İçgörüler yenilenemedi.';
    } finally {
      _insightsLoading = false;
      notifyListeners();
    }
  }

  Future<void> markAllInsightsSeen() async {
    final next = Set<String>.from(_seenInsightIds);
    for (final insight in activeInsights) {
      next.add(insight.id);
    }
    _seenInsightIds = next;
    await store.writeBellSeenIds(next);
    notifyListeners();
  }

  /// Dismisses an insight optimistically with a 5-second undo callback (matching web UX).
  void dismissInsightWithUndo(
    String insightId, {
    required void Function(VoidCallback onUndo) showUndoToast,
    required void Function(String err) showErrorToast,
  }) {
    final index = _insights.indexWhere((i) => i.id == insightId);
    if (index == -1 || _pendingDismissTimers.containsKey(insightId)) return;
    final target = _insights[index];

    _insights = _insights.where((i) => i.id != insightId).toList();
    notifyListeners();

    _pendingDismissTimers[insightId] = Timer(const Duration(seconds: 5), () async {
      _pendingDismissTimers.remove(insightId);
      try {
        await api.patch<ProactiveInsight>(
          '/api/insights/$insightId/dismiss',
          (json) => ProactiveInsight.fromJson(Map<String, dynamic>.from(json as Map)),
        );
      } catch (_) {
        if (!_insights.any((i) => i.id == insightId)) {
          _insights = [target, ..._insights];
          notifyListeners();
        }
        showErrorToast('Bildirim kapatılamadı, tekrar dener misin?');
      }
    });

    showUndoToast(() {
      final timer = _pendingDismissTimers.remove(insightId);
      timer?.cancel();
      if (!_insights.any((i) => i.id == insightId)) {
        _insights = [target, ..._insights];
        notifyListeners();
      }
    });
  }

  @override
  void dispose() {
    for (final timer in _pendingDismissTimers.values) {
      timer.cancel();
    }
    unawaited(tts.dispose());
    super.dispose();
  }
}
