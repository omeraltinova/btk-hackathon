import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/models/chat_models.dart';

// SHARED API (owned by the chat core feature). Renders a chart spec returned by
// a tool result (`bar`, `pie`, `monthly`). Keep the constructor stable.
class ChatChartView extends StatelessWidget {
  const ChatChartView({super.key, required this.spec});

  final ChatChartSpec spec;

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}
