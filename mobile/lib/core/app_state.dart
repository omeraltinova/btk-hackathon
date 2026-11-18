// Reactive application state & session store (`AppState` + `AppStateScope`).
//
// Preserves exact web storage semantics:
// - Authenticated parent/individual/child JWT + user
// - Optional active child profile override (`cuzdan-kocu.active-profile`)
// - Automatic KidLite mode (`effectiveUser?.ageStatus == AgeStatus.minor`)
// - Explicit light default theme (`defaultTheme="light"`) with manual toggle
// - Cross-screen handoff (pending chat prompts, deep-linked goal/envelope IDs,
//   lesson progress, seen notifications, onboarding tour, weekly quiz)

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import 'api_client.dart';

enum AppDestination {
  dashboard,
  transactions,
  incomeExpense,
  goals,
  envelopes,
  learn,
  chat,
  family,
  account,
}

class PendingChatHandoff {
  const PendingChatHandoff({
    required this.message,
    required this.source,
    this.title,
    this.startNew = true,
  });

  final String message;
  final String source; // 'learn' | 'dashboard'
  final String? title;
  final bool startNew;
}

class AppState extends ChangeNotifier {
  AppState({required this._prefs, http.Client? httpClient}) {
    _isDark = _prefs.getString(_themeKey) == 'dark';
    _customApiUrl = _prefs.getString(_apiUrlKey);
    _restoreSession();
    _restoreActiveProfile();
    _restoreLocalLists();

    api = ApiClient(
      tokenResolver: resolveBackendToken,
      customBaseUrl: _customApiUrl,
      httpClient: httpClient,
      onUnauthorized: _handleUnauthorized,
    );
  }

  static const String _sessionKey = 'cuzdan-kocu.mobile-session';
  static const String _activeProfileKey = 'cuzdan-kocu.active-profile';
  static const String _themeKey = 'cuzdan-kocu.theme';
  static const String _apiUrlKey = 'cuzdan-kocu.api-url';
  static const String _seenBellKey = 'cuzdan-kocu.bell-seen';
  static const String _onboardingKey = 'cuzdan-kocu.onboarding-tour';
  static const String _lessonsProgressKey = 'cuzdan-kocu.learn.progress';
  static const String _weeklyQuizKey = 'cuzdan-kocu.weekly-quiz';
  static const String _emailSummaryKey = 'cuzdan-kocu.email-summary.enabled';
  static const String _voiceHintKey = 'cuzdan-kocu.voice-hint-shown';
  static const String _activeConvKey = 'cuzdan-kocu.chat.active-conversation';

  final SharedPreferences _prefs;
  late final ApiClient api;

  String? _sessionToken;
  AuthUser? _sessionUser;
  String? _activeChildToken;
  AuthUser? _activeChildUser;
  bool _isDark = false;
  String? _customApiUrl;

  AppDestination _destination = AppDestination.dashboard;
  String? _selectedGoalId;
  String? _selectedEnvelopeSlug;
  String? _activeConversationId;
  PendingChatHandoff? _pendingChatHandoff;
  int _profileRevision = 0;

  Set<String> _seenInsightIds = <String>{};
  List<String> _startedLessonIds = <String>[];

  // ===== Getters =====

  bool get isAuthenticated => _sessionToken != null && _sessionUser != null;
  AuthUser? get sessionUser => _sessionUser;
  AuthUser? get activeChildUser => _activeChildUser;
  bool get hasActiveChildProfile =>
      _activeChildToken != null && _activeChildUser != null;

  /// Effective user in current scope (active child if switched, else logged-in user).
  AuthUser? get effectiveUser => _activeChildUser ?? _sessionUser;

  /// Automatic KidLite trigger (`age_status == 'minor'` on effective profile).
  bool get isKidMode => effectiveUser?.ageStatus == AgeStatus.minor;

  /// Whether `/family` is visible (hidden for `individual` accounts and KidLite).
  bool get canAccessFamily =>
      !isKidMode && _sessionUser?.role == UserRole.parent;

  bool get isDark => _isDark;
  AppDestination get destination => _destination;
  String? get selectedGoalId => _selectedGoalId;
  String? get selectedEnvelopeSlug => _selectedEnvelopeSlug;
  String? get activeConversationId => _activeConversationId;
  int get profileRevision => _profileRevision;

  Set<String> get seenInsightIds => Set<String>.unmodifiable(_seenInsightIds);
  List<String> get startedLessonIds =>
      List<String>.unmodifiable(_startedLessonIds);

  // ===== Session & Token Resolution =====

  String? resolveBackendToken({required bool useActiveProfile}) {
    if (useActiveProfile &&
        _activeChildToken != null &&
        _activeChildToken!.isNotEmpty) {
      return _activeChildToken;
    }
    return _sessionToken;
  }

  void _restoreSession() {
    final raw = _prefs.getString(_sessionKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final map = jsonDecode(raw);
      if (map is Map) {
        final token = map['access_token'];
        final userRaw = map['user'];
        if (token is String && token.isNotEmpty && userRaw is Map) {
          _sessionToken = token;
          _sessionUser = AuthUser.fromJson(
            userRaw.map((Object? k, Object? v) => MapEntry(k.toString(), v)),
          );
        }
      }
    } catch (_) {
      _sessionToken = null;
      _sessionUser = null;
    }
  }

  void _restoreActiveProfile() {
    final raw = _prefs.getString(_activeProfileKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final map = jsonDecode(raw);
      if (map is Map) {
        final token = map['backendToken'];
        final userRaw = map['user'];
        if (token is String && token.isNotEmpty && userRaw is Map) {
          _activeChildToken = token;
          _activeChildUser = AuthUser.fromJson(
            userRaw.map((Object? k, Object? v) => MapEntry(k.toString(), v)),
          );
        }
      }
    } catch (_) {
      _activeChildToken = null;
      _activeChildUser = null;
    }
  }

  void _restoreLocalLists() {
    _activeConversationId = _prefs.getString(_activeConvKey);
    final rawSeen = _prefs.getString(_seenBellKey);
    if (rawSeen != null) {
      try {
        final list = jsonDecode(rawSeen);
        if (list is List) {
          _seenInsightIds = list.whereType<String>().toSet();
        }
      } catch (_) {}
    }
    final rawLessons = _prefs.getString(_lessonsProgressKey);
    if (rawLessons != null) {
      try {
        final list = jsonDecode(rawLessons);
        if (list is List) {
          _startedLessonIds = list.whereType<String>().toList();
        }
      } catch (_) {}
    }
  }

  Future<void> setAuthenticatedSession(TokenResponse tokenResponse) async {
    _sessionToken = tokenResponse.accessToken;
    _sessionUser = tokenResponse.user;
    _activeChildToken = null;
    _activeChildUser = null;
    _destination = AppDestination.dashboard;
    _profileRevision += 1;
    await _prefs.remove(_activeProfileKey);
    await _prefs.setString(
      _sessionKey,
      jsonEncode(<String, Object?>{
        'access_token': tokenResponse.accessToken,
        'user': tokenResponse.user.toJson(),
      }),
    );
    notifyListeners();
  }

  Future<void> updateSessionUser(AuthUser updated) async {
    _sessionUser = updated;
    if (_sessionToken != null) {
      await _prefs.setString(
        _sessionKey,
        jsonEncode(<String, Object?>{
          'access_token': _sessionToken,
          'user': updated.toJson(),
        }),
      );
    }
    notifyListeners();
  }

  Future<void> switchActiveChildProfile(TokenResponse childSession) async {
    _activeChildToken = childSession.accessToken;
    _activeChildUser = childSession.user;
    _profileRevision += 1;
    await rememberActiveConversationId(null);
    await _prefs.setString(
      _activeProfileKey,
      jsonEncode(<String, Object?>{
        'backendToken': childSession.accessToken,
        'user': childSession.user.toJson(),
      }),
    );
    // Keep navigation valid if child enters KidLite mode.
    if (isKidMode &&
        (_destination == AppDestination.incomeExpense ||
            _destination == AppDestination.envelopes ||
            _destination == AppDestination.family)) {
      _destination = AppDestination.dashboard;
    }
    notifyListeners();
  }

  Future<void> clearActiveChildProfile() async {
    if (_activeChildToken == null && _activeChildUser == null) return;
    _activeChildToken = null;
    _activeChildUser = null;
    _profileRevision += 1;
    await rememberActiveConversationId(null);
    await _prefs.remove(_activeProfileKey);
    notifyListeners();
  }

  Future<void> signOut() async {
    _sessionToken = null;
    _sessionUser = null;
    _activeChildToken = null;
    _activeChildUser = null;
    _pendingChatHandoff = null;
    _activeConversationId = null;
    _destination = AppDestination.dashboard;
    _profileRevision += 1;
    await _prefs.remove(_sessionKey);
    await _prefs.remove(_activeProfileKey);
    await _prefs.remove(_activeConvKey);
    notifyListeners();
  }

  void _handleUnauthorized() {
    if (!isAuthenticated) return;
    signOut();
  }

  // ===== Theme & API URL =====

  Future<void> toggleTheme() async {
    _isDark = !_isDark;
    await _prefs.setString(_themeKey, _isDark ? 'dark' : 'light');
    notifyListeners();
  }

  Future<void> setCustomApiUrl(String? url) async {
    final trimmed = url?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      _customApiUrl = null;
      api.setCustomBaseUrl(null);
      await _prefs.remove(_apiUrlKey);
    } else {
      _customApiUrl = trimmed;
      api.setCustomBaseUrl(trimmed);
      await _prefs.setString(_apiUrlKey, api.baseUrl);
    }
    notifyListeners();
  }

  // ===== Navigation & Handoff =====

  void navigateTo(AppDestination next, {String? goalId, String? envelopeSlug}) {
    if (isKidMode) {
      if (next == AppDestination.incomeExpense) {
        next = AppDestination.transactions;
      } else if (next == AppDestination.envelopes) {
        next = AppDestination.goals;
      } else if (next == AppDestination.family) {
        next = AppDestination.dashboard;
      }
    } else if (next == AppDestination.family && !canAccessFamily) {
      next = AppDestination.dashboard;
    }

    _destination = next;
    if (next == AppDestination.goals) {
      _selectedGoalId = goalId;
      _selectedEnvelopeSlug = null;
    } else if (next == AppDestination.envelopes) {
      _selectedEnvelopeSlug = envelopeSlug;
    }
    notifyListeners();
  }

  void selectGoal(String? goalId) {
    _destination = AppDestination.goals;
    _selectedGoalId = goalId;
    notifyListeners();
  }

  void selectEnvelope(String? slug) {
    _destination = AppDestination.envelopes;
    _selectedEnvelopeSlug = slug;
    notifyListeners();
  }

  Future<void> sendPromptToChat({
    required String message,
    required String source,
    String? title,
    bool startNew = true,
  }) async {
    _pendingChatHandoff = PendingChatHandoff(
      message: message,
      source: source,
      title: title,
      startNew: startNew,
    );
    if (startNew) {
      await rememberActiveConversationId(null);
    }
    _destination = AppDestination.chat;
    notifyListeners();
  }

  PendingChatHandoff? consumePendingChatHandoff() {
    final pending = _pendingChatHandoff;
    _pendingChatHandoff = null;
    return pending;
  }

  Future<void> rememberActiveConversationId(String? conversationId) async {
    _activeConversationId = conversationId;
    if (conversationId == null || conversationId.isEmpty) {
      await _prefs.remove(_activeConvKey);
    } else {
      await _prefs.setString(_activeConvKey, conversationId);
    }
  }

  Future<void> resumeConversationInChat(String conversationId) async {
    await rememberActiveConversationId(conversationId);
    _pendingChatHandoff = null;
    _destination = AppDestination.chat;
    notifyListeners();
  }

  // ===== Local UX Persistence (Bell, Onboarding, Lessons, Quiz, Digest) =====

  Future<void> markInsightsSeen(Iterable<String> ids) async {
    final before = _seenInsightIds.length;
    _seenInsightIds.addAll(ids);
    if (_seenInsightIds.length == before) return;
    await _prefs.setString(_seenBellKey, jsonEncode(_seenInsightIds.toList()));
    notifyListeners();
  }

  bool get hasCompletedOnboarding => _prefs.getString(_onboardingKey) != null;

  Future<void> markOnboardingDone(String reason) async {
    await _prefs.setString(_onboardingKey, reason);
    notifyListeners();
  }

  Future<void> markLessonStarted(String lessonId) async {
    if (_startedLessonIds.contains(lessonId)) return;
    _startedLessonIds = <String>[..._startedLessonIds, lessonId];
    await _prefs.setString(_lessonsProgressKey, jsonEncode(_startedLessonIds));
    notifyListeners();
  }

  Map<String, Object?>? readWeeklyQuizAnswer() {
    final raw = _prefs.getString(_weeklyQuizKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map((Object? k, Object? v) => MapEntry(k.toString(), v));
      }
    } catch (_) {}
    return null;
  }

  Future<void> saveWeeklyQuizAnswer({
    required String weekId,
    required int answeredIndex,
    required bool correct,
  }) async {
    await _prefs.setString(
      _weeklyQuizKey,
      jsonEncode(<String, Object?>{
        'weekId': weekId,
        'answeredIndex': answeredIndex,
        'correct': correct,
      }),
    );
    notifyListeners();
  }

  bool get emailSummaryEnabled => _prefs.getString(_emailSummaryKey) == 'on';

  Future<void> setEmailSummaryEnabled(bool enabled) async {
    await _prefs.setString(_emailSummaryKey, enabled ? 'on' : 'off');
    notifyListeners();
  }

  bool get voiceHintShown => _prefs.getString(_voiceHintKey) == '1';

  Future<void> markVoiceHintShown() async {
    await _prefs.setString(_voiceHintKey, '1');
    notifyListeners();
  }
}

class AppStateScope extends InheritedNotifier<AppState> {
  const AppStateScope({
    super.key,
    required AppState state,
    required super.child,
  }) : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppStateScope>();
    assert(scope != null && scope.notifier != null, 'AppStateScope not found');
    return scope!.notifier!;
  }
}
