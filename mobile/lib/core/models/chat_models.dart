import 'json_readers.dart';

/// Typed events from `POST /api/chat/stream` (Server-Sent Events). The event
/// names are a frontend contract: `message_start`, `tool_call`, `tool_result`,
/// `image`, `approval_required`, `delta`, `done`.
sealed class ChatEvent {
  const ChatEvent({required this.conversationId});

  final String conversationId;
}

class ChatMessageStartEvent extends ChatEvent {
  const ChatMessageStartEvent({required super.conversationId});
}

class ChatToolCallEvent extends ChatEvent {
  const ChatToolCallEvent({
    required super.conversationId,
    required this.toolName,
    required this.input,
  });

  final String toolName;
  final JsonMap input;
}

class ChatToolResultEvent extends ChatEvent {
  const ChatToolResultEvent({
    required super.conversationId,
    required this.toolName,
    required this.result,
  });

  final String toolName;
  final JsonMap result;

  /// The chart spec when this tool produced one (`result.chart`).
  ChatChartSpec? get chart {
    final value = result['chart'];
    return value is Map<String, dynamic> ? ChatChartSpec.fromJson(value) : null;
  }
}

class ChatImageEvent extends ChatEvent {
  const ChatImageEvent({
    required super.conversationId,
    required this.imageUrl,
    required this.altText,
  });

  final String imageUrl;
  final String altText;
}

/// A mutating tool needs explicit user approval before it runs.
class ChatApprovalRequiredEvent extends ChatEvent {
  const ChatApprovalRequiredEvent({
    required super.conversationId,
    required this.approvalId,
    required this.toolName,
    required this.actionLabel,
    required this.summary,
    required this.details,
    required this.input,
  });

  final String approvalId;
  final String toolName;
  final String actionLabel;
  final String summary;
  final List<String> details;
  final JsonMap input;
}

class ChatDeltaEvent extends ChatEvent {
  const ChatDeltaEvent({required super.conversationId, required this.content});

  final String content;
}

class ChatDoneEvent extends ChatEvent {
  const ChatDoneEvent({required super.conversationId});
}

/// Parses one decoded SSE payload. Unknown or malformed events return null so a
/// newer backend cannot crash an older client.
ChatEvent? parseChatEvent(Object? decoded) {
  if (decoded is! Map<String, dynamic>) return null;
  final conversationId = readString(decoded, 'conversation_id');
  switch (readString(decoded, 'type')) {
    case 'message_start':
      return ChatMessageStartEvent(conversationId: conversationId);
    case 'tool_call':
      return ChatToolCallEvent(
        conversationId: conversationId,
        toolName: readString(decoded, 'tool_name'),
        input: readJsonMap(decoded, 'input'),
      );
    case 'tool_result':
      return ChatToolResultEvent(
        conversationId: conversationId,
        toolName: readString(decoded, 'tool_name'),
        result: readJsonMap(decoded, 'result'),
      );
    case 'image':
      return ChatImageEvent(
        conversationId: conversationId,
        imageUrl: readString(decoded, 'image_url'),
        altText: readString(decoded, 'alt_text'),
      );
    case 'approval_required':
      return ChatApprovalRequiredEvent(
        conversationId: conversationId,
        approvalId: readString(decoded, 'approval_id'),
        toolName: readString(decoded, 'tool_name'),
        actionLabel: readString(decoded, 'action_label'),
        summary: readString(decoded, 'summary'),
        details: readStringList(decoded, 'details'),
        input: readJsonMap(decoded, 'input'),
      );
    case 'delta':
      return ChatDeltaEvent(
        conversationId: conversationId,
        content: readString(decoded, 'content'),
      );
    case 'done':
      return ChatDoneEvent(conversationId: conversationId);
  }
  return null;
}

/// Body of `POST /api/chat/stream`. The backend never accepts `user_id` here;
/// scope always comes from the active profile token.
class ChatStreamRequest {
  const ChatStreamRequest({
    required this.message,
    this.conversationId,
    this.receiptImageBase64,
    this.receiptFilename,
    this.receiptContentType,
    this.approvalId,
    this.approvalDecision,
  });

  final String message;
  final String? conversationId;
  final String? receiptImageBase64;
  final String? receiptFilename;
  final String? receiptContentType;
  final String? approvalId;

  /// `approved` or `rejected`.
  final String? approvalDecision;

  JsonMap toJson() => <String, dynamic>{
    'message': message,
    if (conversationId != null) 'conversation_id': conversationId,
    if (receiptImageBase64 != null) 'receipt_image_base64': receiptImageBase64,
    if (receiptFilename != null) 'receipt_filename': receiptFilename,
    if (receiptContentType != null) 'receipt_content_type': receiptContentType,
    if (approvalId != null) 'approval_id': approvalId,
    if (approvalDecision != null) 'approval_decision': approvalDecision,
  };
}

class ChatChartPoint {
  const ChatChartPoint({
    required this.label,
    required this.value,
    required this.valueFormatted,
    this.series,
  });

  factory ChatChartPoint.fromJson(JsonMap json) => ChatChartPoint(
    label: readString(json, 'label'),
    value: readDouble(json, 'value'),
    valueFormatted: readString(json, 'value_formatted'),
    series: readStringOrNull(json, 'series'),
  );

  final String label;
  final double value;
  final String valueFormatted;
  final String? series;
}

class ChatChartSpec {
  const ChatChartSpec({
    required this.type,
    required this.title,
    required this.data,
    this.subtitle,
    this.valueLabel,
    this.currency,
  });

  factory ChatChartSpec.fromJson(JsonMap json) => ChatChartSpec(
    type: readString(json, 'type', 'bar'),
    title: readString(json, 'title'),
    subtitle: readStringOrNull(json, 'subtitle'),
    valueLabel: readStringOrNull(json, 'value_label'),
    currency: readStringOrNull(json, 'currency'),
    data: readJsonList(json, 'data').map(ChatChartPoint.fromJson).toList(growable: false),
  );

  /// `bar`, `pie` or `monthly`.
  final String type;
  final String title;
  final String? subtitle;
  final String? valueLabel;
  final String? currency;
  final List<ChatChartPoint> data;
}

class ConversationListItem {
  const ConversationListItem({
    required this.id,
    required this.startedAt,
    required this.messageCount,
    this.lastMessageAt,
    this.preview,
  });

  factory ConversationListItem.fromJson(JsonMap json) => ConversationListItem(
    id: readString(json, 'id'),
    startedAt: readDateTime(json, 'started_at'),
    lastMessageAt: readDateTimeOrNull(json, 'last_message_at'),
    messageCount: readInt(json, 'message_count'),
    preview: readStringOrNull(json, 'preview'),
  );

  final String id;
  final DateTime startedAt;
  final DateTime? lastMessageAt;
  final int messageCount;
  final String? preview;
}

/// Persisted chat attachments. Charts and images are replayed from history;
/// reports come back as an authenticated download reference.
sealed class ConversationAttachment {
  const ConversationAttachment();

  factory ConversationAttachment.fromJson(JsonMap json) {
    switch (readString(json, 'type')) {
      case 'chart':
        return ChartAttachment(chart: readJsonMap(json, 'chart'));
      case 'image':
        return ImageAttachment(
          imageUrl: readString(json, 'image_url'),
          altText: readStringOrNull(json, 'alt_text'),
        );
      case 'report':
        return ReportAttachment(
          reportId: readString(json, 'report_id'),
          downloadUrl: readString(json, 'download_url'),
          filename: readString(json, 'filename', 'rapor.docx'),
          title: readStringOrNull(json, 'title'),
          format: readStringOrNull(json, 'format'),
        );
    }
    return const UnknownAttachment();
  }
}

class ChartAttachment extends ConversationAttachment {
  const ChartAttachment({required this.chart});

  final JsonMap chart;

  ChatChartSpec? get spec => chart.isEmpty ? null : ChatChartSpec.fromJson(chart);
}

class ImageAttachment extends ConversationAttachment {
  const ImageAttachment({required this.imageUrl, this.altText});

  final String imageUrl;
  final String? altText;
}

class ReportAttachment extends ConversationAttachment {
  const ReportAttachment({
    required this.reportId,
    required this.downloadUrl,
    required this.filename,
    this.title,
    this.format,
  });

  final String reportId;
  final String downloadUrl;
  final String filename;
  final String? title;
  final String? format;
}

class UnknownAttachment extends ConversationAttachment {
  const UnknownAttachment();
}

class ConversationMessage {
  const ConversationMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
    required this.attachments,
    this.toolName,
  });

  factory ConversationMessage.fromJson(JsonMap json) => ConversationMessage(
    id: readString(json, 'id'),
    role: readString(json, 'role', 'assistant'),
    content: readString(json, 'content'),
    toolName: readStringOrNull(json, 'tool_name'),
    createdAt: readDateTime(json, 'created_at'),
    attachments: readJsonList(
      json,
      'attachments',
    ).map(ConversationAttachment.fromJson).toList(growable: false),
  );

  final String id;

  /// `user`, `assistant` or `tool`.
  final String role;
  final String content;
  final String? toolName;
  final DateTime createdAt;
  final List<ConversationAttachment> attachments;
}

class ConversationMessages {
  const ConversationMessages({
    required this.conversationId,
    required this.startedAt,
    required this.messageCount,
    required this.messages,
  });

  factory ConversationMessages.fromJson(JsonMap json) => ConversationMessages(
    conversationId: readString(json, 'conversation_id'),
    startedAt: readDateTime(json, 'started_at'),
    messageCount: readInt(json, 'message_count'),
    messages: readJsonList(
      json,
      'messages',
    ).map(ConversationMessage.fromJson).toList(growable: false),
  );

  final String conversationId;
  final DateTime startedAt;
  final int messageCount;
  final List<ConversationMessage> messages;
}
