import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../api_client.dart';
import '../models/chat_events.dart';
import '../models/domain.dart';
import '../models/transaction.dart';

/// Receipt endpoints (`/api/receipts*`).
class ReceiptRepository {
  ReceiptRepository(this._client);

  final ApiClient _client;

  /// Upload a receipt image; the backend runs Vision OCR and returns a
  /// candidate the user confirms before it becomes a transaction.
  Future<ReceiptCandidate> upload(Uint8List bytes, String filename, String contentType) async {
    final dynamic data = await _client.upload('/api/receipts/upload', bytes, filename, contentType);
    return ReceiptCandidate.fromJson(data as Map<String, dynamic>);
  }

  /// Confirm the candidate → creates the transaction.
  Future<void> materialize(ReceiptCandidate candidate, {String? categoryId}) async {
    await _client.post('/api/receipts/materialize', body: {
      'merchant': candidate.merchant,
      'amount': candidate.amount,
      'occurred_at': candidate.occurredAt,
      'category_id': categoryId ?? candidate.categoryId,
      'description': candidate.description,
      'receipt_image_url': candidate.receiptImageUrl,
      'raw_ocr_data': candidate.rawOcrData,
    });
  }
}

/// Saving goal endpoints (`/api/saving-goals*`).
class SavingGoalRepository {
  SavingGoalRepository(this._client);

  final ApiClient _client;

  Future<List<SavingGoal>> list() async {
    final dynamic data = await _client.get('/api/saving-goals');
    return (data as List<dynamic>)
        .map((e) => SavingGoal.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<SavingGoal> create(Map<String, dynamic> body) async {
    final dynamic data = await _client.post('/api/saving-goals', body: body);
    return SavingGoal.fromJson(data as Map<String, dynamic>);
  }

  Future<SavingGoalProgress> progress(String goalId) async {
    final dynamic data = await _client.get('/api/saving-goals/$goalId/progress');
    return SavingGoalProgress.fromJson(data as Map<String, dynamic>);
  }

  Future<SavingGoal> update(String goalId, Map<String, dynamic> body) async {
    final dynamic data = await _client.patch('/api/saving-goals/$goalId', body: body);
    return SavingGoal.fromJson(data as Map<String, dynamic>);
  }

  Future<void> delete(String goalId) => _client.delete('/api/saving-goals/$goalId');
}

/// Insight endpoints (`/api/insights*`).
class InsightRepository {
  InsightRepository(this._client);

  final ApiClient _client;

  Future<List<ProactiveInsight>> list() async {
    final dynamic data = await _client.get('/api/insights');
    return (data as List<dynamic>)
        .map((e) => ProactiveInsight.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<ProactiveInsight>> refresh() async {
    final dynamic data = await _client.post('/api/insights/refresh');
    return (data as List<dynamic>)
        .map((e) => ProactiveInsight.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ProactiveInsight> dismiss(String insightId) async {
    final dynamic data = await _client.patch('/api/insights/$insightId/dismiss');
    return ProactiveInsight.fromJson(data as Map<String, dynamic>);
  }
}

/// Family endpoints (`/api/family*`).
class FamilyRepository {
  FamilyRepository(this._client);

  final ApiClient _client;

  Future<List<FamilyMemberFinance>> members() async {
    final dynamic data = await _client.get('/api/family');
    return (data as List<dynamic>)
        .map((e) => FamilyMemberFinance.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<FamilyOverview> overview() async {
    final dynamic data = await _client.get('/api/family/overview');
    return FamilyOverview.fromJson(data as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> createChild(Map<String, dynamic> body) async {
    return (await _client.post('/api/family/children', body: body)) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateChild(String childId, Map<String, dynamic> body) async {
    return (await _client.patch('/api/family/children/$childId', body: body))
        as Map<String, dynamic>;
  }

  Future<void> deleteChild(String childId) => _client.delete('/api/family/children/$childId');

  /// Switch the active profile to a child; returns a fresh token for it.
  Future<Map<String, dynamic>> switchToChild(String childId) async {
    return (await _client.post('/api/family/switch/$childId')) as Map<String, dynamic>;
  }
}

/// Memory endpoints (`/api/memory*`).
class MemoryRepository {
  MemoryRepository(this._client);

  final ApiClient _client;

  Future<List<MemoryEntry>> list() async {
    final dynamic data = await _client.get('/api/memory');
    return (data as List<dynamic>)
        .map((e) => MemoryEntry.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> delete(String key) => _client.delete('/api/memory/$key');
}

/// Conversation history endpoints (`/api/conversations*`).
class ConversationRepository {
  ConversationRepository(this._client);

  final ApiClient _client;

  Future<List<ConversationListItem>> list() async {
    final dynamic data = await _client.get('/api/conversations');
    return (data as List<dynamic>)
        .map((e) => ConversationListItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ConversationMessages> messages(String conversationId) async {
    final dynamic data = await _client.get('/api/conversations/$conversationId/messages');
    return ConversationMessages.fromJson(data as Map<String, dynamic>);
  }

  Future<void> delete(String conversationId) =>
      _client.delete('/api/conversations/$conversationId');
}

/// Chat streaming (`/api/chat/stream`) — thin wrapper over the SSE client.
class ChatRepository {
  ChatRepository(this._client);

  final ApiClient _client;

  Stream<ChatStreamEvent> stream({
    required String message,
    String? conversationId,
    String? receiptImageBase64,
    String? receiptFilename,
    String? receiptContentType,
    String? approvalId,
    String? approvalDecision,
  }) {
    return _client.streamChatSse('/api/chat/stream', {
      'message': message,
      'conversation_id': conversationId,
      'receipt_image_base64': receiptImageBase64,
      'receipt_filename': receiptFilename,
      'receipt_content_type': receiptContentType,
      'approval_id': approvalId,
      'approval_decision': approvalDecision,
    }..removeWhere((_, v) => v == null));
  }
}

/// Reports + exports + speech endpoints.
class MediaRepository {
  MediaRepository(this._client);

  final ApiClient _client;

  /// Download a generated DOCX report by id.
  Future<Uint8List> downloadReport(String reportId) async {
    final http.Response response = await _client.download('/api/reports/$reportId/download');
    return response.bodyBytes;
  }

  /// Download the full data export ZIP.
  Future<Uint8List> downloadExportZip() async {
    final http.Response response = await _client.download('/api/exports/all.zip');
    return response.bodyBytes;
  }

  /// Provider-backed text-to-speech; returns audio bytes (WAV).
  Future<Uint8List> tts(String text) => _client.postBytes('/api/tts', body: {'text': text});

  /// Provider-backed speech-to-text; returns transcript text.
  Future<String> stt(Uint8List audioBytes, String filename, String contentType) async {
    final dynamic data = await _client.upload(
      '/api/stt',
      audioBytes,
      filename,
      contentType,
      field: 'audio',
    );
    if (data is Map<String, dynamic>) {
      return (data['text'] as String?) ?? '';
    }
    return '';
  }
}
