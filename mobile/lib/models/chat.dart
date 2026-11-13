import 'json.dart';

class ChatChartPoint {
  const ChatChartPoint({
    required this.label,
    required this.value,
    required this.valueFormatted,
    this.series,
  });

  final String label;
  final double value;
  final String valueFormatted;
  final String? series;

  factory ChatChartPoint.fromJson(Map<String, dynamic> json) => ChatChartPoint(
    label: asString(json['label']),
    value: asDouble(json['value']),
    valueFormatted: asString(json['value_formatted']),
    series: asStringOrNull(json['series']),
  );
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

  final String type; // bar | pie | monthly
  final String title;
  final List<ChatChartPoint> data;
  final String? subtitle;
  final String? valueLabel;
  final String? currency;

  factory ChatChartSpec.fromJson(Map<String, dynamic> json) => ChatChartSpec(
    type: asString(json['type'], fallback: 'bar'),
    title: asString(json['title'], fallback: 'Grafik'),
    subtitle: asStringOrNull(json['subtitle']),
    data: asMapList(json['data'])
        .map(ChatChartPoint.fromJson)
        .toList(growable: false),
    valueLabel: asStringOrNull(json['value_label']),
    currency: asStringOrNull(json['currency']),
  );
}

class ConversationAttachment {
  const ConversationAttachment({
    required this.type,
    this.chart,
    this.imageUrl,
    this.altText,
    this.reportId,
    this.downloadUrl,
    this.filename,
    this.title,
    this.format,
  });

  final String type; // chart | image | report
  final ChatChartSpec? chart;
  final String? imageUrl;
  final String? altText;
  final String? reportId;
  final String? downloadUrl;
  final String? filename;
  final String? title;
  final String? format;

  factory ConversationAttachment.fromJson(Map<String, dynamic> json) {
    final type = asString(json['type']);
    return ConversationAttachment(
      type: type,
      chart: json['chart'] == null
          ? null
          : ChatChartSpec.fromJson(asMap(json['chart'])),
      imageUrl: asStringOrNull(json['image_url']),
      altText: asStringOrNull(json['alt_text']),
      reportId: asStringOrNull(json['report_id']),
      downloadUrl: asStringOrNull(json['download_url']),
      filename: asStringOrNull(json['filename']),
      title: asStringOrNull(json['title']),
      format: asStringOrNull(json['format']),
    );
  }
}

class ConversationListItem {
  const ConversationListItem({
    required this.id,
    required this.startedAt,
    required this.messageCount,
    this.lastMessageAt,
    this.preview,
  });

  final String id;
  final String startedAt;
  final int messageCount;
  final String? lastMessageAt;
  final String? preview;

  factory ConversationListItem.fromJson(Map<String, dynamic> json) =>
      ConversationListItem(
        id: asString(json['id']),
        startedAt: asString(json['started_at']),
        messageCount: asInt(json['message_count']),
        lastMessageAt: asStringOrNull(json['last_message_at']),
        preview: asStringOrNull(json['preview']),
      );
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

  final String id;
  final String role;
  final String content;
  final String createdAt;
  final List<ConversationAttachment> attachments;
  final String? toolName;

  factory ConversationMessage.fromJson(Map<String, dynamic> json) =>
      ConversationMessage(
        id: asString(json['id']),
        role: asString(json['role']),
        content: asString(json['content']),
        createdAt: asString(json['created_at']),
        toolName: asStringOrNull(json['tool_name']),
        attachments: asMapList(json['attachments'])
            .map(ConversationAttachment.fromJson)
            .toList(growable: false),
      );
}

class ConversationMessages {
  const ConversationMessages({
    required this.conversationId,
    required this.startedAt,
    required this.messageCount,
    required this.messages,
  });

  final String conversationId;
  final String startedAt;
  final int messageCount;
  final List<ConversationMessage> messages;

  factory ConversationMessages.fromJson(Map<String, dynamic> json) =>
      ConversationMessages(
        conversationId: asString(json['conversation_id']),
        startedAt: asString(json['started_at']),
        messageCount: asInt(json['message_count']),
        messages: asMapList(json['messages'])
            .map(ConversationMessage.fromJson)
            .toList(growable: false),
      );
}

class MemoryEntry {
  const MemoryEntry({
    required this.key,
    required this.value,
    required this.createdAt,
    required this.updatedAt,
  });

  final String key;
  final Map<String, dynamic> value;
  final String createdAt;
  final String updatedAt;

  factory MemoryEntry.fromJson(Map<String, dynamic> json) => MemoryEntry(
    key: asString(json['key']),
    value: asMap(json['value']),
    createdAt: asString(json['created_at']),
    updatedAt: asString(json['updated_at']),
  );
}

class ChatToolTrace {
  ChatToolTrace({
    required this.name,
    required this.detail,
    this.status = 'running',
  });

  final String name;
  String detail;
  String status; // running | done
}

class ChatApproval {
  ChatApproval({
    required this.approvalId,
    required this.toolName,
    required this.actionLabel,
    required this.summary,
    required this.details,
    required this.input,
    this.status = 'pending',
  });

  final String approvalId;
  final String toolName;
  final String actionLabel;
  final String summary;
  final List<String> details;
  final Map<String, dynamic> input;
  String status; // pending | approved | rejected

  bool get isPending => status == 'pending';
}

class ChatMessage {
  ChatMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
    List<ConversationAttachment>? attachments,
    this.toolName,
    this.isStreaming = false,
    this.approval,
    List<ChatToolTrace>? traces,
  }) : attachments = attachments ?? <ConversationAttachment>[],
       traces = traces ?? <ChatToolTrace>[];

  final String id;
  final String role; // user | assistant | tool
  String content;
  final String createdAt;
  final List<ConversationAttachment> attachments;
  final String? toolName;
  bool isStreaming;
  ChatApproval? approval;
  final List<ChatToolTrace> traces;

  bool get isUser => role == 'user';
  bool get isAssistant => role == 'assistant';

  ChatMessage copyWith({String? content, bool? isStreaming}) => ChatMessage(
    id: id,
    role: role,
    content: content ?? this.content,
    createdAt: createdAt,
    attachments: attachments,
    toolName: toolName,
    isStreaming: isStreaming ?? this.isStreaming,
    approval: approval,
    traces: traces,
  );
}

sealed class ChatStreamEvent {
  const ChatStreamEvent(this.conversationId);

  final String conversationId;

  static ChatStreamEvent? fromJson(Map<String, dynamic> json) {
    final type = asString(json['type']);
    final conversationId = asString(json['conversation_id']);
    switch (type) {
      case 'message_start':
        return MessageStartEvent(conversationId);
      case 'tool_call':
        return ToolCallEvent(
          conversationId,
          toolName: asString(json['tool_name']),
          input: asMap(json['input']),
        );
      case 'tool_result':
        return ToolResultEvent(
          conversationId,
          toolName: asString(json['tool_name']),
          result: asMap(json['result']),
        );
      case 'image':
        return ImageEvent(
          conversationId,
          imageUrl: asString(json['image_url']),
          altText: asString(
            json['alt_text'],
            fallback: 'Finansal kavram görseli',
          ),
        );
      case 'approval_required':
        return ApprovalRequiredEvent(
          conversationId,
          approvalId: asString(json['approval_id']),
          toolName: asString(json['tool_name']),
          actionLabel: asString(json['action_label']),
          summary: asString(json['summary']),
          details: asList(json['details']).map((e) => e.toString()).toList(),
          input: asMap(json['input']),
        );
      case 'delta':
        return DeltaEvent(conversationId, content: asString(json['content']));
      case 'done':
        return DoneEvent(conversationId);
      default:
        return null;
    }
  }
}

class MessageStartEvent extends ChatStreamEvent {
  const MessageStartEvent(super.conversationId);
}

class ToolCallEvent extends ChatStreamEvent {
  const ToolCallEvent(
    super.conversationId, {
    required this.toolName,
    required this.input,
  });

  final String toolName;
  final Map<String, dynamic> input;
}

class ToolResultEvent extends ChatStreamEvent {
  const ToolResultEvent(
    super.conversationId, {
    required this.toolName,
    required this.result,
  });

  final String toolName;
  final Map<String, dynamic> result;
}

class ImageEvent extends ChatStreamEvent {
  const ImageEvent(
    super.conversationId, {
    required this.imageUrl,
    required this.altText,
  });

  final String imageUrl;
  final String altText;
}

class ApprovalRequiredEvent extends ChatStreamEvent {
  const ApprovalRequiredEvent(
    super.conversationId, {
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
  final Map<String, dynamic> input;
}

class DeltaEvent extends ChatStreamEvent {
  const DeltaEvent(super.conversationId, {required this.content});

  final String content;
}

class DoneEvent extends ChatStreamEvent {
  const DoneEvent(super.conversationId);
}

class VoiceSession {
  const VoiceSession({
    required this.provider,
    required this.mode,
    this.model,
    this.voiceName,
    this.ephemeralToken,
    this.expiresAt,
  });

  final String provider;
  final String mode; // realtime | cascade
  final String? model;
  final String? voiceName;
  final String? ephemeralToken;
  final String? expiresAt;

  bool get isRealtime => provider == 'gemini' && mode == 'realtime';

  factory VoiceSession.fromJson(Map<String, dynamic> json) => VoiceSession(
    provider: asString(json['provider'], fallback: 'openrouter'),
    mode: asString(json['mode'], fallback: 'cascade'),
    model: asStringOrNull(json['model']),
    voiceName: asStringOrNull(json['voice_name']),
    ephemeralToken: asStringOrNull(json['ephemeral_token']),
    expiresAt: asStringOrNull(json['expires_at']),
  );
}
