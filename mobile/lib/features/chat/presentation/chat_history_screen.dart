import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:cuzdan_kocu/core/models/chat_models.dart';
import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/core/widgets/reveal.dart';
import 'package:cuzdan_kocu/core/widgets/state_views.dart';
import 'package:cuzdan_kocu/features/chat/data/history_providers.dart';
import 'package:cuzdan_kocu/features/chat/data/history_repository.dart';
import 'package:cuzdan_kocu/features/chat/presentation/history_actions.dart';
import 'package:cuzdan_kocu/features/chat/presentation/history_conversation_screen.dart';
import 'package:cuzdan_kocu/features/chat/presentation/history_conversation_tile.dart';

/// Archive of past chat sessions for the visible profile, newest first. Pushed
/// from "Daha" and from the chat header. A row opens its thread; the play and
/// trash icons continue or delete it.
class ChatHistoryScreen extends ConsumerStatefulWidget {
  const ChatHistoryScreen({super.key});

  @override
  ConsumerState<ChatHistoryScreen> createState() => _ChatHistoryScreenState();
}

class _ChatHistoryScreenState extends ConsumerState<ChatHistoryScreen> {
  String? _deletingId;

  @override
  Widget build(BuildContext context) {
    final archive = ref.watch(conversationListProvider);
    return AppPageScaffold(
      title: 'Sohbet geçmişin',
      eyebrow: 'Koç ile arşiv',
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: <Widget>[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              sliver: SliverToBoxAdapter(
                child: Reveal(child: _ArchiveHeader(count: archive.value?.length)),
              ),
            ),
            ..._bodySlivers(archive),
          ],
        ),
      ),
    );
  }

  List<Widget> _bodySlivers(AsyncValue<List<ConversationListItem>> archive) {
    if (archive.hasError) {
      return <Widget>[
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: ErrorState(
              message: historyErrorMessage(archive.error, 'Geçmiş sohbetler yüklenemedi.'),
              onRetry: () => ref.invalidate(conversationListProvider),
            ),
          ),
        ),
      ];
    }
    final conversations = archive.value;
    if (conversations == null) {
      return const <Widget>[SliverFillRemaining(hasScrollBody: false, child: LoadingBlock())];
    }
    if (conversations.isEmpty) {
      return const <Widget>[
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: EmptyState(
              icon: Icons.chat_bubble_outline,
              title: 'Henüz sohbet yok',
              message: 'Koçla ilk konuştuğunda burada kısa bir satır olarak görünür.',
            ),
          ),
        ),
      ];
    }
    return <Widget>[
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        sliver: SliverList.separated(
          itemCount: conversations.length,
          separatorBuilder: (context, index) => const SizedBox(height: 10),
          itemBuilder: (context, index) => _tileFor(conversations[index]),
        ),
      ),
    ];
  }

  Widget _tileFor(ConversationListItem conversation) {
    return HistoryConversationTile(
      conversation: conversation,
      isDeleting: _deletingId == conversation.id,
      onOpen: () => _open(conversation),
      onResume: () => unawaited(_resume(conversation)),
      onDelete: _deletingId == null ? () => unawaited(_delete(conversation)) : null,
    );
  }

  Future<void> _refresh() {
    ref.invalidate(conversationListProvider);
    return settleReload(ref.read(conversationListProvider.future));
  }

  void _open(ConversationListItem conversation) {
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => HistoryConversationScreen(conversation: conversation),
        ),
      ),
    );
  }

  Future<void> _resume(ConversationListItem conversation) async {
    final resumed = await resumeHistoryConversation(context, ref, conversation.id);
    if (!resumed || !mounted) return;
    context.go('/chat');
  }

  Future<void> _delete(ConversationListItem conversation) async {
    final confirmed = await confirmHistoryDelete(context);
    if (!confirmed || !mounted) return;
    setState(() => _deletingId = conversation.id);
    try {
      await deleteHistoryConversation(context, ref, conversation.id);
    } finally {
      if (mounted) setState(() => _deletingId = null);
    }
  }
}

/// Archive count and the profile note from the web. The count appears once the
/// list has loaded.
class _ArchiveHeader extends StatelessWidget {
  const _ArchiveHeader({this.count});

  final int? count;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (count != null) ...<Widget>[
            HistoryCountPill('$count sohbet'),
            const SizedBox(height: 10),
          ],
          Text(
            'Bu arşiv yalnızca aktif profilindir. '
            'Çocuk sohbetleri için önce aile sayfasından o profile geç.',
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
