import '../api_client.dart';
import '../models/domain.dart';
import '../models/transaction.dart';
import '../models/user.dart';

/// Auth endpoints (`/api/auth/*`).
class AuthRepository {
  AuthRepository(this._client);

  final ApiClient _client;

  Future<TokenResponse> login(String email, String password) async {
    final dynamic data = await _client.post('/api/auth/login', body: {
      'email': email,
      'password': password,
    }, auth: false);
    return TokenResponse.fromJson(data as Map<String, dynamic>);
  }

  Future<TokenResponse> register({
    required String email,
    required String password,
    required String name,
    required String role,
    String? birthDate,
    String financeLevel = 'beginner',
  }) async {
    final dynamic data = await _client.post('/api/auth/register', body: {
      'email': email,
      'password': password,
      'name': name,
      'role': role,
      'birth_date': birthDate,
      'finance_level': financeLevel,
    }, auth: false);
    return TokenResponse.fromJson(data as Map<String, dynamic>);
  }

  Future<List<DemoAccount>> demoAccounts() async {
    final dynamic data = await _client.get('/api/auth/demo-accounts');
    return (data as List<dynamic>)
        .map((e) => DemoAccount.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<AuthUser> me() async {
    final dynamic data = await _client.get('/api/auth/me');
    return AuthUser.fromJson(data as Map<String, dynamic>);
  }

  Future<AuthUser> updateMe(Map<String, dynamic> body) async {
    final dynamic data = await _client.patch('/api/auth/me', body: body);
    return AuthUser.fromJson(data as Map<String, dynamic>);
  }

  Future<void> deleteMe() => _client.delete('/api/auth/me');
}

/// Category + envelope endpoints (`/api/categories*`).
class CategoryRepository {
  CategoryRepository(this._client);

  final ApiClient _client;

  Future<List<Category>> list() async {
    final dynamic data = await _client.get('/api/categories');
    return (data as List<dynamic>)
        .map((e) => Category.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Category> create({required String name, String? icon, String? budgetMonthly}) async {
    final dynamic data = await _client.post('/api/categories', body: {
      'name': name,
      'icon': icon,
      'budget_monthly': budgetMonthly,
    });
    return Category.fromJson(data as Map<String, dynamic>);
  }

  Future<Category> createEnvelope(String name, String budgetMonthly) async {
    final dynamic data = await _client.post('/api/categories/envelopes', body: {
      'name': name,
      'budget_monthly': budgetMonthly,
    });
    return Category.fromJson(data as Map<String, dynamic>);
  }

  Future<Category> updateEnvelope(String slug, String budgetMonthly) async {
    final dynamic data = await _client.patch('/api/categories/envelopes/$slug', body: {
      'budget_monthly': budgetMonthly,
    });
    return Category.fromJson(data as Map<String, dynamic>);
  }

  Future<void> deleteEnvelope(String slug) =>
      _client.delete('/api/categories/envelopes/$slug');
}

/// Transaction endpoints (`/api/transactions*`).
class TransactionRepository {
  TransactionRepository(this._client);

  final ApiClient _client;

  Future<List<Transaction>> list({int limit = 100, int offset = 0}) async {
    final dynamic data =
        await _client.get('/api/transactions?limit=$limit&offset=$offset');
    return (data as List<dynamic>)
        .map((e) => Transaction.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Transaction> create(TransactionCreateInput input) async {
    final dynamic data = await _client.post('/api/transactions', body: input.toJson());
    return Transaction.fromJson(data as Map<String, dynamic>);
  }

  Future<Transaction> update(String id, TransactionUpdateInput input) async {
    final dynamic data = await _client.patch('/api/transactions/$id', body: input.toJson());
    return Transaction.fromJson(data as Map<String, dynamic>);
  }

  Future<void> delete(String id) => _client.delete('/api/transactions/$id');

  Future<TransactionSummary> summary() async {
    final dynamic data = await _client.get('/api/transactions/summary');
    return TransactionSummary.fromJson(data as Map<String, dynamic>);
  }
}

/// Recurring payment endpoints (`/api/subscriptions*`, `/api/recurring`).
class SubscriptionRepository {
  SubscriptionRepository(this._client);

  final ApiClient _client;

  Future<List<Subscription>> list() async {
    final dynamic data = await _client.get('/api/subscriptions');
    return (data as List<dynamic>)
        .map((e) => Subscription.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Subscription> create(SubscriptionInput input) async {
    final dynamic data = await _client.post('/api/subscriptions', body: input.toJson());
    return Subscription.fromJson(data as Map<String, dynamic>);
  }

  Future<Subscription> update(String id, Map<String, dynamic> body) async {
    final dynamic data = await _client.patch('/api/subscriptions/$id', body: body);
    return Subscription.fromJson(data as Map<String, dynamic>);
  }

  Future<void> delete(String id) => _client.delete('/api/subscriptions/$id');

  /// Trigger recurring materialization (writes due transactions).
  Future<void> materialize() => _client.post('/api/recurring/materialize');
}
