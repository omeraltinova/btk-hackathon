import 'dart:io';

import '../core/api_client.dart';
import '../core/models.dart';

class ApiService {
  const ApiService(this._client);
  final ApiClient _client;

  Future<List<DemoAccount>> demoAccounts() async {
    final list = await _client.getList('/api/auth/demo-accounts');
    return list.map((e) => DemoAccount.fromJson((e as Map).cast<String, dynamic>())).toList();
  }

  Future<TokenResponse> login(String email, String password) async {
    final data = await _client.sendJson('/api/auth/login', 'POST', {'email': email, 'password': password});
    return TokenResponse.fromJson(data);
  }

  Future<TokenResponse> register({required String name, required String email, required String password, required String role, String? birthDate, String financeLevel = 'beginner'}) async {
    final body = <String, dynamic>{'name': name, 'email': email, 'password': password, 'role': role, 'finance_level': financeLevel};
    if (birthDate != null && birthDate.isNotEmpty) body['birth_date'] = birthDate;
    final data = await _client.sendJson('/api/auth/register', 'POST', body);
    return TokenResponse.fromJson(data);
  }

  Future<AuthUser> me() async {
    final data = await _client.getJson('/api/auth/me');
    return AuthUser.fromJson(data);
  }

  Future<AuthUser> updateMe(Map<String, dynamic> body) async {
    final data = await _client.sendJson('/api/auth/me', 'PATCH', body);
    return AuthUser.fromJson(data);
  }

  Future<void> deleteMe(String currentPassword) async {
    await _client.sendJson('/api/auth/me', 'DELETE', {'current_password': currentPassword});
  }

  Future<List<Category>> categories() async {
    final list = await _client.getList('/api/categories');
    return list.map((e) => Category.fromJson((e as Map).cast<String, dynamic>())).toList();
  }

  Future<Category> createCategory({required String name, String? budgetMonthly}) async {
    final body = <String, dynamic>{'name': name};
    if (budgetMonthly != null) body['budget_monthly'] = budgetMonthly;
    final data = await _client.sendJson('/api/categories', 'POST', body);
    return Category.fromJson(data);
  }

  Future<Category> createEnvelope({required String name, required String budgetMonthly}) async {
    final data = await _client.sendJson('/api/categories/envelopes', 'POST', {'name': name, 'budget_monthly': budgetMonthly});
    return Category.fromJson(data);
  }

  Future<Category> updateEnvelope(String slug, String budgetMonthly) async {
    final data = await _client.sendJson('/api/categories/envelopes/$slug', 'PATCH', {'budget_monthly': budgetMonthly});
    return Category.fromJson(data);
  }

  Future<void> deleteEnvelope(String slug) async {
    await _client.sendJson('/api/categories/envelopes/$slug', 'DELETE', {});
  }

  Future<List<Transaction>> transactions({int limit = 100}) async {
    final list = await _client.getList('/api/transactions?limit=$limit');
    return list.map((e) => Transaction.fromJson((e as Map).cast<String, dynamic>())).toList();
  }

  Future<TransactionSummary> transactionSummary() async {
    final data = await _client.getJson('/api/transactions/summary');
    return TransactionSummary.fromJson(data);
  }

  Future<Transaction> createTransaction(Map<String, dynamic> body) async {
    final data = await _client.sendJson('/api/transactions', 'POST', body);
    return Transaction.fromJson(data);
  }

  Future<Transaction> updateTransaction(String id, Map<String, dynamic> body) async {
    final data = await _client.sendJson('/api/transactions/$id', 'PATCH', body);
    return Transaction.fromJson(data);
  }

  Future<void> deleteTransaction(String id) async {
    await _client.sendJson('/api/transactions/$id', 'DELETE', {});
  }

  Future<List<Subscription>> subscriptions() async {
    final list = await _client.getList('/api/subscriptions');
    return list.map((e) => Subscription.fromJson((e as Map).cast<String, dynamic>())).toList();
  }

  Future<Subscription> createSubscription(Map<String, dynamic> body) async {
    final data = await _client.sendJson('/api/subscriptions', 'POST', body);
    return Subscription.fromJson(data);
  }

  Future<Subscription> updateSubscription(String id, Map<String, dynamic> body) async {
    final data = await _client.sendJson('/api/subscriptions/$id', 'PATCH', body);
    return Subscription.fromJson(data);
  }

  Future<void> deleteSubscription(String id) async {
    await _client.sendJson('/api/subscriptions/$id', 'DELETE', {});
  }

  Future<ReceiptCandidate> uploadReceipt(File file) async {
    final res = await _client.uploadReceipt(file);
    return ReceiptCandidate.fromJson(res.raw);
  }

  Future<List<SavingGoal>> goals({String? status}) async {
    final q = status != null ? '?status=$status' : '';
    final list = await _client.getList('/api/saving-goals$q');
    return list.map((e) => SavingGoal.fromJson((e as Map).cast<String, dynamic>())).toList();
  }

  Future<SavingGoal> createGoal(Map<String, dynamic> body) async {
    final data = await _client.sendJson('/api/saving-goals', 'POST', body);
    return SavingGoal.fromJson(data);
  }

  Future<GoalProgress> goalProgress(String id) async {
    final data = await _client.getJson('/api/saving-goals/$id/progress');
    return GoalProgress.fromJson(data);
  }

  Future<SavingGoal> updateGoal(String id, Map<String, dynamic> body) async {
    final data = await _client.sendJson('/api/saving-goals/$id', 'PATCH', body);
    return SavingGoal.fromJson(data);
  }

  Future<void> deleteGoal(String id) async {
    await _client.sendJson('/api/saving-goals/$id', 'DELETE', {});
  }

  Future<List<ConversationItem>> conversations({int limit = 50}) async {
    final list = await _client.getList('/api/conversations?limit=$limit');
    return list.map((e) => ConversationItem.fromJson((e as Map).cast<String, dynamic>())).toList();
  }

  Future<List<ChatHistoryMessage>> conversationMessages(String id) async {
    final data = await _client.getJson('/api/conversations/$id/messages?limit=200');
    final msgs = (data['messages'] as List?) ?? [];
    return msgs.map((e) => ChatHistoryMessage.fromJson((e as Map).cast<String, dynamic>())).toList();
  }

  Future<void> deleteConversation(String id) async {
    await _client.sendJson('/api/conversations/$id', 'DELETE', {});
  }

  Future<List<MemoryEntry>> memories() async {
    final list = await _client.getList('/api/memory');
    return list.map((e) => MemoryEntry.fromJson((e as Map).cast<String, dynamic>())).toList();
  }

  Future<void> deleteMemory(String key) async {
    await _client.sendJson('/api/memory/$key', 'DELETE', {});
  }

  Future<List<ProactiveInsight>> insights() async {
    final list = await _client.getList('/api/insights');
    return list.map((e) => ProactiveInsight.fromJson((e as Map).cast<String, dynamic>())).toList();
  }

  Future<List<ProactiveInsight>> refreshInsights() async {
    final data = await _client.sendJson('/api/insights/refresh', 'POST', {});
    final list = (data is List ? data : (data['_list'] as List? ?? []));
    return list.map((e) => ProactiveInsight.fromJson((e as Map).cast<String, dynamic>())).toList();
  }

  Future<void> dismissInsight(String id) async {
    await _client.sendJson('/api/insights/$id/dismiss', 'PATCH', {});
  }

  Future<List<FamilyMember>> familyMembers({String? parentToken}) async {
    final list = await _client.getList('/api/family', tokenOverride: parentToken);
    return list.map((e) => FamilyMember.fromJson((e as Map).cast<String, dynamic>())).toList();
  }

  Future<List<FamilyOverviewMember>> familyOverview({String? parentToken}) async {
    final data = await _client.getJson('/api/family/overview', tokenOverride: parentToken);
    final members = (data['members'] as List?) ?? [];
    return members.map((e) => FamilyOverviewMember.fromJson((e as Map).cast<String, dynamic>())).toList();
  }

  Future<FamilyMember> createChild({required String name, required String birthDate, required String financeLevel, String? parentToken}) async {
    final data = await _client.sendJson('/api/family/children', 'POST', {'name': name, 'birth_date': birthDate, 'finance_level': financeLevel}, tokenOverride: parentToken);
    return FamilyMember.fromJson(data);
  }

  Future<FamilyMember> updateChild(String id, Map<String, dynamic> body, {String? parentToken}) async {
    final data = await _client.sendJson('/api/family/children/$id', 'PATCH', body, tokenOverride: parentToken);
    return FamilyMember.fromJson(data);
  }

  Future<void> deleteChild(String id, {String? parentToken}) async {
    await _client.sendJson('/api/family/children/$id', 'DELETE', {}, tokenOverride: parentToken);
  }

  Future<TokenResponse> switchProfile(String childId, {String? parentToken}) async {
    final data = await _client.sendJson('/api/family/switch/$childId', 'POST', {}, tokenOverride: parentToken);
    return TokenResponse.fromJson(data);
  }

  Future<List<int>> exportZip({String? tokenOverride}) => _client.downloadBytes('/api/exports/all.zip', tokenOverride: tokenOverride);

  Future<List<int>> downloadReport(String reportId) => _client.downloadBytes('/api/reports/$reportId/download');

  Future<int> materializeRecurring() async {
    final data = await _client.sendJson('/api/recurring/materialize', 'POST', {});
    final created = data['created'];
    if (created is int) return created;
    return int.tryParse(created?.toString() ?? '') ?? 0;
  }

  Future<String> transcribeAudio(File file) => _client.transcribeAudio(file);

  Future<List<int>> synthesizeSpeech(String text) => _client.ttsBytes(text);

  Future<Map<String, dynamic>> voiceSession() async {
    final res = await _client.sendJson('/api/voice/session', 'POST', {});
    return (res as Map).cast<String, dynamic>();
  }

  Stream<dynamic> streamChat(Map<String, dynamic> payload) {
    return _client.streamChat(payload);
  }
}
