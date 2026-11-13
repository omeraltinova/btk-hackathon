import 'package:flutter_riverpod/flutter_riverpod.dart';

/// One-shot message handed to the chat screen from another feature (for example
/// "Koçtan plan iste" on goals or a finance-school lesson). The chat screen takes
/// it once, starts a fresh conversation, and sends it through the normal stream.
class PendingChatMessage extends Notifier<String?> {
  @override
  String? build() => null;

  void queue(String message) {
    state = message;
  }

  /// Returns the queued message and clears it, so it is sent only once.
  String? take() {
    final message = state;
    state = null;
    return message;
  }
}

final pendingChatMessageProvider = NotifierProvider<PendingChatMessage, String?>(
  PendingChatMessage.new,
);
