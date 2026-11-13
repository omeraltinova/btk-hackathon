import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_colors.dart';

import '../data/api_client.dart';
import '../data/models/user.dart';
import '../data/repositories/coach_repos.dart';
import '../data/repositories/core_repos.dart';
import '../data/session_store.dart';

/// API client singleton.
final Provider<ApiClient> apiClientProvider = Provider<ApiClient>((ref) => ApiClient());

final Provider<AuthRepository> authRepoProvider =
    Provider<AuthRepository>((ref) => AuthRepository(ref.watch(apiClientProvider)));
final Provider<CategoryRepository> categoryRepoProvider =
    Provider<CategoryRepository>((ref) => CategoryRepository(ref.watch(apiClientProvider)));
final Provider<TransactionRepository> transactionRepoProvider =
    Provider<TransactionRepository>((ref) => TransactionRepository(ref.watch(apiClientProvider)));
final Provider<SubscriptionRepository> subscriptionRepoProvider =
    Provider<SubscriptionRepository>((ref) => SubscriptionRepository(ref.watch(apiClientProvider)));
final Provider<ReceiptRepository> receiptRepoProvider =
    Provider<ReceiptRepository>((ref) => ReceiptRepository(ref.watch(apiClientProvider)));
final Provider<SavingGoalRepository> goalRepoProvider =
    Provider<SavingGoalRepository>((ref) => SavingGoalRepository(ref.watch(apiClientProvider)));
final Provider<InsightRepository> insightRepoProvider =
    Provider<InsightRepository>((ref) => InsightRepository(ref.watch(apiClientProvider)));
final Provider<FamilyRepository> familyRepoProvider =
    Provider<FamilyRepository>((ref) => FamilyRepository(ref.watch(apiClientProvider)));
final Provider<MemoryRepository> memoryRepoProvider =
    Provider<MemoryRepository>((ref) => MemoryRepository(ref.watch(apiClientProvider)));
final Provider<ConversationRepository> conversationRepoProvider =
    Provider<ConversationRepository>((ref) => ConversationRepository(ref.watch(apiClientProvider)));
final Provider<ChatRepository> chatRepoProvider =
    Provider<ChatRepository>((ref) => ChatRepository(ref.watch(apiClientProvider)));
final Provider<MediaRepository> mediaRepoProvider =
    Provider<MediaRepository>((ref) => MediaRepository(ref.watch(apiClientProvider)));

/// Session state: base user + active (child) profile.
class SessionState {
  const SessionState({
    this.baseUser,
    this.activeProfileUser,
    this.loading = true,
    this.checked = false,
  });

  final AuthUser? baseUser;
  final AuthUser? activeProfileUser;
  final bool loading;
  final bool checked;

  /// The user whose data scope is active (child profile when switched).
  AuthUser? get effectiveUser => activeProfileUser ?? baseUser;

  bool get isAuthenticated => baseUser != null;

  SessionState copyWith({
    AuthUser? baseUser,
    AuthUser? activeProfileUser,
    bool clearActiveProfile = false,
    bool? loading,
    bool? checked,
  }) =>
      SessionState(
        baseUser: baseUser ?? this.baseUser,
        activeProfileUser:
            clearActiveProfile ? null : (activeProfileUser ?? this.activeProfileUser),
        loading: loading ?? this.loading,
        checked: checked ?? this.checked,
      );
}

class SessionController extends AsyncNotifier<SessionState> {
  @override
  Future<SessionState> build() async {
    final AuthUser? base = await SessionStore.instance.baseUser();
    final AuthUser? active = await SessionStore.instance.effectiveUser();
    final bool hasActive = active != null && base != null && active.id != base.id;
    return SessionState(
      baseUser: base,
      activeProfileUser: hasActive ? active : null,
      loading: false,
      checked: true,
    );
  }

  Future<void> login(String email, String password) async {
    final AuthRepository repo = ref.read(authRepoProvider);
    final TokenResponse token = await repo.login(email, password);
    await SessionStore.instance.saveBaseSession(token);
    await SessionStore.instance.clearActiveProfile();
    state = AsyncData(SessionState(
      baseUser: token.user,
      loading: false,
      checked: true,
    ));
  }

  Future<void> register({
    required String email,
    required String password,
    required String name,
    required String role,
    String? birthDate,
    String financeLevel = 'beginner',
  }) async {
    final AuthRepository repo = ref.read(authRepoProvider);
    final TokenResponse token = await repo.register(
      email: email,
      password: password,
      name: name,
      role: role,
      birthDate: birthDate,
      financeLevel: financeLevel,
    );
    await SessionStore.instance.saveBaseSession(token);
    await SessionStore.instance.clearActiveProfile();
    state = AsyncData(SessionState(baseUser: token.user, loading: false, checked: true));
  }

  /// Family switch: store the child token as the active profile.
  Future<void> switchProfile(String childId) async {
    final FamilyRepository repo = ref.read(familyRepoProvider);
    final dynamic data = await repo.switchToChild(childId);
    final TokenResponse token = TokenResponse.fromJson(data as Map<String, dynamic>);
    await SessionStore.instance.saveActiveProfile(token);
    state = AsyncData(
      state.value!.copyWith(activeProfileUser: token.user),
    );
  }

  /// Return to the parent's own profile.
  Future<void> backToSelf() async {
    await SessionStore.instance.clearActiveProfile();
    state = AsyncData(state.value!.copyWith(clearActiveProfile: true));
  }

  Future<void> refreshActiveUser() async {
    final AuthRepository repo = ref.read(authRepoProvider);
    try {
      final AuthUser me = await repo.me();
      final SessionState current = state.value!;
      if (current.activeProfileUser != null) {
        state = AsyncData(current.copyWith(activeProfileUser: me));
        // Keep the stored profile user in sync.
        await SessionStore.instance.saveActiveProfile(
          TokenResponse(
            accessToken: (await SessionStore.instance.backendToken())!,
            tokenType: 'bearer',
            expiresInDays: 7,
            user: me,
          ),
        );
      } else {
        state = AsyncData(current.copyWith(baseUser: me));
      }
    } on ApiException {
      // Token expired → handled by 401 redirect at call sites.
    }
  }

  Future<void> logout() async {
    await SessionStore.instance.clearBaseSession();
    state = const AsyncData(SessionState(loading: false, checked: true));
  }
}

final AsyncNotifierProvider<SessionController, SessionState> sessionProvider =
    AsyncNotifierProvider<SessionController, SessionState>(SessionController.new);

/// Whether the effective profile is a minor → kid (lite) mode.
final Provider<bool> kidModeProvider = Provider<bool>((ref) {
  final SessionState? session = ref.watch(sessionProvider).valueOrNull;
  return session?.effectiveUser?.isMinor ?? false;
});

// ---- Theme ----

class ThemeController extends AsyncNotifier<ThemeModePref> {
  @override
  Future<ThemeModePref> build() => SessionStore.instance.themeMode();

  Future<void> setMode(ThemeModePref mode) async {
    await SessionStore.instance.saveThemeMode(mode);
    state = AsyncData(mode);
  }

  Future<void> toggle() async {
    final ThemeModePref current = state.value ?? ThemeModePref.system;
    await setMode(current == ThemeModePref.dark ? ThemeModePref.light : ThemeModePref.dark);
  }
}

final AsyncNotifierProvider<ThemeController, ThemeModePref> themePrefProvider =
    AsyncNotifierProvider<ThemeController, ThemeModePref>(ThemeController.new);

/// Resolved theme mode (system preference when 'system').
final Provider<ThemeMode> resolvedThemeModeProvider = Provider<ThemeMode>((ref) {
  final ThemeModePref pref = ref.watch(themePrefProvider).valueOrNull ?? ThemeModePref.system;
  return switch (pref) {
    ThemeModePref.light => ThemeMode.light,
    ThemeModePref.dark => ThemeMode.dark,
    ThemeModePref.system => ThemeMode.system,
  };
});

/// Current [LedgerPalette] based on platform brightness + theme mode.
final Provider<LedgerPalette> paletteProvider = Provider<LedgerPalette>((ref) {
  final ThemeMode mode = ref.watch(resolvedThemeModeProvider);
  // Brightness resolution against the real platform happens in MaterialApp
  // builder; for providers we approximate with the theme mode.
  if (mode == ThemeMode.dark) return const LedgerPalette.dark();
  if (mode == ThemeMode.light) return const LedgerPalette.light();
  // System: widgets should read palette via context extension instead.
  return const LedgerPalette.light();
});

/// Auto TTS preference (kid mode defaults it on when first enabled).
class AutoTtsController extends AsyncNotifier<bool> {
  @override
  Future<bool> build() => SessionStore.instance.autoTts();

  Future<void> set(bool value) async {
    await SessionStore.instance.saveAutoTts(value);
    state = AsyncData(value);
  }
}

final AsyncNotifierProvider<AutoTtsController, bool> autoTtsProvider =
    AsyncNotifierProvider<AutoTtsController, bool>(AutoTtsController.new);
