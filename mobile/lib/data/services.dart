/// Typed service layer over the API client — one place per resource,
/// mirroring the endpoints the web client calls.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client.dart';
import 'models.dart';
import 'session.dart';

class TransactionService {
  final ApiClient api;
  TransactionService(this.api);

  Future<List<Transaction>> list({int? limit}) async {
    final data = await api.get<List<dynamic>>(
      limit == null ? '/api/transactions' : '/api/transactions?limit=$limit',
    );
    return data
        .map((e) => Transaction.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<TransactionSummary> summary() async {
    final data = await api.get<Map<String, dynamic>>(
      '/api/transactions/summary',
    );
    return TransactionSummary.fromJson(data);
  }

  Future<Transaction> create(Map<String, dynamic> payload) async {
    final data = await api.post<Map<String, dynamic>>(
      '/api/transactions',
      body: payload,
    );
    return Transaction.fromJson(data);
  }

  Future<Transaction> update(String id, Map<String, dynamic> payload) async {
    final data = await api.patch<Map<String, dynamic>>(
      '/api/transactions/$id',
      body: payload,
    );
    return Transaction.fromJson(data);
  }

  Future<void> delete(String id) => api.delete('/api/transactions/$id');
}

class CategoryService {
  final ApiClient api;
  CategoryService(this.api);

  Future<List<Category>> list() async {
    final data = await api.get<List<dynamic>>('/api/categories');
    return data
        .map((e) => Category.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Category> create(String name) async {
    final data = await api.post<Map<String, dynamic>>(
      '/api/categories',
      body: {'name': name},
    );
    return Category.fromJson(data);
  }

  Future<Category> createEnvelope(String name, String budgetMonthly) async {
    final data = await api.post<Map<String, dynamic>>(
      '/api/categories/envelopes',
      body: {'name': name, 'budget_monthly': budgetMonthly},
    );
    return Category.fromJson(data);
  }

  Future<void> updateEnvelope(String slug, String budgetMonthly) => api.patch(
    '/api/categories/envelopes/$slug',
    body: {'budget_monthly': budgetMonthly},
  );

  Future<void> deleteEnvelope(String slug) =>
      api.delete('/api/categories/envelopes/$slug');
}

class SubscriptionService {
  final ApiClient api;
  SubscriptionService(this.api);

  Future<List<Subscription>> list() async {
    final data = await api.get<List<dynamic>>('/api/subscriptions');
    return data
        .map((e) => Subscription.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Subscription> create(Map<String, dynamic> payload) async {
    final data = await api.post<Map<String, dynamic>>(
      '/api/subscriptions',
      body: payload,
    );
    return Subscription.fromJson(data);
  }

  Future<Subscription> update(String id, Map<String, dynamic> payload) async {
    final data = await api.patch<Map<String, dynamic>>(
      '/api/subscriptions/$id',
      body: payload,
    );
    return Subscription.fromJson(data);
  }

  Future<void> delete(String id) => api.delete('/api/subscriptions/$id');
}

class SavingGoalService {
  final ApiClient api;
  SavingGoalService(this.api);

  Future<List<SavingGoal>> list({String? status}) async {
    final data = await api.get<List<dynamic>>(
      status == null ? '/api/saving-goals' : '/api/saving-goals?status=$status',
    );
    return data
        .map((e) => SavingGoal.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<SavingGoal> create(Map<String, dynamic> payload) async {
    final data = await api.post<Map<String, dynamic>>(
      '/api/saving-goals',
      body: payload,
    );
    return SavingGoal.fromJson(data);
  }

  Future<SavingGoalProgress> progress(String id) async {
    final data = await api.get<Map<String, dynamic>>(
      '/api/saving-goals/$id/progress',
    );
    return SavingGoalProgress.fromJson(data);
  }

  Future<SavingGoal> update(String id, Map<String, dynamic> payload) async {
    final data = await api.patch<Map<String, dynamic>>(
      '/api/saving-goals/$id',
      body: payload,
    );
    return SavingGoal.fromJson(data);
  }

  Future<void> delete(String id) => api.delete('/api/saving-goals/$id');
}

class InsightService {
  final ApiClient api;
  InsightService(this.api);

  Future<List<ProactiveInsight>> list() async {
    final data = await api.get<List<dynamic>>('/api/insights');
    return data
        .map((e) => ProactiveInsight.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<ProactiveInsight>> refresh() async {
    final data = await api.post<List<dynamic>>('/api/insights/refresh');
    return data
        .map((e) => ProactiveInsight.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ProactiveInsight> dismiss(String id) async {
    final data = await api.patch<Map<String, dynamic>>(
      '/api/insights/$id/dismiss',
    );
    return ProactiveInsight.fromJson(data);
  }
}

class FamilyService {
  final ApiClient api;
  final SessionController session;
  FamilyService(this.api, this.session);

  ApiClient get _parentApi =>
      ApiClient(session, tokenOverride: session.parentToken);

  /// Family endpoints always use the parent token, even when an active child
  /// profile is set (web parity: `useActiveProfile: false`).
  Future<List<FamilyMember>> members() async {
    {
      final api = _parentApi;
      final data = await api.get<List<dynamic>>('/api/family');
      return data
          .map((e) => FamilyMember.fromJson(e as Map<String, dynamic>))
          .toList();
    }
  }

  Future<FamilyOverview> overview() async {
    {
      final api = _parentApi;
      final data = await api.get<Map<String, dynamic>>('/api/family/overview');
      return FamilyOverview.fromJson(data);
    }
  }

  Future<FamilyMember> createChild({
    required String name,
    required String birthDate,
    required String financeLevel,
  }) async {
    {
      final api = _parentApi;
      final data = await api.post<Map<String, dynamic>>(
        '/api/family/children',
        body: {
          'name': name,
          'birth_date': birthDate,
          'finance_level': financeLevel,
        },
      );
      return FamilyMember.fromJson(data);
    }
  }

  Future<FamilyMember> updateChild(
    String childId,
    Map<String, dynamic> payload,
  ) async {
    {
      final api = _parentApi;
      final data = await api.patch<Map<String, dynamic>>(
        '/api/family/children/$childId',
        body: payload,
      );
      return FamilyMember.fromJson(data);
    }
  }

  Future<void> deleteChild(String childId) async {
    {
      final api = _parentApi;
      await api.delete('/api/family/children/$childId');
    }
  }
}

class ReceiptService {
  final ApiClient api;
  ReceiptService(this.api);

  Future<ReceiptCandidate> upload(
    Uint8List bytes,
    String filename,
    String contentType,
  ) async {
    final data = await api.uploadMultipart(
      '/api/receipts/upload',
      field: 'file',
      bytes: bytes,
      filename: filename,
      contentType: contentType,
    );
    return ReceiptCandidate.fromJson(data);
  }
}

class ConversationService {
  final ApiClient api;
  ConversationService(this.api);

  Future<List<ConversationListItem>> list({int? limit}) async {
    final data = await api.get<List<dynamic>>(
      limit == null ? '/api/conversations' : '/api/conversations?limit=$limit',
    );
    return data
        .map((e) => ConversationListItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ConversationMessages> messages(String id) async {
    final data = await api.get<Map<String, dynamic>>(
      '/api/conversations/$id/messages',
    );
    return ConversationMessages.fromJson(data);
  }

  Future<void> delete(String id) => api.delete('/api/conversations/$id');
}

class MemoryService {
  final ApiClient api;
  MemoryService(this.api);

  Future<List<MemoryEntry>> list() async {
    final data = await api.get<List<dynamic>>('/api/memory');
    return data
        .map((e) => MemoryEntry.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> delete(String key) =>
      api.delete('/api/memory/${Uri.encodeComponent(key)}');
}

class VoiceService {
  final ApiClient api;
  VoiceService(this.api);

  Future<SttResponse> transcribe(
    Uint8List bytes,
    String filename,
    String contentType,
  ) async {
    final data = await api.uploadMultipart(
      '/api/stt',
      field: 'audio',
      bytes: bytes,
      filename: filename,
      contentType: contentType,
    );
    return SttResponse.fromJson(data);
  }

  /// POST /api/tts — returns raw audio bytes (WAV).
  Future<Uint8List> synthesize(String text) async {
    return api.getBytesWithBody('/api/tts', body: {'text': text});
  }

  Future<VoiceSessionResponse> session() async {
    final data = await api.post<Map<String, dynamic>>('/api/voice/session');
    return VoiceSessionResponse.fromJson(data);
  }
}

class ExportService {
  final ApiClient api;
  ExportService(this.api);

  Future<Uint8List> downloadAllZip() => api.getBytes('/api/exports/all.zip');

  Future<Uint8List> downloadReport(String downloadUrl) {
    final uri = Uri.tryParse(downloadUrl);
    if (uri == null ||
        uri.hasScheme ||
        uri.hasAuthority ||
        uri.hasQuery ||
        uri.hasFragment ||
        !RegExp(r'^/api/reports/[A-Za-z0-9-]+/download$').hasMatch(uri.path)) {
      throw ApiException(400, 'Rapor bağlantısı geçersiz.');
    }
    return api.getBytes(downloadUrl);
  }
}

class RecurringService {
  final ApiClient api;
  RecurringService(this.api);

  /// Materializes due recurring records; errors are non-fatal (web parity).
  Future<void> materialize() async {
    try {
      await api.post<Map<String, dynamic>>('/api/recurring/materialize');
    } catch (_) {
      // fire-and-forget
    }
  }
}

// Providers.
final transactionServiceProvider = Provider<TransactionService>(
  (ref) => TransactionService(ref.watch(apiClientProvider)),
);
final categoryServiceProvider = Provider<CategoryService>(
  (ref) => CategoryService(ref.watch(apiClientProvider)),
);
final subscriptionServiceProvider = Provider<SubscriptionService>(
  (ref) => SubscriptionService(ref.watch(apiClientProvider)),
);
final savingGoalServiceProvider = Provider<SavingGoalService>(
  (ref) => SavingGoalService(ref.watch(apiClientProvider)),
);
final insightServiceProvider = Provider<InsightService>(
  (ref) => InsightService(ref.watch(apiClientProvider)),
);
final familyServiceProvider = Provider<FamilyService>(
  (ref) => FamilyService(
    ref.watch(apiClientProvider),
    ref.watch(sessionProvider.notifier),
  ),
);
final receiptServiceProvider = Provider<ReceiptService>(
  (ref) => ReceiptService(ref.watch(apiClientProvider)),
);
final conversationServiceProvider = Provider<ConversationService>(
  (ref) => ConversationService(ref.watch(apiClientProvider)),
);
final memoryServiceProvider = Provider<MemoryService>(
  (ref) => MemoryService(ref.watch(apiClientProvider)),
);
final voiceServiceProvider = Provider<VoiceService>(
  (ref) => VoiceService(ref.watch(apiClientProvider)),
);
final exportServiceProvider = Provider<ExportService>(
  (ref) => ExportService(ref.watch(apiClientProvider)),
);
final recurringServiceProvider = Provider<RecurringService>(
  (ref) => RecurringService(ref.watch(apiClientProvider)),
);

/// Base64 helper for chat receipt attachments.
String base64EncodeBytes(Uint8List bytes) => base64Encode(bytes);
