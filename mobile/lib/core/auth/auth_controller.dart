import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../api/chat_stream_client.dart';
import '../config/app_config.dart';
import '../models/auth_models.dart';
import '../storage/session_store.dart';
import 'auth_repository.dart';

/// A child profile opened by a parent. Normal API calls use [token] while it is
/// active; the parent session stays in storage so the parent can switch back.
class ActiveProfile {
  const ActiveProfile({required this.token, required this.user});

  final String token;
  final AuthUser user;
}

class AuthSession {
  const AuthSession({required this.token, required this.user, this.activeProfile});

  /// The signed-in parent or individual token.
  final String token;
  final AuthUser user;
  final ActiveProfile? activeProfile;

  /// Whose data the screens show: the active child profile, else the account.
  AuthUser get identity => activeProfile?.user ?? user;

  AuthSession copyWith({AuthUser? user, ActiveProfile? activeProfile, bool clearActive = false}) =>
      AuthSession(
        token: token,
        user: user ?? this.user,
        activeProfile: clearActive ? null : (activeProfile ?? this.activeProfile),
      );
}

enum AuthStatus { unknown, signedOut, signedIn }

class AuthState {
  const AuthState._(this.status, this.session);

  const AuthState.unknown() : this._(AuthStatus.unknown, null);
  const AuthState.signedOut() : this._(AuthStatus.signedOut, null);
  const AuthState.signedIn(AuthSession session) : this._(AuthStatus.signedIn, session);

  final AuthStatus status;
  final AuthSession? session;

  bool get isAuthenticated => status == AuthStatus.signedIn;
  AuthUser? get user => session?.user;
  AuthUser? get identity => session?.identity;
  ActiveProfile? get activeProfile => session?.activeProfile;
}

final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient(
    baseUrl: AppConfig.apiBaseUrl,
    tokenProvider: ({required bool useActiveProfile}) =>
        ref.read(authControllerProvider.notifier).tokenFor(useActiveProfile: useActiveProfile),
    onUnauthorized: () => ref.read(authControllerProvider.notifier).handleUnauthorized(),
  );
  ref.onDispose(client.close);
  return client;
});

final chatStreamClientProvider = Provider<ChatStreamClient>((ref) {
  return ChatStreamClient(
    baseUrl: AppConfig.apiBaseUrl,
    tokenProvider: ({required bool useActiveProfile}) =>
        ref.read(authControllerProvider.notifier).tokenFor(useActiveProfile: useActiveProfile),
  );
});

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(apiClientProvider)),
);

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

/// Changes whenever the visible profile changes. Data providers watch this so
/// they refetch after a parent switches into a child profile (or back).
final activeScopeProvider = Provider<String?>(
  (ref) => ref.watch(authControllerProvider.select((state) => state.identity?.id)),
);

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    unawaited(_restore());
    return const AuthState.unknown();
  }

  /// Token for a request. The active child token wins when [useActiveProfile] is true.
  Future<String?> tokenFor({required bool useActiveProfile}) async {
    final session = state.session;
    if (session == null) return null;
    if (useActiveProfile && session.activeProfile != null) {
      return session.activeProfile!.token;
    }
    return session.token;
  }

  Future<void> login({required String email, required String password}) async {
    final response = await ref
        .read(authRepositoryProvider)
        .login(email: email.trim().toLowerCase(), password: password);
    await _startSession(response);
  }

  Future<void> register({
    required String email,
    required String password,
    required String name,
    required String role,
    required String financeLevel,
    String? birthDate,
  }) async {
    final response = await ref
        .read(authRepositoryProvider)
        .register(
          email: email.trim().toLowerCase(),
          password: password,
          name: name,
          role: role,
          financeLevel: financeLevel,
          birthDate: birthDate,
        );
    await _startSession(response);
  }

  /// Opens a child profile (parent only). Family calls keep using the parent token.
  Future<void> switchToChild(String childId) async {
    final response = await ref.read(authRepositoryProvider).switchToChild(childId);
    await ref.read(sessionStoreProvider).writeActiveProfile(response.accessToken, response.user);
    final session = state.session;
    if (session == null) return;
    state = AuthState.signedIn(
      session.copyWith(
        activeProfile: ActiveProfile(token: response.accessToken, user: response.user),
      ),
    );
  }

  /// Returns to the parent account.
  Future<void> clearActiveProfile() async {
    await ref.read(sessionStoreProvider).clearActiveProfile();
    final session = state.session;
    if (session == null) return;
    state = AuthState.signedIn(session.copyWith(clearActive: true));
  }

  /// Reloads the account from `GET /api/auth/me`, keeping the active profile.
  Future<void> refreshUser() async {
    final session = state.session;
    if (session == null) return;
    final repo = ref.read(authRepositoryProvider);
    final profile = session.activeProfile;
    if (profile != null) {
      final user = await repo.me(useActiveProfile: true, notifyUnauthorized: false);
      await ref.read(sessionStoreProvider).writeActiveUser(user);
      state = AuthState.signedIn(
        session.copyWith(activeProfile: ActiveProfile(token: profile.token, user: user)),
      );
      return;
    }
    final user = await repo.me(notifyUnauthorized: false);
    await ref.read(sessionStoreProvider).writeUser(user);
    state = AuthState.signedIn(session.copyWith(user: user));
  }

  /// Saves account edits. Edits apply to whichever profile is active.
  Future<void> updateAccount(AccountUpdateInput input) async {
    final session = state.session;
    if (session == null) return;
    final updated = await ref.read(authRepositoryProvider).updateMe(input);
    final profile = session.activeProfile;
    if (profile != null) {
      await ref.read(sessionStoreProvider).writeActiveUser(updated);
      state = AuthState.signedIn(
        session.copyWith(activeProfile: ActiveProfile(token: profile.token, user: updated)),
      );
      return;
    }
    await ref.read(sessionStoreProvider).writeUser(updated);
    state = AuthState.signedIn(session.copyWith(user: updated));
  }

  /// Permanently deletes the account, then signs out. Demo accounts are refused by the backend.
  Future<void> deleteAccount({required String currentPassword}) async {
    await ref.read(authRepositoryProvider).deleteMe(currentPassword: currentPassword);
    await logout();
  }

  Future<void> logout() async {
    state = const AuthState.signedOut();
    await ref.read(sessionStoreProvider).clear();
  }

  /// Called by the API client on HTTP 401: the session is no longer valid.
  void handleUnauthorized() {
    if (state.isAuthenticated) unawaited(logout());
  }

  Future<void> _startSession(TokenResponse response) async {
    await ref.read(sessionStoreProvider).writeSession(response.accessToken, response.user);
    state = AuthState.signedIn(AuthSession(token: response.accessToken, user: response.user));
  }

  Future<void> _restore() async {
    final stored = await ref.read(sessionStoreProvider).read();
    if (stored == null) {
      state = const AuthState.signedOut();
      return;
    }
    final activeProfile = stored.activeToken == null || stored.activeUser == null
        ? null
        : ActiveProfile(token: stored.activeToken!, user: stored.activeUser!);
    state = AuthState.signedIn(
      AuthSession(token: stored.token, user: stored.user, activeProfile: activeProfile),
    );
    try {
      final user = await ref
          .read(authRepositoryProvider)
          .me(notifyUnauthorized: false);
      final current = state.session;
      if (current == null) return;
      await ref.read(sessionStoreProvider).writeUser(user);
      state = AuthState.signedIn(current.copyWith(user: user));
    } on ApiException catch (error) {
      // Offline start keeps the stored session; an expired token signs out.
      if (error.isUnauthorized) await logout();
    }
  }
}
