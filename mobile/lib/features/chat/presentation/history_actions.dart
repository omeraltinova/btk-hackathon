import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/features/chat/application/chat_controller.dart';
import 'package:cuzdan_kocu/features/chat/data/history_providers.dart';
import 'package:cuzdan_kocu/features/chat/data/history_repository.dart';

/// Asks before a permanent delete. The message is the web's confirm text.
Future<bool> confirmHistoryDelete(BuildContext context) => showConfirmDialog(
  context,
  title: 'Sohbeti sil',
  message: 'Bu sohbeti kalıcı olarak silmek istediğine emin misin?',
  confirmLabel: 'Sil',
  destructive: true,
);

/// Deletes a conversation, refreshes the archive and confirms with a toast.
/// Returns false after an error toast when the server refuses.
Future<bool> deleteHistoryConversation(
  BuildContext context,
  WidgetRef ref,
  String conversationId,
) async {
  try {
    await ref.read(chatHistoryRepositoryProvider).deleteConversation(conversationId);
  } on ApiException catch (error) {
    if (context.mounted) showAppMessage(context, error.message, isError: true);
    return false;
  }
  ref.invalidate(conversationListProvider);
  // A chat tab still holding the deleted thread starts fresh instead of sending to a dead id.
  if (ref.read(chatControllerProvider).conversationId == conversationId) {
    ref.read(chatControllerProvider.notifier).startNewConversation();
  }
  if (context.mounted) showAppMessage(context, 'Sohbet silindi.');
  return true;
}

/// Loads a stored conversation into the chat tab. Returns false after an error
/// toast when it fails; the caller navigates to `/chat` only on success.
Future<bool> resumeHistoryConversation(
  BuildContext context,
  WidgetRef ref,
  String conversationId,
) async {
  try {
    await ref.read(chatControllerProvider.notifier).resumeConversation(conversationId);
    return true;
  } on ApiException catch (error) {
    if (context.mounted) showAppMessage(context, error.message, isError: true);
    return false;
  }
}

/// Waits for a pull-to-refresh to finish. A failed reload is already shown by
/// the page's error state, so the error is not rethrown into the indicator.
Future<void> settleReload<T>(Future<T> reload) => reload.then<void>((_) {}, onError: (Object _) {});
