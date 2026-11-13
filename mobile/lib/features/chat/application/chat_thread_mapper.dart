import 'package:cuzdan_kocu/core/models/chat_models.dart';
import 'package:cuzdan_kocu/core/models/json_readers.dart';
import 'package:cuzdan_kocu/features/chat/application/chat_state.dart';

const String defaultReportTitle = 'Aylık Koç Raporu';
const String defaultReportFormat = 'docx';
const String defaultImageAltText = 'Finansal kavram görseli';

const Set<String> _chartTypes = <String>{'bar', 'pie', 'monthly'};

/// Chart attachment from a `tool_result`, rebuilt with only its drawable points.
/// Null when the chart is missing, has an unknown type or has no valid point.
ChartAttachment? chatChartAttachmentFromResult(JsonMap result) {
  final Object? raw = result['chart'];
  if (raw is! JsonMap) return null;
  final Object? type = raw['type'];
  final Object? title = raw['title'];
  final Object? rawData = raw['data'];
  if (type is! String || !_chartTypes.contains(type)) return null;
  if (title is! String || rawData is! List<dynamic>) return null;

  final points = <JsonMap>[];
  for (final entry in rawData) {
    if (entry is! JsonMap) continue;
    final Object? label = entry['label'];
    final Object? formatted = entry['value_formatted'];
    final double? value = _finiteNumber(entry['value']);
    if (label is! String || formatted is! String || value == null) continue;
    final Object? series = entry['series'];
    points.add(<String, dynamic>{
      'label': label,
      'value': value,
      'value_formatted': formatted,
      'series': series is String ? series : null,
    });
  }
  if (points.isEmpty) return null;

  final Object? subtitle = raw['subtitle'];
  final Object? valueLabel = raw['value_label'];
  final Object? currency = raw['currency'];
  return ChartAttachment(
    chart: <String, dynamic>{
      'type': type,
      'title': title,
      'subtitle': subtitle is String ? subtitle : null,
      'value_label': valueLabel is String ? valueLabel : null,
      'currency': currency is String ? currency : null,
      'data': points,
    },
  );
}

/// The report download attached to a `tool_result` (web `reportFromToolResult`).
ReportAttachment? chatReportAttachmentFromResult(JsonMap result) {
  final Object? reportId = result['report_id'];
  final Object? downloadUrl = result['download_url'];
  final Object? filename = result['filename'];
  if (reportId is! String || downloadUrl is! String || filename is! String) return null;
  final Object? title = result['title'];
  final Object? format = result['format'];
  return ReportAttachment(
    reportId: reportId,
    downloadUrl: downloadUrl,
    filename: filename,
    title: title is String ? title : defaultReportTitle,
    format: format is String ? format : defaultReportFormat,
  );
}

/// Whether a stored attachment has enough data to render (web parity).
bool chatCanRenderAttachment(ConversationAttachment attachment) => switch (attachment) {
  ChartAttachment() => attachment.spec?.data.isNotEmpty ?? false,
  ImageAttachment() => attachment.imageUrl.isNotEmpty,
  ReportAttachment() => attachment.reportId.isNotEmpty && attachment.downloadUrl.isNotEmpty,
  UnknownAttachment() => false,
};

/// Bubbles for a stored thread. Tool-role messages are dropped and their
/// attachments move onto the next assistant message (web `messagesFromThread`).
List<ChatBubble> chatBubblesFromHistory(ConversationMessages thread) {
  final bubbles = <ChatBubble>[];
  final pending = <ConversationAttachment>[];
  for (final message in thread.messages) {
    final attachments = message.attachments.where(chatCanRenderAttachment).toList(growable: false);
    if (message.role == 'tool') {
      pending.addAll(attachments);
      continue;
    }
    if (message.role != 'user' && message.role != 'assistant') continue;
    final isUser = message.role == 'user';
    final merged = isUser ? attachments : <ConversationAttachment>[...pending, ...attachments];
    if (!isUser) pending.clear();
    bubbles.add(
      ChatBubble(id: message.id, isUser: isUser, text: message.content, attachments: merged),
    );
  }
  return bubbles;
}

double? _finiteNumber(Object? value) {
  final double? number = switch (value) {
    num() => value.toDouble(),
    String() => double.tryParse(value),
    _ => null,
  };
  return number != null && number.isFinite ? number : null;
}
