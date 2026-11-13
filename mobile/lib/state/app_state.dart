import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api_client.dart';
import '../models/models.dart';

enum AppTab {
  dashboard,
  transactions,
  incomeExpense,
  goals,
  envelopes,
  learn,
  chat,
  chatHistory,
  family,
  account,
  memory,
}

class AppState extends ChangeNotifier {
  AppState({ApiClient? apiClient}) : api = apiClient ?? ApiClient();

  final ApiClient api;

  static const String _tokenKey = 'cuzdan-kocu.auth-token';
  static const String _userKey = 'cuzdan-kocu.auth-user';
  static const String _activeProfileKey = 'cuzdan-kocu.active-profile';
  static const String _themeKey = 'cuzdan-kocu.theme';
  static const String _apiUrlKey = 'cuzdan-kocu.api-base-url';
  static const String _bellSeenKey = 'cuzdan-kocu.bell-seen';
  static const String _onboardingKey = 'cuzdan-kocu.onboarding.v1';
  static const String _learnProgressKey = 'cuzdan-kocu.learn.progress';
  static const String _weeklyQuizKey = 'cuzdan-kocu.weekly-quiz';
  static const String _emailSummaryKey = 'cuzdan-kocu.email-summary.enabled';
  static const String _activeConvKey = 'cuzdan-kocu.chat.active-conversation';

  bool isInitializing = true;
  bool isLoadingData = false;
  String? dataError;

  String? _authToken;
  AuthUser? currentUser;
  ActiveProfile? activeProfile;
  ThemeMode themeMode = ThemeMode.light;
  AppTab currentTab = AppTab.dashboard;

  // Deep link / sub-view state
  String? selectedEnvelopeSlug;
  String? selectedGoalId;
  String initialTransactionMode = 'oneTime'; // "oneTime" | "recurring" | "receipt"
  PendingChatMessage? pendingChatMessage;
  String? activeConversationId;

  // Shared domain caches
  List<DemoAccount> demoAccounts = const <DemoAccount>[];
  List<Category> categories = const <Category>[];
  List<TransactionItem> transactions = const <TransactionItem>[];
  List<SubscriptionItem> subscriptions = const <SubscriptionItem>[];
  List<ReceiptItem> receipts = const <ReceiptItem>[];
  List<ProactiveInsight> insights = const <ProactiveInsight>[];
  EnvelopeSummary? envelopeSummary;
  List<SavingGoalProgress> savingGoals = const <SavingGoalProgress>[];
  BenchmarksResponse? benchmarks;
  List<FamilyMember> familyMembers = const <FamilyMember>[];
  FamilyOverview? familyOverview;
  List<ConversationListItem> conversations = const <ConversationListItem>[];
  List<MemoryEntry> memoryEntries = const <MemoryEntry>[];

  // Local preference caches
  Set<String> seenInsightIds = <String>{};
  bool onboardingCompleted = true;
  Set<String> startedLessonIds = <String>{};
  Map<String, dynamic>? weeklyQuizStored;
  bool emailSummaryEnabled = false;

  final Map<String, Timer> _pendingDismissTimers = <String, Timer>{};

  bool get isAuthenticated => _authToken != null && currentUser != null;

  AuthUser? get effectiveUser => activeProfile?.user ?? currentUser;

  /// Kid Lite Mode (`useKidMode` parity): triggered strictly when effective user's
  /// `age_status == 'minor'` (never `role == 'child'` alone).
  bool get isKid => effectiveUser?.ageStatus == AgeStatus.minor;

  bool get isParent => currentUser?.role == UserRole.parent;

  int get unseenInsightCount => insights
      .where((i) => !i.isDismissed && !seenInsightIds.contains(i.id))
      .length;

  Map<String, Category> get categoryMap => <String, Category>{
        for (final cat in categories) cat.id: cat,
      };

  Future<void> initialize() async {
    isInitializing = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUrl = prefs.getString(_apiUrlKey);
      if (savedUrl != null && savedUrl.trim().isNotEmpty) {
        api.setBaseUrl(savedUrl);
      }

      final savedTheme = prefs.getString(_themeKey);
      if (savedTheme == 'dark') {
        themeMode = ThemeMode.dark;
      } else {
        themeMode = ThemeMode.light;
      }

      onboardingCompleted = prefs.getString(_onboardingKey) == 'done';
      emailSummaryEnabled = prefs.getString(_emailSummaryKey) == 'on';
      activeConversationId = prefs.getString(_activeConvKey);

      final rawSeen = prefs.getString(_bellSeenKey);
      if (rawSeen != null) {
        try {
          final parsed = jsonDecode(rawSeen);
          if (parsed is List) {
            seenInsightIds = parsed.map((e) => e.toString()).toSet();
          }
        } catch (_) {}
      }

      final rawLearn = prefs.getString(_learnProgressKey);
      if (rawLearn != null) {
        try {
          final parsed = jsonDecode(rawLearn);
          if (parsed is List) {
            startedLessonIds = parsed.map((e) => e.toString()).toSet();
          }
        } catch (_) {}
      }

      final rawQuiz = prefs.getString(_weeklyQuizKey);
      if (rawQuiz != null) {
        try {
          final parsed = jsonDecode(rawQuiz);
          if (parsed is Map<String, dynamic>) {
            weeklyQuizStored = parsed;
          }
        } catch (_) {}
      }

      final savedToken = prefs.getString(_tokenKey);
      final savedUserRaw = prefs.getString(_userKey);
      final savedActiveRaw = prefs.getString(_activeProfileKey);

      if (savedToken != null &&
          savedToken.isNotEmpty &&
          savedUserRaw != null) {
        _authToken = savedToken;
        currentUser = AuthUser.fromJson(
          jsonDecode(savedUserRaw) as Map<String, dynamic>,
        );
        if (savedActiveRaw != null && savedActiveRaw.isNotEmpty) {
          try {
            final parsedActive = ActiveProfile.fromJson(
              jsonDecode(savedActiveRaw) as Map<String, dynamic>,
            );
            if (parsedActive.user.role == UserRole.child &&
                parsedActive.accessToken.isNotEmpty) {
              activeProfile = parsedActive;
            }
          } catch (_) {
            activeProfile = null;
          }
        }
        api.setTokens(
          authToken: _authToken,
          activeProfileToken: activeProfile?.accessToken,
        );
        await reloadAllData();
      } else {
        await loadDemoAccounts();
      }
    } catch (_) {
      // Fallback to unauthenticated login state.
    } finally {
      isInitializing = false;
      notifyListeners();
    }
  }

  Future<void> updateApiBaseUrl(String url) async {
    api.setBaseUrl(url);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_apiUrlKey, api.baseUrl);
    notifyListeners();
    if (!isAuthenticated) {
      await loadDemoAccounts();
    } else {
      await reloadAllData();
    }
  }

  Future<void> toggleTheme() async {
    themeMode =
        themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _themeKey,
      themeMode == ThemeMode.dark ? 'dark' : 'light',
    );
  }

  void navigateTo(
    AppTab tab, {
    String? envelopeSlug,
    String? goalId,
    String? transactionMode,
  }) {
    // Enforce Kid Lite Mode navigation boundaries
    if (isKid &&
        (tab == AppTab.family ||
            tab == AppTab.incomeExpense ||
            tab == AppTab.envelopes)) {
      currentTab = AppTab.dashboard;
    } else {
      currentTab = tab;
    }
    if (envelopeSlug != null) {
      selectedEnvelopeSlug = envelopeSlug;
    }
    if (goalId != null) {
      selectedGoalId = goalId;
    }
    if (transactionMode != null) {
      initialTransactionMode = transactionMode;
    }
    notifyListeners();
  }

  void handoffToCoach({
    required String message,
    required String source,
    String? title,
    bool startNew = true,
  }) {
    pendingChatMessage = PendingChatMessage(
      message: message,
      source: source,
      title: title,
      startNew: startNew,
    );
    if (startNew) {
      setActiveConversationId(null);
    }
    currentTab = AppTab.chat;
    notifyListeners();
  }

  PendingChatMessage? consumePendingChatMessage() {
    final msg = pendingChatMessage;
    pendingChatMessage = null;
    return msg;
  }

  Future<void> setActiveConversationId(String? id) async {
    activeConversationId = id;
    final prefs = await SharedPreferences.getInstance();
    if (id == null || id.isEmpty) {
      await prefs.remove(_activeConvKey);
    } else {
      await prefs.setString(_activeConvKey, id);
    }
    notifyListeners();
  }

  Future<void> loadDemoAccounts() async {
    try {
      final raw = await api.requestJson(
        '/api/auth/demo-accounts',
        useActiveProfile: false,
      );
      if (raw is List) {
        demoAccounts = raw
            .whereType<Map<String, dynamic>>()
            .map(DemoAccount.fromJson)
            .toList();
        notifyListeners();
      }
    } catch (_) {
      // Demo account list is optional if server is unreachable.
    }
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    final raw = await api.requestJson(
      '/api/auth/login',
      method: 'POST',
      body: <String, dynamic>{
        'email': email.trim(),
        'password': password,
      },
      useActiveProfile: false,
    );
    final response = TokenResponse.fromJson(raw as Map<String, dynamic>);
    await _saveSession(response);
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    required String birthDate,
  }) async {
    final raw = await api.requestJson(
      '/api/auth/register',
      method: 'POST',
      body: <String, dynamic>{
        'name': name.trim(),
        'email': email.trim(),
        'password': password,
        'role': role.value,
        'birth_date': birthDate,
      },
      useActiveProfile: false,
    );
    final response = TokenResponse.fromJson(raw as Map<String, dynamic>);
    await _saveSession(response, isNewRegistration: true);
  }

  Future<void> _saveSession(
    TokenResponse response, {
    bool isNewRegistration = false,
  }) async {
    _authToken = response.accessToken;
    currentUser = response.user;
    activeProfile = null;
    api.setTokens(authToken: _authToken, activeProfileToken: null);
    currentTab = AppTab.dashboard;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, response.accessToken);
    await prefs.setString(_userKey, jsonEncode(response.user.toJson()));
    await prefs.remove(_activeProfileKey);
    if (isNewRegistration) {
      onboardingCompleted = false;
      await prefs.remove(_onboardingKey);
    }

    await reloadAllData();
  }

  Future<void> logout() async {
    for (final timer in _pendingDismissTimers.values) {
      timer.cancel();
    }
    _pendingDismissTimers.clear();
    _authToken = null;
    currentUser = null;
    activeProfile = null;
    api.setTokens(authToken: null, activeProfileToken: null);
    categories = const <Category>[];
    transactions = const <TransactionItem>[];
    subscriptions = const <SubscriptionItem>[];
    receipts = const <ReceiptItem>[];
    insights = const <ProactiveInsight>[];
    envelopeSummary = null;
    savingGoals = const <SavingGoalProgress>[];
    benchmarks = null;
    familyMembers = const <FamilyMember>[];
    familyOverview = null;
    conversations = const <ConversationListItem>[];
    memoryEntries = const <MemoryEntry>[];

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
    await prefs.remove(_activeProfileKey);
    await prefs.remove(_activeConvKey);

    await loadDemoAccounts();
    notifyListeners();
  }

  Future<void> reloadAllData() async {
    if (!isAuthenticated) return;
    isLoadingData = true;
    dataError = null;
    notifyListeners();

    try {
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        api.requestJson('/api/categories').catchError((_) => <dynamic>[]),
        api
            .requestJson('/api/transactions?limit=200')
            .catchError((_) => <dynamic>[]),
        api.requestJson('/api/subscriptions').catchError((_) => <dynamic>[]),
        api.requestJson('/api/receipts').catchError((_) => <dynamic>[]),
        api.requestJson('/api/insights').catchError((_) => <dynamic>[]),
        api
            .requestJson('/api/categories/envelopes')
            .catchError((_) => null),
        api.requestJson('/api/saving-goals').catchError((_) => <dynamic>[]),
        api
            .requestJson('/api/categories/benchmarks')
            .catchError((_) => null),
      ]);

      final rawCats = results[0];
      if (rawCats is List) {
        categories = rawCats
            .whereType<Map<String, dynamic>>()
            .map(Category.fromJson)
            .toList();
      }

      final rawTxs = results[1];
      if (rawTxs is List) {
        transactions = rawTxs
            .whereType<Map<String, dynamic>>()
            .map(TransactionItem.fromJson)
            .toList();
      }

      final rawSubs = results[2];
      if (rawSubs is List) {
        subscriptions = rawSubs
            .whereType<Map<String, dynamic>>()
            .map(SubscriptionItem.fromJson)
            .toList();
      }

      final rawReceipts = results[3];
      if (rawReceipts is List) {
        receipts = rawReceipts
            .whereType<Map<String, dynamic>>()
            .map(ReceiptItem.fromJson)
            .toList();
      }

      final rawInsights = results[4];
      if (rawInsights is List) {
        insights = rawInsights
            .whereType<Map<String, dynamic>>()
            .map(ProactiveInsight.fromJson)
            .where((item) => !item.isDismissed)
            .toList();
      }

      final rawEnv = results[5];
      if (rawEnv is Map<String, dynamic>) {
        envelopeSummary = EnvelopeSummary.fromJson(rawEnv);
      }

      final rawGoals = results[6];
      if (rawGoals is List) {
        savingGoals = rawGoals
            .whereType<Map<String, dynamic>>()
            .map(SavingGoalProgress.fromJson)
            .toList();
      }

      final rawBench = results[7];
      if (rawBench is Map<String, dynamic>) {
        benchmarks = BenchmarksResponse.fromJson(rawBench);
      }

      if (isParent) {
        await loadFamilyData();
      }
    } catch (err) {
      dataError = err is ApiError
          ? err.detail
          : 'Veriler yüklenirken bir sorun oluştu.';
    } finally {
      isLoadingData = false;
      notifyListeners();
    }
  }

  Future<void> loadFamilyData() async {
    if (!isParent) return;
    try {
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        api.requestJson('/api/family', useActiveProfile: false),
        api.requestJson('/api/family/overview', useActiveProfile: false),
      ]);
      final rawMembers = results[0];
      if (rawMembers is List) {
        familyMembers = rawMembers
            .whereType<Map<String, dynamic>>()
            .map(FamilyMember.fromJson)
            .toList();
      }
      final rawOverview = results[1];
      if (rawOverview is Map<String, dynamic>) {
        familyOverview = FamilyOverview.fromJson(rawOverview);
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> switchToChildProfile(String childId) async {
    final raw = await api.requestJson(
      '/api/family/switch/$childId',
      method: 'POST',
      useActiveProfile: false,
    );
    final response = TokenResponse.fromJson(raw as Map<String, dynamic>);
    final nextActive = ActiveProfile(
      accessToken: response.accessToken,
      user: response.user,
    );
    activeProfile = nextActive;
    api.setTokens(
      authToken: _authToken,
      activeProfileToken: nextActive.accessToken,
    );
    await setActiveConversationId(null);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_activeProfileKey, jsonEncode(nextActive.toJson()));
    if (isKid &&
        (currentTab == AppTab.family ||
            currentTab == AppTab.incomeExpense ||
            currentTab == AppTab.envelopes)) {
      currentTab = AppTab.dashboard;
    }
    await reloadAllData();
  }

  Future<void> clearChildProfileSwitch() async {
    activeProfile = null;
    api.setTokens(authToken: _authToken, activeProfileToken: null);
    await setActiveConversationId(null);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_activeProfileKey);
    await reloadAllData();
  }

  // --- Insights & Notifications ---
  Future<void> refreshInsights() async {
    final raw = await api.requestJson(
      '/api/insights/refresh',
      method: 'POST',
    );
    if (raw is List) {
      insights = raw
          .whereType<Map<String, dynamic>>()
          .map(ProactiveInsight.fromJson)
          .where((item) => !item.isDismissed)
          .toList();
      notifyListeners();
    }
  }

  Future<void> markAllInsightsRead() async {
    for (final insight in insights) {
      seenInsightIds.add(insight.id);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_bellSeenKey, jsonEncode(seenInsightIds.toList()));
  }

  void dismissInsightWithUndo(
    ProactiveInsight target, {
    required VoidCallback onServerError,
  }) {
    if (_pendingDismissTimers.containsKey(target.id)) return;
    insights = insights.where((i) => i.id != target.id).toList();
    notifyListeners();

    final timer = Timer(const Duration(seconds: 5), () async {
      _pendingDismissTimers.remove(target.id);
      try {
        await api.requestJson(
          '/api/insights/${target.id}/dismiss',
          method: 'PATCH',
        );
      } catch (_) {
        if (!insights.any((i) => i.id == target.id)) {
          insights = <ProactiveInsight>[target, ...insights];
          notifyListeners();
        }
        onServerError();
      }
    });
    _pendingDismissTimers[target.id] = timer;
  }

  void undoDismissInsight(ProactiveInsight target) {
    final pending = _pendingDismissTimers.remove(target.id);
    pending?.cancel();
    if (!insights.any((i) => i.id == target.id)) {
      insights = <ProactiveInsight>[target, ...insights];
      notifyListeners();
    }
  }

  // --- Transactions, Categories & Subscriptions CRUD ---
  Future<Category> createCategory({
    required String name,
    String? icon,
    String? budgetMonthly,
  }) async {
    final raw = await api.requestJson(
      '/api/categories',
      method: 'POST',
      body: <String, dynamic>{
        'name': name.trim(),
        'icon': icon,
        'budget_monthly': budgetMonthly,
      },
    );
    final created = Category.fromJson(raw as Map<String, dynamic>);
    categories = <Category>[...categories, created];
    notifyListeners();
    return created;
  }

  Future<TransactionItem> createTransaction({
    required String amount,
    required TransactionType type,
    String? categoryId,
    String? description,
    required String merchant,
    required String occurredAt,
    TransactionSource source = TransactionSource.manual,
    String? receiptId,
  }) async {
    final raw = await api.requestJson(
      '/api/transactions',
      method: 'POST',
      body: <String, dynamic>{
        'amount': amount,
        'type': type.value,
        'category_id': categoryId,
        'description': description,
        'merchant': merchant,
        'occurred_at': occurredAt,
        'source': source.value,
        'receipt_id': receiptId,
      },
    );
    final created = TransactionItem.fromJson(raw as Map<String, dynamic>);
    await reloadAllData();
    return created;
  }

  Future<TransactionItem> updateTransaction(
    String transactionId, {
    String? amount,
    TransactionType? type,
    String? categoryId,
    String? description,
    String? merchant,
    String? occurredAt,
  }) async {
    final raw = await api.requestJson(
      '/api/transactions/$transactionId',
      method: 'PATCH',
      body: <String, dynamic>{
        'amount': ?amount,
        if (type != null) 'type': type.value,
        'category_id': categoryId,
        'description': description,
        'merchant': merchant,
        'occurred_at': ?occurredAt,
      },
    );
    final updated = TransactionItem.fromJson(raw as Map<String, dynamic>);
    await reloadAllData();
    return updated;
  }

  Future<void> deleteTransaction(String transactionId) async {
    await api.requestJson(
      '/api/transactions/$transactionId',
      method: 'DELETE',
    );
    await reloadAllData();
  }

  Future<SubscriptionItem> createSubscription({
    required String name,
    required TransactionType type,
    required String amount,
    required BillingCycle billingCycle,
    int billingInterval = 1,
    BillingUnit billingUnit = BillingUnit.month,
    String? nextBillingDate,
    String? categoryId,
  }) async {
    final raw = await api.requestJson(
      '/api/subscriptions',
      method: 'POST',
      body: <String, dynamic>{
        'name': name.trim(),
        'type': type.value,
        'amount': amount,
        'billing_cycle': billingCycle.value,
        'billing_interval': billingInterval,
        'billing_unit': billingUnit.value,
        'next_billing_date': nextBillingDate,
        'category_id': categoryId,
        'is_active': true,
      },
    );
    final created = SubscriptionItem.fromJson(raw as Map<String, dynamic>);
    await reloadAllData();
    return created;
  }

  Future<SubscriptionItem> updateSubscription(
    String subscriptionId,
    Map<String, dynamic> payload,
  ) async {
    final raw = await api.requestJson(
      '/api/subscriptions/$subscriptionId',
      method: 'PATCH',
      body: payload,
    );
    final updated = SubscriptionItem.fromJson(raw as Map<String, dynamic>);
    await reloadAllData();
    return updated;
  }

  Future<void> deleteSubscription(String subscriptionId) async {
    await api.requestJson(
      '/api/subscriptions/$subscriptionId',
      method: 'DELETE',
    );
    await reloadAllData();
  }

  Future<ReceiptItem> uploadReceipt({
    required Uint8List bytes,
    required String filename,
    required String mimeType,
  }) async {
    final raw = await api.uploadMultipartFile(
      '/api/receipts/upload',
      fieldName: 'file',
      bytes: bytes,
      filename: filename,
      mimeType: mimeType,
    );
    final receipt = ReceiptItem.fromJson(raw);
    receipts = <ReceiptItem>[receipt, ...receipts];
    notifyListeners();
    return receipt;
  }

  // --- Envelopes & Saving Goals ---
  Future<void> createEnvelope({
    required String name,
    required String budgetMonthly,
    String? icon,
  }) async {
    final raw = await api.requestJson(
      '/api/categories/envelopes',
      method: 'POST',
      body: <String, dynamic>{
        'name': name.trim(),
        'budget_monthly': budgetMonthly,
        if (icon != null && icon.trim().isNotEmpty) 'icon': icon.trim(),
      },
    );
    envelopeSummary = EnvelopeSummary.fromJson(raw as Map<String, dynamic>);
    await reloadAllData();
  }

  Future<void> updateEnvelope({
    required String slug,
    required String budgetMonthly,
  }) async {
    final raw = await api.requestJson(
      '/api/categories/envelopes/$slug',
      method: 'PATCH',
      body: <String, dynamic>{'budget_monthly': budgetMonthly},
    );
    envelopeSummary = EnvelopeSummary.fromJson(raw as Map<String, dynamic>);
    await reloadAllData();
  }

  Future<void> deleteEnvelope(String slug) async {
    final raw = await api.requestJson(
      '/api/categories/envelopes/$slug',
      method: 'DELETE',
    );
    envelopeSummary = EnvelopeSummary.fromJson(raw as Map<String, dynamic>);
    await reloadAllData();
  }

  Future<SavingGoalProgress> createSavingGoal(
    Map<String, dynamic> payload,
  ) async {
    final raw = await api.requestJson(
      '/api/saving-goals',
      method: 'POST',
      body: payload,
    );
    final created = SavingGoalProgress.fromJson(raw as Map<String, dynamic>);
    await reloadAllData();
    return created;
  }

  Future<SavingGoalProgress> updateSavingGoal(
    String goalId,
    Map<String, dynamic> payload,
  ) async {
    final raw = await api.requestJson(
      '/api/saving-goals/$goalId',
      method: 'PATCH',
      body: payload,
    );
    final updated = SavingGoalProgress.fromJson(raw as Map<String, dynamic>);
    await reloadAllData();
    return updated;
  }

  Future<void> deleteSavingGoal(String goalId) async {
    await api.requestJson('/api/saving-goals/$goalId', method: 'DELETE');
    await reloadAllData();
  }

  // --- Family Management ---
  Future<void> createChildProfile({
    required String name,
    required String birthDate,
    required FinanceLevel financeLevel,
  }) async {
    await api.requestJson(
      '/api/family/children',
      method: 'POST',
      body: <String, dynamic>{
        'name': name.trim(),
        'birth_date': birthDate,
        'finance_level': financeLevel.value,
      },
      useActiveProfile: false,
    );
    await loadFamilyData();
  }

  Future<void> updateChildProfile(
    String childId, {
    required String name,
    required String birthDate,
    required FinanceLevel financeLevel,
  }) async {
    await api.requestJson(
      '/api/family/children/$childId',
      method: 'PATCH',
      body: <String, dynamic>{
        'name': name.trim(),
        'birth_date': birthDate,
        'finance_level': financeLevel.value,
      },
      useActiveProfile: false,
    );
    await loadFamilyData();
  }

  Future<void> deleteChildProfile(String childId) async {
    await api.requestJson(
      '/api/family/children/$childId',
      method: 'DELETE',
      useActiveProfile: false,
    );
    if (activeProfile?.user.id == childId) {
      await clearChildProfileSwitch();
    } else {
      await loadFamilyData();
    }
  }

  // --- Account & Memory ---
  Future<void> updateMyAccount(Map<String, dynamic> payload) async {
    final raw = await api.requestJson(
      '/api/auth/me',
      method: 'PATCH',
      body: payload,
      useActiveProfile: false,
    );
    final updated = AuthUser.fromJson(raw as Map<String, dynamic>);
    currentUser = updated;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userKey, jsonEncode(updated.toJson()));
    notifyListeners();
  }

  Future<void> deleteMyAccount({required String currentPassword}) async {
    await api.requestJson(
      '/api/auth/me',
      method: 'DELETE',
      body: <String, dynamic>{'current_password': currentPassword},
      useActiveProfile: false,
    );
    await logout();
  }

  Future<void> loadMemoryEntries() async {
    final raw = await api.requestJson('/api/memory');
    if (raw is List) {
      memoryEntries = raw
          .whereType<Map<String, dynamic>>()
          .map(MemoryEntry.fromJson)
          .toList();
      notifyListeners();
    }
  }

  Future<void> deleteMemoryEntry(String key) async {
    final encoded = Uri.encodeComponent(key);
    await api.requestJson('/api/memory/$encoded', method: 'DELETE');
    memoryEntries = memoryEntries.where((e) => e.key != key).toList();
    notifyListeners();
  }

  // --- Local Preferences Helpers ---
  Future<void> completeOnboarding() async {
    onboardingCompleted = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_onboardingKey, 'done');
  }

  Future<void> restartOnboarding() async {
    onboardingCompleted = false;
    notifyListeners();
  }

  Future<void> markLessonStarted(String lessonId) async {
    startedLessonIds = <String>{...startedLessonIds, lessonId};
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _learnProgressKey,
      jsonEncode(startedLessonIds.toList()),
    );
  }

  Future<void> saveWeeklyQuizAnswer({
    required String weekId,
    required int answeredIndex,
    required bool correct,
  }) async {
    final value = <String, dynamic>{
      'weekId': weekId,
      'answeredIndex': answeredIndex,
      'correct': correct,
    };
    weeklyQuizStored = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_weeklyQuizKey, jsonEncode(value));
  }

  Future<void> toggleEmailSummary() async {
    emailSummaryEnabled = !emailSummaryEnabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _emailSummaryKey,
      emailSummaryEnabled ? 'on' : 'off',
    );
  }
}

class AppStateScope extends InheritedNotifier<AppState> {
  const AppStateScope({
    super.key,
    required AppState notifier,
    required super.child,
  }) : super(notifier: notifier);

  static AppState of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<AppStateScope>();
    assert(scope != null && scope.notifier != null, 'AppStateScope bulunamadı');
    return scope!.notifier!;
  }
}
