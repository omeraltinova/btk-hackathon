import 'package:cuzdan_kocu/core/models/chat_models.dart';
import 'package:cuzdan_kocu/core/models/json_readers.dart';

/// One message bubble in the conversation view. [attachments] hold charts,
/// concept images and report downloads. [approval] is set on an assistant bubble
/// that waits for the user's decision. [isError] marks a failed turn that can be
/// retried.
class ChatBubble {
  const ChatBubble({
    required this.id,
    required this.isUser,
    required this.text,
    this.isStreaming = false,
    this.isError = false,
    this.attachments = const <ConversationAttachment>[],
    this.approval,
  });

  final String id;
  final bool isUser;
  final String text;
  final bool isStreaming;
  final bool isError;
  final List<ConversationAttachment> attachments;
  final ChatApprovalRequest? approval;

  ChatBubble copyWith({
    String? text,
    bool? isStreaming,
    bool? isError,
    List<ConversationAttachment>? attachments,
    ChatApprovalRequest? approval,
  }) => ChatBubble(
    id: id,
    isUser: isUser,
    text: text ?? this.text,
    isStreaming: isStreaming ?? this.isStreaming,
    isError: isError ?? this.isError,
    attachments: attachments ?? this.attachments,
    approval: approval ?? this.approval,
  );
}

/// Koç tab state. [error] is the inline banner for history loads; a failed
/// stream is shown on its assistant bubble instead.
class ChatState {
  const ChatState({
    this.messages = const <ChatBubble>[],
    this.conversationId,
    this.isStreaming = false,
    this.error,
    this.toolTrace = const <ChatTraceItem>[],
    this.isLoadingHistory = false,
    this.readAloudBubbleId,
  });

  final List<ChatBubble> messages;
  final String? conversationId;
  final bool isStreaming;
  final String? error;
  final List<ChatTraceItem> toolTrace;
  final bool isLoadingHistory;

  /// The newest finished answer that "Sesli oku" should read aloud. Ids are never reused,
  /// so a stale id does not trigger a second read.
  final String? readAloudBubbleId;

  /// The composer waits while a turn streams or a history load runs.
  bool get isBusy => isStreaming || isLoadingHistory;

  ChatState copyWith({
    List<ChatBubble>? messages,
    String? conversationId,
    bool? isStreaming,
    String? error,
    bool clearError = false,
    List<ChatTraceItem>? toolTrace,
    bool? isLoadingHistory,
    String? readAloudBubbleId,
  }) => ChatState(
    messages: messages ?? this.messages,
    conversationId: conversationId ?? this.conversationId,
    isStreaming: isStreaming ?? this.isStreaming,
    error: clearError ? null : (error ?? this.error),
    toolTrace: toolTrace ?? this.toolTrace,
    isLoadingHistory: isLoadingHistory ?? this.isLoadingHistory,
    readAloudBubbleId: readAloudBubbleId ?? this.readAloudBubbleId,
  );
}

enum ChatTraceStatus { running, done }

/// One row of the tool trace ("Araç izi"), newest first.
class ChatTraceItem {
  const ChatTraceItem({
    required this.id,
    required this.name,
    required this.status,
    required this.detail,
  });

  final String id;
  final String name;
  final ChatTraceStatus status;
  final String detail;

  ChatTraceItem copyWith({ChatTraceStatus? status, String? detail}) => ChatTraceItem(
    id: id,
    name: name,
    status: status ?? this.status,
    detail: detail ?? this.detail,
  );
}

enum ChatApprovalStatus { pending, approved, rejected }

/// A mutating tool call that waits for the user's approval card decision.
class ChatApprovalRequest {
  const ChatApprovalRequest({
    required this.approvalId,
    required this.toolName,
    required this.actionLabel,
    required this.summary,
    required this.details,
    required this.input,
    this.status = ChatApprovalStatus.pending,
  });

  final String approvalId;
  final String toolName;
  final String actionLabel;
  final String summary;
  final List<String> details;
  final JsonMap input;
  final ChatApprovalStatus status;

  ChatApprovalRequest withStatus(ChatApprovalStatus value) => ChatApprovalRequest(
    approvalId: approvalId,
    toolName: toolName,
    actionLabel: actionLabel,
    summary: summary,
    details: details,
    input: input,
    status: value,
  );
}
