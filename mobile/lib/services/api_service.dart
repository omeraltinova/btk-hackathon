import 'dart:typed_data';

import '../core/api/api_client.dart';
import '../models/auth.dart';
import '../models/category.dart' as models;
import '../models/chat.dart';
import '../models/family.dart';
import '../models/goal.dart';
import '../models/insight.dart';
import '../models/subscription.dart';
import '../models/transaction.dart';

/// Typed facade over every backend endpoint used by the mobile app.
class ApiService {
  ApiService(this.api, this.parentApi);

  /// Client bound to the effective (possibly child) profile token.
  final ApiClient api;

  /// Client bound to the signed-in parent/individual token. Used for account
  /// and family management, matching the web `useActiveProfile:false` calls.
  final ApiClient parentApi;

  // ---------------- Auth ----------------

  Future<List<DemoAccount>> demoAccounts() async {
    final data = await api.get('/api/auth/demo-accounts', auth: false);
    return (data as List)
        .map((e) => DemoAccount.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<TokenResponse> login(String email, String password) async {
    final data = await api.post(
      '/api/auth/login',
      body: {'email': email, 'password': password},
      auth: false,
    );
    return TokenResponse.fromJson(data as Map<String, dynamic>);
  }

  Future<TokenResponse> register({
    required String name,
    required String email,
    required String password,
    required String role,
    String? birthDate,
  }) async {
    final data = await api.post(
      '/api/auth/register',
      body: {
        'name': name,
        'email': email,
        'password': password,
        'role': role,
        'birth_date': ?birthDate,
      },
      auth: false,
    );
    return TokenResponse.fromJson(data as Map<String, dynamic>);
  }

  Future<AuthUser> me() async {
    final data = await parentApi.get('/api/auth/me');
    return AuthUser.fromJson(data as Map<String, dynamic>);
  }

  Future<AuthUser> updateMe(AccountUpdateInput input) async {
    final data = await parentApi.patch('/api/auth/me', body: input.toJson());
    return AuthUser.fromJson(data as Map<String, dynamic>);
  }

  Future<void> deleteMe(String currentPassword) async {
    await parentApi.delete(
      '/api/auth/me',
      body: {'current_password': currentPassword},
    );
  }

  // ---------------- Categories ----------------

  Future<List<models.Category>> categories() async {
    final data = await api.get('/api/categories');
    return (data as List)
        .map((e) => models.Category.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<models.Category> createCategory({
    required String name,
    String? icon,
    String? budgetMonthly,
  }) async {
    final data = await api.post(
      '/api/categories',
      body: {'name': name, 'icon': ?icon, 'budget_monthly': ?budgetMonthly},
    );
    return models.Category.fromJson(data as Map<String, dynamic>);
  }

  Future<models.Category> createEnvelope({
    required String name,
    required String budgetMonthly,
  }) async {
    final data = await api.post(
      '/api/categories/envelopes',
      body: {'name': name, 'budget_monthly': budgetMonthly},
    );
    return models.Category.fromJson(data as Map<String, dynamic>);
  }

  Future<models.Category> updateEnvelope({
    required String slug,
    required String budgetMonthly,
  }) async {
    final data = await api.patch(
      '/api/categories/envelopes/$slug',
      body: {'budget_monthly': budgetMonthly},
    );
    return models.Category.fromJson(data as Map<String, dynamic>);
  }

  Future<void> deleteEnvelope(String slug) async {
    await api.delete('/api/categories/envelopes/$slug');
  }

  // ---------------- Transactions ----------------

  Future<List<Transaction>> transactions({
    int limit = 100,
    int offset = 0,
  }) async {
    final data = await api.get(
      '/api/transactions',
      query: {'limit': limit, 'offset': offset},
    );
    return (data as List)
        .map((e) => Transaction.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<Transaction> createTransaction(TransactionCreateInput input) async {
    final data = await api.post('/api/transactions', body: input.toJson());
    return Transaction.fromJson(data as Map<String, dynamic>);
  }

  Future<Transaction> updateTransaction(
    String id,
    TransactionUpdateInput input,
  ) async {
    final data = await api.patch('/api/transactions/$id', body: input.toJson());
    return Transaction.fromJson(data as Map<String, dynamic>);
  }

  Future<void> deleteTransaction(String id) async {
    await api.delete('/api/transactions/$id');
  }

  Future<TransactionSummary> summary() async {
    final data = await api.get('/api/transactions/summary');
    return TransactionSummary.fromJson(data as Map<String, dynamic>);
  }

  /// Materializes due recurring rows. Failure is non-fatal for the caller.
  Future<int> materializeRecurring() async {
    final data = await api.post('/api/recurring/materialize');
    if (data is Map) return (data['created'] as num?)?.toInt() ?? 0;
    return 0;
  }

  // ---------------- Subscriptions ----------------

  Future<List<Subscription>> subscriptions() async {
    final data = await api.get('/api/subscriptions');
    return (data as List)
        .map((e) => Subscription.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<Subscription> createSubscription(SubscriptionCreateInput input) async {
    final data = await api.post('/api/subscriptions', body: input.toJson());
    return Subscription.fromJson(data as Map<String, dynamic>);
  }

  Future<Subscription> updateSubscription(
    String id,
    Map<String, dynamic> body,
  ) async {
    final data = await api.patch('/api/subscriptions/$id', body: body);
    return Subscription.fromJson(data as Map<String, dynamic>);
  }

  Future<void> deleteSubscription(String id) async {
    await api.delete('/api/subscriptions/$id');
  }

  // ---------------- Receipts ----------------

  Future<ReceiptCandidate> uploadReceipt({
    required Uint8List bytes,
    required String filename,
    required String contentType,
  }) async {
    final data = await api.uploadFile(
      '/api/receipts/upload',
      field: 'file',
      bytes: bytes,
      filename: filename,
      contentType: contentType,
    );
    return ReceiptCandidate.fromJson(data as Map<String, dynamic>);
  }

  // ---------------- Saving goals ----------------

  Future<List<SavingGoal>> goals({String? status}) async {
    final data = await api.get(
      '/api/saving-goals',
      query: status == null ? null : {'status': status},
    );
    return (data as List)
        .map((e) => SavingGoal.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<SavingGoal> createGoal(SavingGoalCreateInput input) async {
    final data = await api.post('/api/saving-goals', body: input.toJson());
    return SavingGoal.fromJson(data as Map<String, dynamic>);
  }

  Future<SavingGoalProgress> goalProgress(String id) async {
    final data = await api.get('/api/saving-goals/$id/progress');
    return SavingGoalProgress.fromJson(data as Map<String, dynamic>);
  }

  Future<SavingGoal> updateGoal(String id, SavingGoalUpdateInput input) async {
    final data = await api.patch('/api/saving-goals/$id', body: input.toJson());
    return SavingGoal.fromJson(data as Map<String, dynamic>);
  }

  Future<void> deleteGoal(String id) async {
    await api.delete('/api/saving-goals/$id');
  }

  // ---------------- Chat ----------------

  Stream<ChatStreamEvent> streamChat(Map<String, dynamic> body) {
    return api
        .streamPost('/api/chat/stream', body)
        .map(ChatStreamEvent.fromJson)
        .where((event) => event != null)
        .cast<ChatStreamEvent>();
  }

  Future<List<ConversationListItem>> conversations({int limit = 50}) async {
    final data = await api.get('/api/conversations', query: {'limit': limit});
    return (data as List)
        .map((e) => ConversationListItem.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<ConversationMessages> conversationMessages(String id) async {
    final data = await api.get('/api/conversations/$id/messages');
    return ConversationMessages.fromJson(data as Map<String, dynamic>);
  }

  Future<void> deleteConversation(String id) async {
    await api.delete('/api/conversations/$id');
  }

  // ---------------- Memory ----------------

  Future<List<MemoryEntry>> memory() async {
    final data = await api.get('/api/memory');
    return (data as List)
        .map((e) => MemoryEntry.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<void> deleteMemory(String key) async {
    await api.delete('/api/memory/${Uri.encodeComponent(key)}');
  }

  // ---------------- Insights ----------------

  Future<List<ProactiveInsight>> insights() async {
    final data = await api.get('/api/insights');
    return (data as List)
        .map((e) => ProactiveInsight.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<List<ProactiveInsight>> refreshInsights() async {
    final data = await api.post('/api/insights/refresh');
    return (data as List)
        .map((e) => ProactiveInsight.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<ProactiveInsight> dismissInsight(String id) async {
    final data = await api.patch('/api/insights/$id/dismiss');
    return ProactiveInsight.fromJson(data as Map<String, dynamic>);
  }

  // ---------------- Family ----------------

  Future<List<FamilyMember>> family() async {
    final data = await parentApi.get('/api/family');
    return (data as List)
        .map((e) => FamilyMember.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<FamilyOverview> familyOverview() async {
    final data = await parentApi.get('/api/family/overview');
    return FamilyOverview.fromJson(data as Map<String, dynamic>);
  }

  Future<FamilyMember> createChild(ChildCreateInput input) async {
    final data = await parentApi.post(
      '/api/family/children',
      body: input.toJson(),
    );
    return FamilyMember.fromJson(data as Map<String, dynamic>);
  }

  Future<FamilyMember> updateChild(String id, Map<String, dynamic> body) async {
    final data = await parentApi.patch('/api/family/children/$id', body: body);
    return FamilyMember.fromJson(data as Map<String, dynamic>);
  }

  Future<void> deleteChild(String id) async {
    await parentApi.delete('/api/family/children/$id');
  }

  Future<TokenResponse> switchChild(String id) async {
    final data = await parentApi.post('/api/family/switch/$id');
    return TokenResponse.fromJson(data as Map<String, dynamic>);
  }

  // ---------------- Exports / reports ----------------

  Future<Uint8List> exportZip() => api.download('/api/exports/all.zip');

  Future<Uint8List> downloadReport(String reportId) =>
      api.download('/api/reports/$reportId/download');

  // ---------------- STT / TTS / voice ----------------

  Future<String> transcribe({
    required Uint8List bytes,
    required String filename,
    required String contentType,
  }) async {
    final data = await api.uploadFile(
      '/api/stt',
      field: 'audio',
      bytes: bytes,
      filename: filename,
      contentType: contentType,
    );
    if (data is Map) return (data['text'] ?? '').toString();
    return '';
  }

  Future<Uint8List> synthesize(String text) =>
      api.postDownload('/api/tts', body: {'text': text});

  Future<VoiceSession> voiceSession() async {
    final data = await api.post('/api/voice/session');
    return VoiceSession.fromJson(data as Map<String, dynamic>);
  }
}
