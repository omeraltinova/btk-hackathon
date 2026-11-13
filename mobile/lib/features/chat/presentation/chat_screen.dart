import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:cuzdan_kocu/core/auth/kid_mode.dart';
import 'package:cuzdan_kocu/core/handoff/chat_handoff.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/features/chat/application/chat_controller.dart';
import 'package:cuzdan_kocu/features/chat/presentation/chat_composer.dart';
import 'package:cuzdan_kocu/features/chat/presentation/chat_empty_state.dart';
import 'package:cuzdan_kocu/features/chat/presentation/chat_message_bubble.dart';
import 'package:cuzdan_kocu/features/chat/presentation/chat_receipt_picker.dart';
import 'package:cuzdan_kocu/features/chat/presentation/chat_tools_panel.dart';
import 'package:cuzdan_kocu/features/voice/application/tts_playback_controller.dart';
import 'package:cuzdan_kocu/features/voice/application/voice_replies_controller.dart';
import 'package:cuzdan_kocu/features/voice/application/voice_session_controller.dart';
import 'package:cuzdan_kocu/features/voice/data/voice_failure.dart';
import 'package:cuzdan_kocu/features/voice/presentation/voice_composer_controls.dart';

const String _eyebrow = 'Canlı koç';
const String _title = 'Konuşma masası';
const String _historyTooltip = 'Sohbet geçmişi';
const String _newChatLabel = 'Yeni sohbet';
const String _chatSegment = 'Sohbet';
const String _toolsSegment = 'Araç izi';
const String _loadingCopy = 'Son sohbet yükleniyor...';
const String _retryLabel = 'Tekrar dene';
const String _receiptPrompt = 'Bu fişi analiz eder misin?';

enum _ChatPanel { chat, tools }

/// The Koç tab: the conversation, the tool trace, the voice strip and the composer.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _draft = TextEditingController();
  final ScrollController _scroll = ScrollController();
  _ChatPanel _panel = _ChatPanel.chat;
  ChatReceiptDraft? _receipt;
  String? _receiptError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _consumePending();
      unawaited(ref.read(chatControllerProvider.notifier).ensureLoaded());
    });
  }

  @override
  void dispose() {
    _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(chatControllerProvider);
    final isKid = ref.watch(isKidModeProvider);
    ref.listen<String?>(pendingChatMessageProvider, (previous, next) {
      if (next != null) _consumePending();
    });
    ref.listen<bool>(chatControllerProvider.select((state) => state.isBusy), (previous, busy) {
      if (!busy) _consumePending();
    });
    ref.listen<List<ChatBubble>>(
      chatControllerProvider.select((state) => state.messages),
      (previous, next) => _scrollToEnd(animated: !ref.read(chatControllerProvider).isStreaming),
    );
    ref.listen<String?>(chatControllerProvider.select((state) => state.readAloudBubbleId), (
      previous,
      next,
    ) {
      if (next != null) _readAloud(next);
    });
    final panel = isKid ? _ChatPanel.chat : _panel;
    final suggestions = isKid ? kidChatSuggestions : adultChatSuggestions;
    return AppPageScaffold(
      eyebrow: _eyebrow,
      title: _title,
      actions: <Widget>[
        IconButton(
          tooltip: _historyTooltip,
          icon: const Icon(Icons.history),
          onPressed: () => context.push('/chat/history'),
        ),
      ],
      body: Column(
        children: <Widget>[
          _PanelHeader(
            panel: panel,
            isKid: isKid,
            toolCount: chat.toolTrace.length,
            busy: chat.isBusy,
            onPanelChanged: (value) => setState(() => _panel = value),
            onNewChat: _startNewChat,
          ),
          if (chat.error case final String message)
            _HistoryBanner(message: message, onRetry: _reloadHistory),
          Expanded(
            child: panel == _ChatPanel.chat
                ? _buildThread(chat, isKid, suggestions)
                : ChatToolsPanel(items: chat.toolTrace, isStreaming: chat.isStreaming),
          ),
          const VoiceSessionStrip(),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: ChatComposer(
              controller: _draft,
              suggestions: suggestions,
              busy: chat.isBusy,
              receipt: _receipt,
              receiptError: _receiptError,
              onAttachReceipt: _attachReceipt,
              onRemoveReceipt: _removeReceipt,
              onSubmit: _submit,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThread(ChatState chat, bool isKid, List<String> suggestions) {
    if (chat.isLoadingHistory) return const _HistoryLoading();
    final messages = chat.messages;
    if (messages.isEmpty) {
      return ChatEmptyState(isKid: isKid, suggestions: suggestions, onSuggestion: _setDraft);
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final bubble = messages[index];
        final isLast = index == messages.length - 1;
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: ChatMessageBubble(
            key: ValueKey<String>(bubble.id),
            bubble: bubble,
            disabled: chat.isBusy,
            onApprovalDecision: _decide,
            onRetry: bubble.isError && isLast ? _retry : null,
          ),
        );
      },
    );
  }

  /// Sends a queued handoff (a learn lesson, a goal plan) exactly once. It waits
  /// until the chat is idle, then starts a fresh conversation and sends the text.
  void _consumePending() {
    if (ref.read(chatControllerProvider).isBusy) return;
    final message = ref.read(pendingChatMessageProvider.notifier).take();
    if (message == null || message.trim().isEmpty) return;
    final controller = ref.read(chatControllerProvider.notifier);
    controller.startNewConversation();
    unawaited(controller.send(message, readAloud: ref.read(voiceRepliesProvider)));
  }

  void _startNewChat() {
    ref.read(chatControllerProvider.notifier).startNewConversation();
    _draft.clear();
    setState(() {
      _panel = _ChatPanel.chat;
      _receipt = null;
      _receiptError = null;
    });
  }

  void _submit() {
    final text = _draft.text.trim();
    if (text.isEmpty || ref.read(chatControllerProvider).isBusy) return;
    final receipt = _receipt;
    _draft.clear();
    setState(() {
      _receipt = null;
      _receiptError = null;
      _panel = _ChatPanel.chat;
    });
    unawaited(
      ref
          .read(chatControllerProvider.notifier)
          .send(
            text,
            receiptBase64: receipt?.base64,
            receiptFilename: receipt?.filename,
            receiptContentType: receipt?.contentType,
            readAloud: ref.read(voiceRepliesProvider),
          ),
    );
  }

  Future<void> _attachReceipt() async {
    final source = await chooseChatReceiptSource(context);
    if (source == null || !mounted) return;
    final pick = await pickChatReceipt(source);
    if (!mounted) return;
    final receipt = pick.receipt;
    if (receipt != null) {
      setState(() {
        _receipt = receipt;
        _receiptError = null;
      });
      if (_draft.text.trim().isEmpty) _setDraft(_receiptPrompt);
      return;
    }
    final error = pick.error;
    if (error != null) setState(() => _receiptError = error);
  }

  void _removeReceipt() => setState(() => _receipt = null);

  /// A card answered while a voice session is open is spoken by that session, so the
  /// answer is not read a second time here.
  void _decide(ChatApprovalRequest approval, bool approved) {
    final spokenBySession = ref.read(voiceSessionProvider).isOpen;
    unawaited(
      ref
          .read(chatControllerProvider.notifier)
          .approve(
            approval.approvalId,
            approved: approved,
            readAloud: ref.read(voiceRepliesProvider) && !spokenBySession,
          ),
    );
  }

  /// Reads a finished answer aloud, as the web's "Sesli oku" does for typed turns.
  void _readAloud(String bubbleId) {
    final bubble = _bubbleWithId(ref.read(chatControllerProvider).messages, bubbleId);
    if (bubble == null || bubble.isUser || bubble.isError || bubble.text.trim().isEmpty) {
      return;
    }
    unawaited(_playAnswer(bubble.id, bubble.text));
  }

  ChatBubble? _bubbleWithId(List<ChatBubble> messages, String id) {
    for (final bubble in messages) {
      if (bubble.id == id) return bubble;
    }
    return null;
  }

  Future<void> _playAnswer(String messageId, String text) async {
    try {
      await ref.read(ttsPlaybackProvider.notifier).playClip(messageId, text);
    } catch (error) {
      if (!mounted) return;
      showAppMessage(context, failureMessage(error, fallback: kTtsFailure), isError: true);
    }
  }

  void _retry() => unawaited(ref.read(chatControllerProvider.notifier).retryLast());

  void _reloadHistory() => unawaited(ref.read(chatControllerProvider.notifier).reloadHistory());

  void _setDraft(String text) {
    _draft.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _scrollToEnd({required bool animated}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final target = _scroll.position.maxScrollExtent;
      if (animated) {
        unawaited(
          _scroll.animateTo(
            target,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOut,
          ),
        );
      } else {
        _scroll.jumpTo(target);
      }
    });
  }
}

/// The panel switch ("Sohbet" / "Araç izi") and "Yeni sohbet".
class _PanelHeader extends StatelessWidget {
  const _PanelHeader({
    required this.panel,
    required this.isKid,
    required this.toolCount,
    required this.busy,
    required this.onPanelChanged,
    required this.onNewChat,
  });

  final _ChatPanel panel;
  final bool isKid;
  final int toolCount;
  final bool busy;
  final ValueChanged<_ChatPanel> onPanelChanged;
  final VoidCallback onNewChat;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: SegmentedButton<_ChatPanel>(
                showSelectedIcon: false,
                segments: <ButtonSegment<_ChatPanel>>[
                  const ButtonSegment<_ChatPanel>(
                    value: _ChatPanel.chat,
                    label: Text(_chatSegment),
                  ),
                  if (!isKid)
                    ButtonSegment<_ChatPanel>(
                      value: _ChatPanel.tools,
                      label: _ToolsSegmentLabel(count: toolCount),
                    ),
                ],
                selected: <_ChatPanel>{panel},
                onSelectionChanged: (selection) => onPanelChanged(selection.first),
              ),
            ),
          ),
          TextButton.icon(
            onPressed: busy ? null : onNewChat,
            icon: const Icon(Icons.add),
            label: const Text(_newChatLabel),
          ),
        ],
      ),
    );
  }
}

class _ToolsSegmentLabel extends StatelessWidget {
  const _ToolsSegmentLabel({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Text(_toolsSegment),
        if (count > 0) ...<Widget>[
          const SizedBox(width: 6),
          DecoratedBox(
            decoration: BoxDecoration(
              color: palette.background.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              child: Text('$count', style: Theme.of(context).textTheme.labelSmall),
            ),
          ),
        ],
      ],
    );
  }
}

class _HistoryBanner extends StatelessWidget {
  const _HistoryBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.destructive.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(palette.radius),
          border: Border.all(color: palette.destructive.withValues(alpha: 0.35)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
          child: Row(
            children: <Widget>[
              Expanded(child: Text(message, style: textTheme.bodyMedium)),
              TextButton(onPressed: onRetry, child: const Text(_retryLabel)),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryLoading extends StatelessWidget {
  const _HistoryLoading();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: ReceiptTape(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: palette.primary),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(_loadingCopy, style: Theme.of(context).textTheme.bodyMedium)),
          ],
        ),
      ),
    );
  }
}
