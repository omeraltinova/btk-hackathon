import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/api/api_client.dart';
import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/models/chat_models.dart';
import 'package:cuzdan_kocu/core/models/json_readers.dart';

/// Chat archive endpoints. Every call goes through [ApiClient], which attaches
/// the active profile token, so the backend scopes the rows to that profile.
class ChatHistoryRepository {
  const ChatHistoryRepository(this._api);

  final ApiClient _api;

  /// `GET /api/conversations`, newest activity first (server order).
  Future<List<ConversationListItem>> listConversations() async {
    final raw = await _api.getJson('/api/conversations');
    if (raw is! List<dynamic>) return const <ConversationListItem>[];
    return raw.whereType<JsonMap>().map(ConversationListItem.fromJson).toList(growable: false);
  }

  /// `GET /api/conversations/{id}/messages`.
  Future<ConversationMessages> fetchMessages(String conversationId) async {
    final raw = await _api.getJson(
      '/api/conversations/${Uri.encodeComponent(conversationId)}/messages',
    );
    return ConversationMessages.fromJson(raw is JsonMap ? raw : const <String, dynamic>{});
  }

  /// `DELETE /api/conversations/{id}` answers 204 on success.
  Future<void> deleteConversation(String conversationId) async {
    await _api.deleteJson('/api/conversations/${Uri.encodeComponent(conversationId)}');
  }
}

final chatHistoryRepositoryProvider = Provider<ChatHistoryRepository>(
  (ref) => ChatHistoryRepository(ref.watch(apiClientProvider)),
);

/// The Turkish message for a failed archive call. Unexpected failures show [fallback].
String historyErrorMessage(Object? error, String fallback) =>
    error is ApiException ? error.message : fallback;
