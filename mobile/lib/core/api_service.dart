import 'dart:convert';

import 'package:flutter/foundation.dart' hide Category;

import 'api_client.dart';
import 'models.dart';

/// Endpoint wrappers over [ApiClient], one method per backend route.
class ApiService {
  ApiService(this._api);

  final ApiClient _api;

  // --- Auth ---------------------------------------------------------------

  Future<TokenResponse> register(Map<String, dynamic> body) async {
    final json = await _api.sendJson('POST', '/api/auth/register', body: body);
    return TokenResponse.fromJson(json as Map<String, dynamic>);
  }

  Future<TokenResponse> login(String email, String password) async {
    final json = await _api.sendJson('POST', '/api/auth/login', body: {
      'email': email,
      'password': password,
    });
    return TokenResponse.fromJson(json as Map<String, dynamic>);
  }

  Future<List<DemoAccount>> demoAccounts() async {
    final json = await _api.getJson('/api/auth/demo-accounts');
    return ((json as List?) ?? [])
        .map((e) => DemoAccount.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<AuthUser> me() async {
    final json = await _api.getJson('/api/auth/me');
    return AuthUser.fromJson(json as Map<String, dynamic>);
  }

  Future<AuthUser> updateMe(Map<String, dynamic> body) async {
    final json = await _api.sendJson('PATCH', '/api/auth/me', body: body);
    return AuthUser.fromJson(json as Map<String, dynamic>);
  }

  Future<void> deleteMe(String currentPassword) async {
    await _api.sendJson('DELETE', '/api/auth/me', body: {
      'current_password': currentPassword,
    });
  }

  // --- Transactions --------------------------------------------------------

  Future<List<Transaction>> transactions({int limit = 50, int offset = 0}) async {
    final json = await _api.getJson('/api/transactions', query: {
      'limit': '$limit',
      'offset': '$offset',
    });
    return ((json as List?) ?? [])
        .map((e) => Transaction.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Transaction> createTransaction(Map<String, dynamic> body) async {
    final json =
        await _api.sendJson('POST', '/api/transactions', body: body);
    return Transaction.fromJson(json as Map<String, dynamic>);
  }

  Future<TransactionSummary> summary() async {
    final json = await _api.getJson('/api/transactions/summary');
    return TransactionSummary.fromJson(json as Map<String, dynamic>);
  }

  Future<Transaction> updateTransaction(String id, Map<String, dynamic> body) async {
    final json =
        await _api.sendJson('PATCH', '/api/transactions/$id', body: body);
    return Transaction.fromJson(json as Map<String, dynamic>);
  }

  Future<void> deleteTransaction(String id) async {
    await _api.sendJson('DELETE', '/api/transactions/$id');
  }

  // --- Categories ----------------------------------------------------------

  Future<List<Category>> categories() async {
    final json = await _api.getJson('/api/categories');
    return ((json as List?) ?? [])
        .map((e) => Category.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Category> createCategory(String name) async {
    final json = await _api.sendJson('POST', '/api/categories', body: {
      'name': name,
    });
    return Category.fromJson(json as Map<String, dynamic>);
  }

  Future<Category> createEnvelope(String name, String budgetMonthly) async {
    final json =
        await _api.sendJson('POST', '/api/categories/envelopes', body: {
      'name': name,
      'budget_monthly': budgetMonthly,
    });
    return Category.fromJson(json as Map<String, dynamic>);
  }

  Future<Category> updateEnvelope(String slug, String budgetMonthly) async {
    final json = await _api
        .sendJson('PATCH', '/api/categories/envelopes/$slug', body: {
      'budget_monthly': budgetMonthly,
    });
    return Category.fromJson(json as Map<String, dynamic>);
  }

  Future<void> deleteEnvelope(String slug) async {
    await _api.sendJson('DELETE', '/api/categories/envelopes/$slug');
  }

  // --- Subscriptions -------------------------------------------------------

  Future<List<Subscription>> subscriptions() async {
    final json = await _api.getJson('/api/subscriptions');
    return ((json as List?) ?? [])
        .map((e) => Subscription.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Subscription> createSubscription(Map<String, dynamic> body) async {
    final json =
        await _api.sendJson('POST', '/api/subscriptions', body: body);
    return Subscription.fromJson(json as Map<String, dynamic>);
  }

  Future<Subscription> updateSubscription(
      String id, Map<String, dynamic> body) async {
    final json =
        await _api.sendJson('PATCH', '/api/subscriptions/$id', body: body);
    return Subscription.fromJson(json as Map<String, dynamic>);
  }

  Future<void> deleteSubscription(String id) async {
    await _api.sendJson('DELETE', '/api/subscriptions/$id');
  }

  // --- Receipts -------------------------------------------------------------

  Future<ReceiptCandidate> uploadReceipt({
    required String filePath,
    required String filename,
    String? contentType,
  }) async {
    final json = await _api.uploadFile(
      path: '/api/receipts/upload',
      field: 'file',
      filePath: filePath,
      filename: filename,
      contentType: contentType,
    );
    return ReceiptCandidate.fromJson(json);
  }

  // --- Saving goals ----------------------------------------------------------

  Future<List<SavingGoal>> savingGoals({String? status}) async {
    final json = await _api.getJson('/api/saving-goals',
        query: status == null ? null : {'status': status});
    return ((json as List?) ?? [])
        .map((e) => SavingGoal.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<SavingGoal> createSavingGoal(Map<String, dynamic> body) async {
    final json =
        await _api.sendJson('POST', '/api/saving-goals', body: body);
    return SavingGoal.fromJson(json as Map<String, dynamic>);
  }

  Future<SavingGoalProgress> goalProgress(String id) async {
    final json = await _api.getJson('/api/saving-goals/$id/progress');
    return SavingGoalProgress.fromJson(json as Map<String, dynamic>);
  }

  Future<SavingGoal> updateSavingGoal(
      String id, Map<String, dynamic> body) async {
    final json =
        await _api.sendJson('PATCH', '/api/saving-goals/$id', body: body);
    return SavingGoal.fromJson(json as Map<String, dynamic>);
  }

  Future<void> deleteSavingGoal(String id) async {
    await _api.sendJson('DELETE', '/api/saving-goals/$id');
  }

  // --- Chat / conversations --------------------------------------------------

  Stream<ChatStreamEvent> streamChat(Map<String, dynamic> payload) =>
      _api.streamChat(payload);

  Future<List<ConversationListItem>> conversations({int limit = 50}) async {
    final json = await _api.getJson('/api/conversations', query: {
      'limit': '$limit',
    });
    return ((json as List?) ?? [])
        .map((e) => ConversationListItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<ConversationMessage>> conversationMessages(String id,
      {int limit = 200}) async {
    final json = await _api.getJson('/api/conversations/$id/messages',
        query: {'limit': '$limit'});
    final map = json as Map<String, dynamic>;
    return (((map['messages'] as List?) ?? [])
        .map((e) => ConversationMessage.fromJson(e as Map<String, dynamic>))
        .toList());
  }

  Future<void> deleteConversation(String id) async {
    await _api.sendJson('DELETE', '/api/conversations/$id');
  }

  // --- Insights ----------------------------------------------------------------

  Future<List<ProactiveInsight>> insights() async {
    final json = await _api.getJson('/api/insights');
    return ((json as List?) ?? [])
        .map((e) => ProactiveInsight.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<ProactiveInsight>> refreshInsights() async {
    final json = await _api.sendJson('POST', '/api/insights/refresh');
    return ((json as List?) ?? [])
        .map((e) => ProactiveInsight.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ProactiveInsight> dismissInsight(String id) async {
    final json = await _api.sendJson('PATCH', '/api/insights/$id/dismiss');
    return ProactiveInsight.fromJson(json as Map<String, dynamic>);
  }

  // --- Family (parent token only) ----------------------------------------------

  Future<List<FamilyMember>> family() async {
    final json = await _api.getJson('/api/family');
    return ((json as List?) ?? [])
        .map((e) => FamilyMember.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<FamilyOverview> familyOverview() async {
    final json = await _api.getJson('/api/family/overview');
    return FamilyOverview.fromJson(json as Map<String, dynamic>);
  }

  Future<FamilyMember> createChild(Map<String, dynamic> body) async {
    final json =
        await _api.sendJson('POST', '/api/family/children', body: body);
    return FamilyMember.fromJson(json as Map<String, dynamic>);
  }

  Future<FamilyMember> updateChild(String id, Map<String, dynamic> body) async {
    final json =
        await _api.sendJson('PATCH', '/api/family/children/$id', body: body);
    return FamilyMember.fromJson(json as Map<String, dynamic>);
  }

  Future<void> deleteChild(String id) async {
    await _api.sendJson('DELETE', '/api/family/children/$id');
  }

  Future<TokenResponse> switchProfile(String childId) async {
    final json = await _api.sendJson('POST', '/api/family/switch/$childId');
    return TokenResponse.fromJson(json as Map<String, dynamic>);
  }

  // --- Memory ---------------------------------------------------------------------

  Future<List<MemoryEntry>> memory() async {
    final json = await _api.getJson('/api/memory');
    return ((json as List?) ?? [])
        .map((e) => MemoryEntry.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> deleteMemory(String key) async {
    final encoded = Uri.encodeComponent(key);
    await _api.sendJson('DELETE', '/api/memory/$encoded');
  }

  // --- Exports / recurring / reports -----------------------------------------------

  Future<Uint8List> exportAll() =>
      _api.downloadBytes('/api/exports/all.zip');

  Future<int> materializeRecurring() async {
    final json = await _api.sendJson('POST', '/api/recurring/materialize');
    return ((json as Map<String, dynamic>)['created'] as num?)?.toInt() ?? 0;
  }

  Future<Uint8List> downloadReport(String reportId) =>
      _api.downloadBytes('/api/reports/$reportId/download');

  // --- Voice --------------------------------------------------------------------------

  Future<String> transcribe(String filePath, String contentType) async {
    final json = await _api.uploadFile(
      path: '/api/stt',
      field: 'audio',
      filePath: filePath,
      filename: 'ses-kaydi.m4a',
      contentType: contentType,
    );
    return (json['text'] as String?) ?? '';
  }

  Future<Uint8List> speak(String text) =>
      _api.downloadBytes('/api/tts', method: 'POST', jsonBody: {'text': text});

  Future<VoiceSession> voiceSession() async {
    final json = await _api.sendJson('POST', '/api/voice/session');
    return VoiceSession.fromJson(json as Map<String, dynamic>);
  }

  /// Builds the `Authorization` header value for direct binary URLs
  /// (concept images served by object storage may still need it).
  Map<String, String> authHeaders(String? token) => token == null
      ? const {}
      : {'Authorization': 'Bearer $token'};
}

/// JSON helpers shared by the auth store.
Map<String, dynamic> userToJson(AuthUser user) => {
      'id': user.id,
      'email': user.email,
      'name': user.name,
      'role': user.role,
      'parent_id': user.parentId,
      'family_id': user.familyId,
      'birth_date': user.birthDate,
      'age': user.age,
      'age_status': user.ageStatus,
      'finance_level': user.financeLevel,
      'is_demo': user.isDemo,
    };

String encodeUser(AuthUser user) => jsonEncode(userToJson(user));

AuthUser decodeUser(String raw) =>
    AuthUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
