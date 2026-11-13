import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/models/chat_models.dart';
import 'package:cuzdan_kocu/features/chat/data/history_repository.dart';

/// The visible profile's archive. Watches [activeScopeProvider] so a parent who
/// switches profiles gets that profile's conversations.
final conversationListProvider = FutureProvider.autoDispose<List<ConversationListItem>>((ref) {
  ref.watch(activeScopeProvider);
  return ref.watch(chatHistoryRepositoryProvider).listConversations();
});

/// One archived thread, keyed by conversation id.
final conversationMessagesProvider = FutureProvider.autoDispose
    .family<ConversationMessages, String>((ref, conversationId) {
      ref.watch(activeScopeProvider);
      return ref.watch(chatHistoryRepositoryProvider).fetchMessages(conversationId);
    });
