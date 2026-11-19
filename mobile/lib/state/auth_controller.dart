import 'package:cuzdan_kocu/core/network/api_error.dart';
import 'package:cuzdan_kocu/models/auth_models.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AuthState {
  const AuthState({
    this.isInitialized = false,
    this.sessionToken,
    this.sessionUser,
    this.activeChildProfile,
    this.isSubmitting = false,
    this.error,
    this.demoAccounts = const <DemoAccount>[],
    this.isLoadingDemoAccounts = false,
    this.demoAccountsError,
    this.profileVersion = 0,
  });

  final bool isInitialized;
  final String? sessionToken;
  final AuthUser? sessionUser;
  final ActiveChildProfile? activeChildProfile;
  final bool isSubmitting;
  final String? error;
  final List<DemoAccount> demoAccounts;
  final bool isLoadingDemoAccounts;
  final String? demoAccountsError;

  /// Incremented on login, logout, or child profile switch so dependent
  /// feature controllers reload data immediately (mobile equivalent of web's
  /// `ACTIVE_PROFILE_EVENT`).
  final int profileVersion;

  bool get isAuthenticated =>
      sessionToken != null && sessionToken!.isNotEmpty && sessionUser != null;

  AuthUser? get effectiveUser => activeChildProfile?.user ?? sessionUser;

  bool get isKid => effectiveUser?.isMinor ?? false;

  bool get isActingAsChild =>
      activeChildProfile != null && activeChildProfile!.user.isChild;

  AuthState copyWith({
    bool? isInitialized,
    String? sessionToken,
    bool clearSession = false,
    AuthUser? sessionUser,
    ActiveChildProfile? activeChildProfile,
    bool clearActiveChild = false,
    bool? isSubmitting,
    String? error,
    bool clearError = false,
    List<DemoAccount>? demoAccounts,
    bool? isLoadingDemoAccounts,
    String? demoAccountsError,
    bool clearDemoAccountsError = false,
    int? profileVersion,
  }) {
    return AuthState(
      isInitialized: isInitialized ?? this.isInitialized,
      sessionToken: clearSession ? null : (sessionToken ?? this.sessionToken),
      sessionUser: clearSession ? null : (sessionUser ?? this.sessionUser),
      activeChildProfile: (clearSession || clearActiveChild)
          ? null
          : (activeChildProfile ?? this.activeChildProfile),
      isSubmitting: isSubmitting ?? this.isSubmitting,
      error: clearError ? null : (error ?? this.error),
      demoAccounts: demoAccounts ?? this.demoAccounts,
      isLoadingDemoAccounts:
          isLoadingDemoAccounts ?? this.isLoadingDemoAccounts,
      demoAccountsError: clearDemoAccountsError
          ? null
          : (demoAccountsError ?? this.demoAccountsError),
      profileVersion: profileVersion ?? this.profileVersion,
    );
  }
}

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() => const AuthState();

  Future<void> initialize() async {
    if (state.isInitialized) return;
    final store = ref.read(localStoreProvider);
    final token = await store.readSessionToken();
    final user = store.readSessionUser();
    final activeChild = await store.readActiveProfile();

    state = state.copyWith(
      isInitialized: true,
      sessionToken: token,
      sessionUser: user,
      activeChildProfile: activeChild,
    );

    if (token != null && token.isNotEmpty && user != null) {
      // Refresh user identity silently in background so age/age_status stays fresh.
      try {
        final raw = await ref
            .read(apiClientProvider)
            .getJson('/api/auth/me', useActiveProfile: false);
        if (raw is Map<String, dynamic>) {
          final refreshed = AuthUser.fromJson(raw);
          await store.updateSessionUser(refreshed);
          state = state.copyWith(sessionUser: refreshed);
        }
      } on ApiError catch (err) {
        if (err.status == 401) {
          await logout();
        }
      } catch (_) {
        // Offline tolerance: keep cached user until network returns.
      }
    }
  }

  Future<void> loadDemoAccounts() async {
    state = state.copyWith(
      isLoadingDemoAccounts: true,
      clearDemoAccountsError: true,
    );
    try {
      final raw = await ref
          .read(apiClientProvider)
          .getJson('/api/auth/demo-accounts', includeAuth: false);
      final list = (raw as List<dynamic>? ?? const <dynamic>[])
          .map((e) => DemoAccount.fromJson(e as Map<String, dynamic>))
          .toList();
      state = state.copyWith(demoAccounts: list, isLoadingDemoAccounts: false);
    } catch (_) {
      state = state.copyWith(
        isLoadingDemoAccounts: false,
        demoAccounts: const <DemoAccount>[],
        demoAccountsError:
            'Demo hesaplar yüklenemedi, e-posta ile giriş yapabilirsin.',
      );
    }
  }

  Future<bool> login({required String email, required String password}) async {
    final trimmedEmail = email.trim().toLowerCase();
    if (trimmedEmail.isEmpty || password.isEmpty) {
      state = state.copyWith(error: 'E-posta ve şifre gerekli.');
      return false;
    }

    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final raw = await ref
          .read(apiClientProvider)
          .postJson(
            '/api/auth/login',
            includeAuth: false,
            body: <String, dynamic>{
              'email': trimmedEmail,
              'password': password,
            },
          );
      if (raw is! Map<String, dynamic>) {
        state = state.copyWith(
          isSubmitting: false,
          error: 'Oturum yanıtı okunamadı.',
        );
        return false;
      }
      final tokenRes = TokenResponse.fromJson(raw);
      final store = ref.read(localStoreProvider);
      await store.clearActiveProfile();
      await store.clearActiveConversationId();
      await store.saveSession(tokenRes.accessToken, tokenRes.user);
      state = state.copyWith(
        isSubmitting: false,
        sessionToken: tokenRes.accessToken,
        sessionUser: tokenRes.user,
        clearActiveChild: true,
        profileVersion: state.profileVersion + 1,
      );
      return true;
    } on ApiError catch (err) {
      state = state.copyWith(
        isSubmitting: false,
        error: err.status == 401 ? 'E-posta veya şifre hatalı.' : err.detail,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        error: 'E-posta veya şifre hatalı.',
      );
      return false;
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
    required String role,
    String? birthDate,
  }) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final raw = await ref
          .read(apiClientProvider)
          .postJson(
            '/api/auth/register',
            includeAuth: false,
            body: <String, dynamic>{
              'name': name.trim(),
              'email': email.trim().toLowerCase(),
              'password': password,
              'role': role,
              'birth_date': (birthDate == null || birthDate.trim().isEmpty)
                  ? null
                  : birthDate.trim(),
            },
          );
      if (raw is! Map<String, dynamic>) {
        state = state.copyWith(
          isSubmitting: false,
          error: 'Kayıt tamamlanamadı, tekrar dener misin?',
        );
        return false;
      }
      final tokenRes = TokenResponse.fromJson(raw);
      final store = ref.read(localStoreProvider);
      await store.clearActiveProfile();
      await store.clearActiveConversationId();
      await store.saveSession(tokenRes.accessToken, tokenRes.user);
      state = state.copyWith(
        isSubmitting: false,
        sessionToken: tokenRes.accessToken,
        sessionUser: tokenRes.user,
        clearActiveChild: true,
        profileVersion: state.profileVersion + 1,
      );
      return true;
    } on ApiError catch (err) {
      state = state.copyWith(isSubmitting: false, error: err.detail);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        error: 'Kayıt tamamlanamadı, tekrar dener misin?',
      );
      return false;
    }
  }

  Future<void> switchToChildProfile(TokenResponse response) async {
    final profile = ActiveChildProfile(
      backendToken: response.accessToken,
      user: response.user,
    );
    final store = ref.read(localStoreProvider);
    await store.saveActiveProfile(profile);
    await store.clearActiveConversationId();
    state = state.copyWith(
      activeChildProfile: profile,
      profileVersion: state.profileVersion + 1,
    );
  }

  Future<void> returnToParentProfile() async {
    final store = ref.read(localStoreProvider);
    await store.clearActiveProfile();
    await store.clearActiveConversationId();
    state = state.copyWith(
      clearActiveChild: true,
      profileVersion: state.profileVersion + 1,
    );
  }

  Future<AuthUser> updateAccount({
    required String name,
    required String email,
    required String financeLevel,
    String? birthDate,
    String? currentPassword,
    String? newPassword,
  }) async {
    final body = <String, dynamic>{
      'name': name.trim(),
      'email': email.trim().toLowerCase(),
      'birth_date': (birthDate == null || birthDate.trim().isEmpty)
          ? null
          : birthDate.trim(),
      'finance_level': financeLevel,
    };
    if (currentPassword != null &&
        currentPassword.isNotEmpty &&
        newPassword != null &&
        newPassword.isNotEmpty) {
      body['current_password'] = currentPassword;
      body['new_password'] = newPassword;
    }
    final raw = await ref
        .read(apiClientProvider)
        .patchJson('/api/auth/me', body: body, useActiveProfile: false);
    final updated = AuthUser.fromJson(raw as Map<String, dynamic>);
    await ref.read(localStoreProvider).updateSessionUser(updated);
    state = state.copyWith(sessionUser: updated);
    return updated;
  }

  Future<void> deleteAccount(String currentPassword) async {
    await ref
        .read(apiClientProvider)
        .deleteJson(
          '/api/auth/me',
          body: <String, dynamic>{'current_password': currentPassword},
          useActiveProfile: false,
        );
    await logout();
  }

  Future<void> logout() async {
    await ref.read(localStoreProvider).clearSession();
    state = state.copyWith(
      clearSession: true,
      clearActiveChild: true,
      clearError: true,
      profileVersion: state.profileVersion + 1,
    );
  }

  void clearError() {
    if (state.error != null) {
      state = state.copyWith(clearError: true);
    }
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);

/// Convenience provider mirroring `useKidMode()` on web (`age_status == 'minor'`).
final isKidModeProvider = Provider<bool>((ref) {
  return ref.watch(authProvider.select((s) => s.isKid));
});
