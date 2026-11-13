import 'package:flutter_riverpod/flutter_riverpod.dart';

// SHARED API (owned by the chat core feature). Other features call these
// signatures; keep the public names and parameters stable when editing.

/// One message bubble in the conversation view.
class ChatBubble {
  const ChatBubble({
    required this.id,
    required this.isUser,
    required this.text,
    this.isStreaming = false,
  });

  final String id;
  final bool isUser;
  final String text;
  final bool isStreaming;
}

class ChatState {
  const ChatState({
    this.messages = const <ChatBubble>[],
    this.conversationId,
    this.isStreaming = false,
    this.error,
  });

  final List<ChatBubble> messages;
  final String? conversationId;
  final bool isStreaming;
  final String? error;
}

class ChatController extends Notifier<ChatState> {
  @override
  ChatState build() => const ChatState();

  /// Sends a user message through `POST /api/chat/stream`.
  Future<void> send(
    String text, {
    String? receiptBase64,
    String? receiptFilename,
    String? receiptContentType,
  }) async {}

  /// Answers an approval card (`approval_id` + `approval_decision`).
  Future<void> approve(String approvalId, {required bool approved}) async {}

  /// Clears the thread and starts a new conversation on the next send.
  void startNewConversation() {}

  /// Loads a stored conversation so the user can continue it.
  Future<void> resumeConversation(String conversationId) async {}
}

final chatControllerProvider = NotifierProvider<ChatController, ChatState>(ChatController.new);
