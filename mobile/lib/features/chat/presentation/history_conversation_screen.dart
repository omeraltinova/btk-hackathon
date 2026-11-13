import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:cuzdan_kocu/core/models/chat_models.dart';
import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/core/widgets/state_views.dart';
import 'package:cuzdan_kocu/features/chat/data/history_providers.dart';
import 'package:cuzdan_kocu/features/chat/data/history_repository.dart';
import 'package:cuzdan_kocu/features/chat/presentation/history_actions.dart';
import 'package:cuzdan_kocu/features/chat/presentation/history_conversation_tile.dart';
import 'package:cuzdan_kocu/features/chat/presentation/history_message_bubble.dart';

/// Full thread of one archived conversation, pushed from the archive list. The
/// summary stays pinned; only the message list scrolls.
class HistoryConversationScreen extends ConsumerStatefulWidget {
  const HistoryConversationScreen({super.key, required this.conversation});

  final ConversationListItem conversation;

  @override
  ConsumerState<HistoryConversationScreen> createState() => _HistoryConversationScreenState();
}

class _HistoryConversationScreenState extends ConsumerState<HistoryConversationScreen> {
  bool _isDeleting = false;

  @override
  Widget build(BuildContext context) {
    final conversation = widget.conversation;
    final thread = ref.watch(conversationMessagesProvider(conversation.id));
    return AppPageScaffold(
      title: 'Sohbet detayı',
      eyebrow: 'Seçili kayıt',
      actions: <Widget>[
        IconButton(
          tooltip: 'Sohbeti sil',
          onPressed: _isDeleting ? null : () => unawaited(_delete()),
          icon: const Icon(Icons.delete_outline),
        ),
      ],
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: _ThreadSummary(
              conversation: conversation,
              isBusy: _isDeleting,
              onResume: () => unawaited(_resume()),
            ),
          ),
          Expanded(
            child: RefreshIndicator(onRefresh: _refresh, child: _buildThread(thread)),
          ),
        ],
      ),
    );
  }

  Widget _buildThread(AsyncValue<ConversationMessages> thread) {
    if (thread.hasError) {
      return _HistoryStatusList(
        child: ErrorState(
          message: historyErrorMessage(thread.error, 'Sohbet mesajları yüklenemedi.'),
          onRetry: () => ref.invalidate(conversationMessagesProvider(widget.conversation.id)),
        ),
      );
    }
    final messages = thread.value?.messages;
    if (messages == null) {
      return const _HistoryStatusList(child: _ThreadLoading());
    }
    if (messages.isEmpty) {
      return _HistoryStatusList(
        child: Text('Bu sohbette mesaj yok.', style: Theme.of(context).textTheme.bodyMedium),
      );
    }
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: messages.length,
      separatorBuilder: (context, index) => const SizedBox(height: 16),
      itemBuilder: (context, index) => HistoryMessageBubble(message: messages[index]),
    );
  }

  Future<void> _refresh() {
    ref.invalidate(conversationMessagesProvider(widget.conversation.id));
    return settleReload(ref.read(conversationMessagesProvider(widget.conversation.id).future));
  }

  /// Loads the thread into the chat tab, then closes this page and shows it.
  Future<void> _resume() async {
    final router = GoRouter.of(context);
    final resumed = await resumeHistoryConversation(context, ref, widget.conversation.id);
    if (!resumed || !mounted) return;
    Navigator.of(context).pop();
    router.go('/chat');
  }

  Future<void> _delete() async {
    final confirmed = await confirmHistoryDelete(context);
    if (!confirmed || !mounted) return;
    setState(() => _isDeleting = true);
    final deleted = await deleteHistoryConversation(context, ref, widget.conversation.id);
    if (!mounted) return;
    if (deleted) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _isDeleting = false);
  }
}

class _ThreadSummary extends StatelessWidget {
  const _ThreadSummary({required this.conversation, required this.isBusy, required this.onResume});

  final ConversationListItem conversation;
  final bool isBusy;
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final preview = conversation.preview?.trim() ?? '';
    return LedgerSheet(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            preview.isEmpty ? 'Sohbet başlığı yok' : preview,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(child: HistoryDateLines(conversation: conversation)),
              const SizedBox(width: 8),
              HistoryCountPill('${conversation.messageCount} mesaj'),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: isBusy ? null : onResume,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Bu sohbeti sürdür'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Keeps an empty, loading or error state scrollable so pull-to-refresh still works.
class _HistoryStatusList extends StatelessWidget {
  const _HistoryStatusList({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: <Widget>[Center(child: child)],
    );
  }
}

class _ThreadLoading extends StatelessWidget {
  const _ThreadLoading();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)),
        SizedBox(width: 8),
        Text('Mesajlar yükleniyor...'),
      ],
    );
  }
}
