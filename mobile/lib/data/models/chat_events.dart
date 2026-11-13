/// Chat SSE events and chart specs (mirrors `frontend/lib/types.ts` chat types).
library;

import 'dart:convert';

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
        label: json['label'] as String? ?? '',
        value: (json['value'] as num?)?.toDouble() ?? 0,
        valueFormatted: json['value_formatted'] as String? ?? '',
        series: json['series'] as String?,
      );
}

class ChatChartSpec {
  const ChatChartSpec({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.data,
    required this.valueLabel,
    required this.currency,
  });

  final String type; // bar | pie | monthly
  final String title;
  final String? subtitle;
  final List<ChatChartPoint> data;
  final String? valueLabel;
  final String? currency;

  factory ChatChartSpec.fromJson(Map<String, dynamic> json) => ChatChartSpec(
        type: json['type'] as String? ?? 'bar',
        title: json['title'] as String? ?? '',
        subtitle: json['subtitle'] as String?,
        data: ((json['data'] as List<dynamic>?) ?? const [])
            .map((e) => ChatChartPoint.fromJson(e as Map<String, dynamic>))
            .toList(),
        valueLabel: json['value_label'] as String?,
        currency: json['currency'] as String?,
      );
}

/// Sealed-ish SSE event union.
abstract class ChatStreamEvent {
  const ChatStreamEvent();
}

class MessageStartEvent extends ChatStreamEvent {
  const MessageStartEvent(this.conversationId);
  final String conversationId;
}

class ToolCallEvent extends ChatStreamEvent {
  const ToolCallEvent(this.conversationId, this.toolName, this.input);
  final String conversationId;
  final String toolName;
  final Map<String, dynamic> input;
}

class ToolResultEvent extends ChatStreamEvent {
  const ToolResultEvent(this.conversationId, this.toolName, this.result);
  final String conversationId;
  final String toolName;
  final Map<String, dynamic> result;

  /// Chart spec when the tool result carries one (`result.chart`).
  ChatChartSpec? get chart {
    final Object? raw = result['chart'];
    if (raw is Map<String, dynamic>) return ChatChartSpec.fromJson(raw);
    return null;
  }
}

class ImageEvent extends ChatStreamEvent {
  const ImageEvent(this.conversationId, this.imageUrl, this.altText);
  final String conversationId;
  final String imageUrl;
  final String altText;
}

class ApprovalRequiredEvent extends ChatStreamEvent {
  const ApprovalRequiredEvent({
    required this.conversationId,
    required this.approvalId,
    required this.toolName,
    required this.actionLabel,
    required this.summary,
    required this.details,
    required this.input,
  });
  final String conversationId;
  final String approvalId;
  final String toolName;
  final String actionLabel;
  final String summary;
  final List<String> details;
  final Map<String, dynamic> input;
}

class DeltaEvent extends ChatStreamEvent {
  const DeltaEvent(this.conversationId, this.content);
  final String conversationId;
  final String content;
}

class DoneEvent extends ChatStreamEvent {
  const DoneEvent(this.conversationId);
  final String conversationId;
}

/// Parse one SSE block (`data: {...}`) into a typed event; null when invalid.
ChatStreamEvent? parseSseBlock(String block) {
  final String data = block
      .split('\n')
      .where((line) => line.startsWith('data:'))
      .map((line) => line.substring(5).trimLeft())
      .join('\n');
  if (data.isEmpty) return null;
  late final Map<String, dynamic> json;
  try {
    final Object? parsed = const JsonDecoder().convert(data);
    if (parsed is! Map<String, dynamic>) return null;
    json = parsed;
  } on FormatException {
    return null;
  }
  final String? type = json['type'] as String?;
  final String? conversationId = json['conversation_id'] as String?;
  if (type == null || conversationId == null) return null;
  switch (type) {
    case 'message_start':
      return MessageStartEvent(conversationId);
    case 'tool_call':
      final String? toolName = json['tool_name'] as String?;
      if (toolName == null) return null;
      return ToolCallEvent(
        conversationId,
        toolName,
        (json['input'] as Map<String, dynamic>?) ?? const {},
      );
    case 'tool_result':
      final String? toolName = json['tool_name'] as String?;
      if (toolName == null) return null;
      return ToolResultEvent(
        conversationId,
        toolName,
        (json['result'] as Map<String, dynamic>?) ?? const {},
      );
    case 'image':
      final String? imageUrl = json['image_url'] as String?;
      final String? altText = json['alt_text'] as String?;
      if (imageUrl == null || altText == null) return null;
      return ImageEvent(conversationId, imageUrl, altText);
    case 'approval_required':
      final String? approvalId = json['approval_id'] as String?;
      final String? toolName = json['tool_name'] as String?;
      final String? actionLabel = json['action_label'] as String?;
      final String? summary = json['summary'] as String?;
      final List<String> details = ((json['details'] as List<dynamic>?) ?? const [])
          .map((e) => e as String)
          .toList();
      if (approvalId == null || toolName == null || actionLabel == null || summary == null) {
        return null;
      }
      return ApprovalRequiredEvent(
        conversationId: conversationId,
        approvalId: approvalId,
        toolName: toolName,
        actionLabel: actionLabel,
        summary: summary,
        details: details,
        input: (json['input'] as Map<String, dynamic>?) ?? const {},
      );
    case 'delta':
      final String? content = json['content'] as String?;
      if (content == null) return null;
      return DeltaEvent(conversationId, content);
    case 'done':
      return DoneEvent(conversationId);
    default:
      return null;
  }
}
