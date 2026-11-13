import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/models/chat_models.dart';
import 'package:cuzdan_kocu/features/chat/application/chat_thread_mapper.dart';
import 'package:cuzdan_kocu/features/chat/presentation/chat_chart_view.dart';
import 'package:cuzdan_kocu/features/chat/presentation/chat_image_card.dart';
import 'package:cuzdan_kocu/features/chat/presentation/chat_report_card.dart';

/// One attachment of a message: a chart, a concept image or a report download.
/// Streamed and stored attachments share this view. Unknown kinds render nothing.
class ChatAttachmentView extends ConsumerWidget {
  const ChatAttachmentView({super.key, required this.attachment});

  final ConversationAttachment attachment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = attachment;
    if (item is ChartAttachment) {
      final spec = item.spec;
      return spec == null ? const SizedBox.shrink() : ChatChartView(spec: spec);
    }
    if (item is ImageAttachment) {
      final baseUrl = ref.watch(apiClientProvider).baseUrl;
      return ChatImageCard(
        imageUrl: _absoluteUrl(item.imageUrl, baseUrl),
        altText: item.altText ?? defaultImageAltText,
      );
    }
    if (item is ReportAttachment) return ChatReportCard(report: item);
    return const SizedBox.shrink();
  }
}

/// Relative image paths are resolved against the API base URL.
String _absoluteUrl(String raw, String baseUrl) {
  if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
  return raw.startsWith('/') ? '$baseUrl$raw' : raw;
}
