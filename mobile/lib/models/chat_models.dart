/// Chat SSE events, chart specs, attachments, approvals, history, voice session, and coach memory models.
class VoiceSessionModel {
  const VoiceSessionModel({
    required this.provider,
    required this.mode,
    this.model,
    this.voiceName,
    this.ephemeralToken,
    this.expiresAt,
  });

  final String provider; // 'gemini' | 'openrouter'
  final String mode; // 'realtime' | 'cascade'
  final String? model;
  final String? voiceName;
  final String? ephemeralToken;
  final String? expiresAt;

  bool get isGeminiRealtime =>
      provider == 'gemini' &&
      mode == 'realtime' &&
      ephemeralToken != null &&
      ephemeralToken!.isNotEmpty &&
      model != null &&
      model!.isNotEmpty;

  factory VoiceSessionModel.fromJson(Map<String, dynamic> json) {
    return VoiceSessionModel(
      provider: (json['provider'] as String?) ?? 'openrouter',
      mode: (json['mode'] as String?) ?? 'cascade',
      model: json['model'] as String?,
      voiceName: json['voice_name'] as String?,
      ephemeralToken: json['ephemeral_token'] as String?,
      expiresAt: json['expires_at'] as String?,
    );
  }
}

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

  final String type; // 'bar' | 'pie' | 'monthly'
  final String title;
  final String? subtitle;
  final List<ChatChartPoint> data;
  final String? valueLabel;
  final String? currency;

  static ChatChartSpec? tryExtract(Map<String, dynamic> result) {
    final candidate = result['chart'];
    if (candidate is! Map<String, dynamic>) return null;
    return tryParseMap(candidate);
  }

  static ChatChartSpec? tryParseMap(Map<String, dynamic> candidate) {
    final type = candidate['type'];
    if (type != 'bar' && type != 'pie' && type != 'monthly') return null;
    final title = candidate['title'];
    if (title is! String) return null;
    final rawData = candidate['data'];
    if (rawData is! List) return null;

    final points = <ChatChartPoint>[];
    for (final entry in rawData) {
      if (entry is! Map<String, dynamic>) continue;
      final label = entry['label'];
      final rawVal = entry['value'];
      final valueFormatted = entry['value_formatted'];
      double? value;
      if (rawVal is num) {
        value = rawVal.toDouble();
      } else if (rawVal is String) {
        value = double.tryParse(rawVal.replaceAll(',', '.'));
      }
      if (label is! String ||
          value == null ||
          !value.isFinite ||
          valueFormatted is! String) {
        continue;
      }
      points.add(
        ChatChartPoint(
          label: label,
          value: value,
          valueFormatted: valueFormatted,
          series: entry['series'] is String ? entry['series'] as String : null,
        ),
      );
    }
    if (points.isEmpty) return null;

    return ChatChartSpec(
      type: type as String,
      title: title,
      subtitle: candidate['subtitle'] is String
          ? candidate['subtitle'] as String
          : null,
      data: points,
      valueLabel: candidate['value_label'] is String
          ? candidate['value_label'] as String
          : null,
      currency: candidate['currency'] is String
          ? candidate['currency'] as String
          : null,
    );
  }
}

sealed class ChatAttachmentItem {
  const ChatAttachmentItem({required this.id});
  final String id;
}

class ChatChartAttachment extends ChatAttachmentItem {
  const ChatChartAttachment({required super.id, required this.spec});
  final ChatChartSpec spec;
}

class ChatImageAttachment extends ChatAttachmentItem {
  const ChatImageAttachment({
    required super.id,
    required this.imageUrl,
    required this.altText,
  });
  final String imageUrl;
  final String altText;
}

class ChatReportAttachment extends ChatAttachmentItem {
  const ChatReportAttachment({
    required super.id,
    required this.reportId,
    required this.downloadUrl,
    required this.filename,
    required this.title,
    required this.format,
  });

  final String reportId;
  final String downloadUrl;
  final String filename;
  final String title;
  final String format;

  static ChatReportAttachment? tryFromToolResult(
    String id,
    Map<String, dynamic> result,
  ) {
    final reportId = result['report_id'];
    final downloadUrl = result['download_url'];
    final filename = result['filename'];
    if (reportId is! String || downloadUrl is! String || filename is! String) {
      return null;
    }
    return ChatReportAttachment(
      id: id,
      reportId: reportId,
      downloadUrl: downloadUrl,
      filename: filename,
      title:
          (result['title'] is String && (result['title'] as String).isNotEmpty)
          ? result['title'] as String
          : 'Aylık Koç Raporu',
      format:
          (result['format'] is String &&
              (result['format'] as String).isNotEmpty)
          ? result['format'] as String
          : 'docx',
    );
  }
}

class ApprovalRequestItem {
  const ApprovalRequestItem({
    required this.approvalId,
    required this.toolName,
    required this.actionLabel,
    required this.summary,
    required this.details,
    required this.input,
    this.status = 'pending', // 'pending' | 'approved' | 'rejected'
  });

  final String approvalId;
  final String toolName;
  final String actionLabel;
  final String summary;
  final List<String> details;
  final Map<String, dynamic> input;
  final String status;

  ApprovalRequestItem copyWith({String? status}) {
    return ApprovalRequestItem(
      approvalId: approvalId,
      toolName: toolName,
      actionLabel: actionLabel,
      summary: summary,
      details: details,
      input: input,
      status: status ?? this.status,
    );
  }
}

class ToolTraceItem {
  const ToolTraceItem({
    required this.id,
    required this.name,
    required this.status, // 'running' | 'done'
    required this.detail,
  });

  final String id;
  final String name;
  final String status;
  final String detail;

  ToolTraceItem copyWith({String? status, String? detail}) {
    return ToolTraceItem(
      id: id,
      name: name,
      status: status ?? this.status,
      detail: detail ?? this.detail,
    );
  }
}

class ChatMessageItem {
  const ChatMessageItem({
    required this.id,
    required this.role, // 'user' | 'assistant'
    required this.content,
    this.isStreaming = false,
    this.attachments = const <ChatAttachmentItem>[],
    this.approval,
  });

  final String id;
  final String role;
  final String content;
  final bool isStreaming;
  final List<ChatAttachmentItem> attachments;
  final ApprovalRequestItem? approval;

  ChatMessageItem copyWith({
    String? content,
    bool? isStreaming,
    List<ChatAttachmentItem>? attachments,
    ApprovalRequestItem? approval,
  }) {
    return ChatMessageItem(
      id: id,
      role: role,
      content: content ?? this.content,
      isStreaming: isStreaming ?? this.isStreaming,
      attachments: attachments ?? this.attachments,
      approval: approval ?? this.approval,
    );
  }
}

class PendingChatMessage {
  const PendingChatMessage({
    required this.message,
    required this.source,
    required this.createdAtMs,
    this.title,
    this.startNew = false,
  });

  final String message;
  final String source; // 'learn' | 'dashboard'
  final String? title;
  final bool startNew;
  final int createdAtMs;

  bool get isExpired =>
      DateTime.now().millisecondsSinceEpoch - createdAtMs > 5 * 60 * 1000;

  factory PendingChatMessage.fromJson(Map<String, dynamic> json) {
    return PendingChatMessage(
      message: json['message'] as String,
      source: (json['source'] as String?) ?? 'dashboard',
      title: json['title'] as String?,
      startNew: (json['startNew'] as bool?) ?? false,
      createdAtMs: (json['createdAt'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'message': message,
    'source': source,
    'title': title,
    'startNew': startNew,
    'createdAt': createdAtMs,
  };
}

/// Sealed hierarchy for the 7 SSE events from `POST /api/chat/stream`.
sealed class ChatStreamEvent {
  const ChatStreamEvent({required this.conversationId});
  final String conversationId;

  static ChatStreamEvent? tryParse(Map<String, dynamic> json) {
    final type = json['type'];
    final conversationId = json['conversation_id'];
    if (type is! String || conversationId is! String) return null;

    switch (type) {
      case 'message_start':
        if (json['role'] == 'assistant') {
          return ChatMessageStartEvent(conversationId: conversationId);
        }
        return null;
      case 'tool_call':
        if (json['tool_name'] is String && json['input'] is Map) {
          return ChatToolCallEvent(
            conversationId: conversationId,
            toolName: json['tool_name'] as String,
            input: Map<String, dynamic>.from(json['input'] as Map),
          );
        }
        return null;
      case 'tool_result':
        if (json['tool_name'] is String && json['result'] is Map) {
          return ChatToolResultEvent(
            conversationId: conversationId,
            toolName: json['tool_name'] as String,
            result: Map<String, dynamic>.from(json['result'] as Map),
          );
        }
        return null;
      case 'image':
        if (json['image_url'] is String && json['alt_text'] is String) {
          return ChatImageEvent(
            conversationId: conversationId,
            imageUrl: json['image_url'] as String,
            altText: json['alt_text'] as String,
          );
        }
        return null;
      case 'approval_required':
        if (json['approval_id'] is String &&
            json['tool_name'] is String &&
            json['action_label'] is String &&
            json['summary'] is String &&
            json['details'] is List &&
            json['input'] is Map) {
          return ChatApprovalRequiredEvent(
            conversationId: conversationId,
            approvalId: json['approval_id'] as String,
            toolName: json['tool_name'] as String,
            actionLabel: json['action_label'] as String,
            summary: json['summary'] as String,
            details: (json['details'] as List)
                .map((e) => e.toString())
                .toList(),
            input: Map<String, dynamic>.from(json['input'] as Map),
          );
        }
        return null;
      case 'delta':
        if (json['content'] is String) {
          return ChatDeltaEvent(
            conversationId: conversationId,
            content: json['content'] as String,
          );
        }
        return null;
      case 'done':
        return ChatDoneEvent(conversationId: conversationId);
      default:
        return null;
    }
  }
}

class ChatMessageStartEvent extends ChatStreamEvent {
  const ChatMessageStartEvent({required super.conversationId});
}

class ChatToolCallEvent extends ChatStreamEvent {
  const ChatToolCallEvent({
    required super.conversationId,
    required this.toolName,
    required this.input,
  });
  final String toolName;
  final Map<String, dynamic> input;
}

class ChatToolResultEvent extends ChatStreamEvent {
  const ChatToolResultEvent({
    required super.conversationId,
    required this.toolName,
    required this.result,
  });
  final String toolName;
  final Map<String, dynamic> result;
}

class ChatImageEvent extends ChatStreamEvent {
  const ChatImageEvent({
    required super.conversationId,
    required this.imageUrl,
    required this.altText,
  });
  final String imageUrl;
  final String altText;
}

class ChatApprovalRequiredEvent extends ChatStreamEvent {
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
  final Map<String, dynamic> input;
}

class ChatDeltaEvent extends ChatStreamEvent {
  const ChatDeltaEvent({required super.conversationId, required this.content});
  final String content;
}

class ChatDoneEvent extends ChatStreamEvent {
  const ChatDoneEvent({required super.conversationId});
}

/// Conversation history list item (`GET /api/conversations`).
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
  final String? lastMessageAt;
  final int messageCount;
  final String? preview;

  factory ConversationListItem.fromJson(Map<String, dynamic> json) {
    return ConversationListItem(
      id: json['id'] as String,
      startedAt: json['started_at'] as String,
      lastMessageAt: json['last_message_at'] as String?,
      messageCount: (json['message_count'] as num?)?.toInt() ?? 0,
      preview: json['preview'] as String?,
    );
  }
}

class ConversationMessageModel {
  const ConversationMessageModel({
    required this.id,
    required this.role, // 'user' | 'assistant' | 'tool'
    required this.content,
    required this.createdAt,
    required this.attachments,
    this.toolName,
  });

  final String id;
  final String role;
  final String content;
  final String? toolName;
  final String createdAt;
  final List<ChatAttachmentItem> attachments;

  factory ConversationMessageModel.fromJson(Map<String, dynamic> json) {
    final msgId = json['id'] as String;
    final rawAttachments = json['attachments'] as List<dynamic>? ?? const [];
    final parsedAttachments = <ChatAttachmentItem>[];

    for (var index = 0; index < rawAttachments.length; index++) {
      final raw = rawAttachments[index];
      if (raw is! Map<String, dynamic>) continue;
      final type = raw['type'];
      if (type == 'chart' && raw['chart'] is Map<String, dynamic>) {
        final spec = ChatChartSpec.tryParseMap(
          raw['chart'] as Map<String, dynamic>,
        );
        if (spec != null) {
          parsedAttachments.add(
            ChatChartAttachment(id: '$msgId-chart-$index', spec: spec),
          );
        }
      } else if (type == 'image' && raw['image_url'] is String) {
        parsedAttachments.add(
          ChatImageAttachment(
            id: '$msgId-image-$index',
            imageUrl: raw['image_url'] as String,
            altText: (raw['alt_text'] as String?) ?? 'Finansal kavram görseli',
          ),
        );
      } else if (type == 'report' &&
          raw['report_id'] is String &&
          raw['download_url'] is String &&
          raw['filename'] is String) {
        parsedAttachments.add(
          ChatReportAttachment(
            id: '$msgId-report-$index',
            reportId: raw['report_id'] as String,
            downloadUrl: raw['download_url'] as String,
            filename: raw['filename'] as String,
            title: (raw['title'] as String?) ?? 'Aylık Koç Raporu',
            format: (raw['format'] as String?) ?? 'docx',
          ),
        );
      }
    }

    return ConversationMessageModel(
      id: msgId,
      role: json['role'] as String,
      content: (json['content'] as String?) ?? '',
      toolName: json['tool_name'] as String?,
      createdAt: json['created_at'] as String,
      attachments: parsedAttachments,
    );
  }
}

class ConversationMessagesModel {
  const ConversationMessagesModel({
    required this.conversationId,
    required this.startedAt,
    required this.messageCount,
    required this.messages,
  });

  final String conversationId;
  final String startedAt;
  final int messageCount;
  final List<ConversationMessageModel> messages;

  factory ConversationMessagesModel.fromJson(Map<String, dynamic> json) {
    return ConversationMessagesModel(
      conversationId: json['conversation_id'] as String,
      startedAt: json['started_at'] as String,
      messageCount: (json['message_count'] as num?)?.toInt() ?? 0,
      messages: (json['messages'] as List<dynamic>? ?? const [])
          .map(
            (e) => ConversationMessageModel.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}

class MemoryEntryModel {
  const MemoryEntryModel({
    required this.key,
    required this.value,
    required this.createdAt,
    required this.updatedAt,
  });

  final String key;
  final Map<String, dynamic> value;
  final String createdAt;
  final String updatedAt;

  factory MemoryEntryModel.fromJson(Map<String, dynamic> json) {
    return MemoryEntryModel(
      key: json['key'] as String,
      value: json['value'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(json['value'] as Map<String, dynamic>)
          : <String, dynamic>{},
      createdAt: (json['created_at'] as String?) ?? '',
      updatedAt: (json['updated_at'] as String?) ?? '',
    );
  }
}
