import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../models/auth_models.dart';
import '../models/json_readers.dart';

JsonMap _asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  throw const ApiException(0, 'Sunucudan beklenmeyen bir yanıt geldi.');
}

List<JsonMap> _asList(Object? value) {
  if (value is List<dynamic>) {
    return value.whereType<Map<String, dynamic>>().toList(growable: false);
  }
  throw const ApiException(0, 'Sunucudan beklenmeyen bir yanıt geldi.');
}

/// Account endpoints (`/api/auth/*`). Login and register run without a token;
/// `me` and account edits follow the active profile, as on the web.
class AuthRepository {
  const AuthRepository(this._api);

  final ApiClient _api;

  Future<TokenResponse> login({required String email, required String password}) async {
    final json = await _api.postJson(
      '/api/auth/login',
      body: <String, dynamic>{'email': email, 'password': password},
      useActiveProfile: false,
      notifyUnauthorized: false,
    );
    return TokenResponse.fromJson(_asMap(json));
  }

  /// Registers a parent or individual account (18+). Child profiles are created by parents.
  Future<TokenResponse> register({
    required String email,
    required String password,
    required String name,
    required String role,
    required String financeLevel,
    String? birthDate,
  }) async {
    final json = await _api.postJson(
      '/api/auth/register',
      body: <String, dynamic>{
        'email': email,
        'password': password,
        'name': name,
        'role': role,
        'finance_level': financeLevel,
        'birth_date': ?birthDate,
      },
      useActiveProfile: false,
      notifyUnauthorized: false,
    );
    return TokenResponse.fromJson(_asMap(json));
  }

  Future<List<DemoAccount>> demoAccounts() async {
    final json = await _api.getJson(
      '/api/auth/demo-accounts',
      useActiveProfile: false,
      notifyUnauthorized: false,
    );
    return _asList(json).map(DemoAccount.fromJson).toList(growable: false);
  }

  Future<AuthUser> me({bool useActiveProfile = false, bool notifyUnauthorized = true}) async {
    final json = await _api.getJson(
      '/api/auth/me',
      useActiveProfile: useActiveProfile,
      notifyUnauthorized: notifyUnauthorized,
    );
    return AuthUser.fromJson(_asMap(json));
  }

  /// Updates the signed-in account (not the active child profile), as the web does.
  Future<AuthUser> updateMe(AccountUpdateInput input) async {
    final json = await _api.patchJson(
      '/api/auth/me',
      body: input.toJson(),
      useActiveProfile: false,
    );
    return AuthUser.fromJson(_asMap(json));
  }

  /// Permanently deletes the signed-in account (demo accounts are refused by the backend).
  Future<void> deleteMe({required String currentPassword}) async {
    await _api.deleteJson(
      '/api/auth/me',
      body: <String, dynamic>{'current_password': currentPassword},
      useActiveProfile: false,
    );
  }

  /// Parent-only: issues a child profile token (`POST /api/family/switch/{id}`).
  /// Runs with the parent token, so it never uses the active profile.
  Future<TokenResponse> switchToChild(String childId) async {
    final json = await _api.postJson('/api/family/switch/$childId', useActiveProfile: false);
    return TokenResponse.fromJson(_asMap(json));
  }
}
