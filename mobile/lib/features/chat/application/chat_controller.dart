import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/models/chat_models.dart';
import 'package:cuzdan_kocu/core/models/json_readers.dart';
import 'package:cuzdan_kocu/features/chat/application/chat_labels.dart';
import 'package:cuzdan_kocu/features/chat/application/chat_state.dart';
import 'package:cuzdan_kocu/features/chat/application/chat_thread_mapper.dart';

export 'package:cuzdan_kocu/features/chat/application/chat_state.dart';

const String _streamFailure = 'Koç akışı kesildi, tekrar dener misin?';
const String _historyFailure = 'Son sohbetin yüklenemedi.';
const String _approvedText = 'Bu işlemi onaylıyorum.';
const String _rejectedText = 'Bu işlemi reddediyorum.';
const String _awaitingApproval = 'Kullanıcı onayı bekleniyor';

/// Koç tab controller. Sends turns through the chat stream, applies each event to
/// the thread and tool trace, and loads stored conversations. The active stream is
/// cancelled on dispose, on a new conversation and on a profile switch.
class ChatController extends Notifier<ChatState> {
  StreamSubscription<ChatEvent>? _subscription;
  Completer<void>? _activeStream;
  _ChatRequest? _lastRequest;
  String? _historyTarget;
  int _generation = 0;
  int _sequence = 0;
  bool _hasLoaded = false;

  @override
  ChatState build() {
    ref.onDispose(() => unawaited(_subscription?.cancel()));
    ref.listen<String?>(activeScopeProvider, (previous, next) {
      // The dashboard watches the scope, so a profile switch can fire inside its build.
      // Riverpod rejects state writes during a build, so the reset runs right after it.
      scheduleMicrotask(() {
        if (ref.mounted) _onScopeChanged(next);
      });
    });
    return const ChatState();
  }

  /// Sends a user message through `POST /api/chat/stream`.
  Future<void> send(
    String text, {
    String? receiptBase64,
    String? receiptFilename,
    String? receiptContentType,
    bool readAloud = false,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.isBusy) return;
    await _send(
      _ChatRequest(
        text: trimmed,
        receiptBase64: receiptBase64,
        receiptFilename: receiptFilename,
        receiptContentType: receiptContentType,
        readAloud: readAloud,
      ),
    );
  }

  /// Answers an approval card (`approval_id` + `approval_decision`).
  Future<void> approve(
    String approvalId, {
    required bool approved,
    bool readAloud = false,
  }) async {
    if (state.isBusy) return;
    final status = approved ? ChatApprovalStatus.approved : ChatApprovalStatus.rejected;
    state = state.copyWith(
      messages: [
        for (final bubble in state.messages) _applyApprovalStatus(bubble, approvalId, status),
      ],
    );
    await _send(
      _ChatRequest(
        text: approved ? _approvedText : _rejectedText,
        approvalId: approvalId,
        approvalDecision: approved ? 'approved' : 'rejected',
        readAloud: readAloud,
      ),
    );
  }

  /// Clears the thread and starts a new conversation on the next send.
  void startNewConversation() {
    _cancelActiveStream();
    _lastRequest = null;
    _hasLoaded = true;
    state = const ChatState();
  }

  /// Loads a stored conversation so the user can continue it.
  Future<void> resumeConversation(String conversationId) {
    _hasLoaded = true;
    return _loadThread(conversationId);
  }

  /// Loads the latest conversation the first time the Koç tab opens.
  Future<void> ensureLoaded() async {
    if (_hasLoaded) return;
    _hasLoaded = true;
    await _loadThread(null);
  }

  /// Retries the history load behind the inline banner.
  Future<void> reloadHistory() => _loadThread(_historyTarget);

  /// Re-sends the failed turn after dropping its error bubble and user bubble.
  Future<void> retryLast() async {
    final request = _lastRequest;
    final messages = state.messages;
    if (request == null || state.isBusy || messages.isEmpty || !messages.last.isError) {
      return;
    }
    var kept = messages.sublist(0, messages.length - 1);
    if (kept.isNotEmpty && kept.last.isUser) kept = kept.sublist(0, kept.length - 1);
    state = state.copyWith(messages: kept);
    await _send(request);
  }

  Future<void> _send(_ChatRequest request) {
    _lastRequest = request;
    final assistantId = _nextId();
    final generation = _generation;
    final done = Completer<void>();
    _activeStream = done;
    state = state.copyWith(
      messages: [
        ...state.messages,
        ChatBubble(id: _nextId(), isUser: true, text: request.text),
        ChatBubble(id: assistantId, isUser: false, text: '', isStreaming: true),
      ],
      isStreaming: true,
      clearError: true,
    );
    final events = ref
        .read(chatStreamClientProvider)
        .stream(
          ChatStreamRequest(
            message: request.text,
            conversationId: state.conversationId,
            receiptImageBase64: request.receiptBase64,
            receiptFilename: request.receiptFilename,
            receiptContentType: request.receiptContentType,
            approvalId: request.approvalId,
            approvalDecision: request.approvalDecision,
          ),
        );
    _subscription = events.listen(
      (event) {
        if (generation == _generation) _applyEvent(event, assistantId);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (generation == _generation) _failStream(assistantId, error);
        _completeStream(generation, done);
      },
      onDone: () {
        if (generation == _generation) _finishStream(assistantId, readAloud: request.readAloud);
        _completeStream(generation, done);
      },
      cancelOnError: true,
    );
    return done.future;
  }

  void _applyEvent(ChatEvent event, String assistantId) {
    switch (event) {
      case ChatMessageStartEvent():
        if (event.conversationId.isNotEmpty) {
          state = state.copyWith(conversationId: event.conversationId);
        }
      case ChatToolCallEvent():
        _addTrace(event.toolName, describeChatToolInput(event.input));
      case ChatToolResultEvent():
        _applyToolResult(event, assistantId);
      case ChatImageEvent():
        _addAttachments(assistantId, [
          ImageAttachment(imageUrl: event.imageUrl, altText: event.altText),
        ]);
      case ChatApprovalRequiredEvent():
        _showApproval(event, assistantId);
      case ChatDeltaEvent():
        _appendText(assistantId, event.content);
      case ChatDoneEvent():
        _updateBubble(assistantId, (bubble) => bubble.copyWith(isStreaming: false));
    }
  }

  void _applyToolResult(ChatToolResultEvent event, String assistantId) {
    final items = <ConversationAttachment>[
      ?chatChartAttachmentFromResult(event.result),
      ?chatReportAttachmentFromResult(event.result),
    ];
    if (items.isNotEmpty) _addAttachments(assistantId, items);
    _completeTrace(event.toolName, describeChatToolResult(event.toolName, event.result));
  }

  void _showApproval(ChatApprovalRequiredEvent event, String assistantId) {
    final approval = ChatApprovalRequest(
      approvalId: event.approvalId,
      toolName: event.toolName,
      actionLabel: event.actionLabel,
      summary: event.summary,
      details: event.details,
      input: event.input,
    );
    _updateBubble(assistantId, (bubble) => bubble.copyWith(approval: approval));
    _addTrace(event.toolName, _awaitingApproval);
  }

  void _appendText(String assistantId, String content) {
    _updateBubble(assistantId, (bubble) => bubble.copyWith(text: bubble.text + content));
  }

  void _addAttachments(String assistantId, List<ConversationAttachment> items) {
    _updateBubble(
      assistantId,
      (bubble) => bubble.copyWith(attachments: [...bubble.attachments, ...items]),
    );
  }

  void _updateBubble(String id, ChatBubble Function(ChatBubble bubble) update) {
    state = state.copyWith(
      messages: [for (final bubble in state.messages) bubble.id == id ? update(bubble) : bubble],
    );
  }

  void _addTrace(String name, String detail) {
    state = state.copyWith(
      toolTrace: [
        ChatTraceItem(id: _nextId(), name: name, status: ChatTraceStatus.running, detail: detail),
        ...state.toolTrace,
      ],
    );
  }

  /// Marks the newest running trace row for [name] as done, or adds a done row.
  void _completeTrace(String name, String detail) {
    final trace = [...state.toolTrace];
    final index = trace.indexWhere(
      (item) => item.name == name && item.status == ChatTraceStatus.running,
    );
    if (index == -1) {
      trace.insert(
        0,
        ChatTraceItem(id: _nextId(), name: name, status: ChatTraceStatus.done, detail: detail),
      );
    } else {
      trace[index] = trace[index].copyWith(status: ChatTraceStatus.done, detail: detail);
    }
    state = state.copyWith(toolTrace: trace);
  }

  /// A turn that asked for read-aloud names its finished answer. The chat screen plays it,
  /// so the chat never depends on the voice feature.
  void _finishStream(String assistantId, {required bool readAloud}) {
    _updateBubble(assistantId, (bubble) => bubble.copyWith(isStreaming: false));
    _lastRequest = null;
    state = state.copyWith(
      isStreaming: false,
      readAloudBubbleId: readAloud ? assistantId : null,
    );
  }

  void _failStream(String assistantId, Object error) {
    final message = error is ApiException ? error.message : _streamFailure;
    _updateBubble(
      assistantId,
      (bubble) => bubble.copyWith(text: message, isStreaming: false, isError: true),
    );
    state = state.copyWith(isStreaming: false);
  }

  void _completeStream(int generation, Completer<void> done) {
    if (generation == _generation) {
      _subscription = null;
      _activeStream = null;
    }
    if (!done.isCompleted) done.complete();
  }

  /// Stops the running turn: the stream is cancelled and its bubble settles.
  void _cancelActiveStream() {
    _generation++;
    final subscription = _subscription;
    final active = _activeStream;
    _subscription = null;
    _activeStream = null;
    unawaited(subscription?.cancel());
    if (active != null && !active.isCompleted) active.complete();
    if (state.isStreaming || state.messages.any((bubble) => bubble.isStreaming)) {
      state = state.copyWith(messages: _settledMessages(), isStreaming: false);
    }
  }

  List<ChatBubble> _settledMessages() => [
    for (final bubble in state.messages)
      bubble.isStreaming ? bubble.copyWith(isStreaming: false) : bubble,
  ];

  ChatBubble _applyApprovalStatus(ChatBubble bubble, String approvalId, ChatApprovalStatus status) {
    final approval = bubble.approval;
    if (approval == null || approval.approvalId != approvalId) return bubble;
    return bubble.copyWith(approval: approval.withStatus(status));
  }

  Future<void> _loadThread(String? conversationId) async {
    _cancelActiveStream();
    final generation = _generation;
    _historyTarget = conversationId;
    state = state.copyWith(isLoadingHistory: true, clearError: true);
    try {
      final target = conversationId ?? await _latestConversationId();
      if (generation != _generation) return;
      if (target == null) {
        state = const ChatState();
        return;
      }
      final thread = await _fetchThread(target);
      if (generation != _generation) return;
      state = ChatState(
        messages: chatBubblesFromHistory(thread),
        conversationId: thread.conversationId,
      );
    } on Object catch (error) {
      if (generation != _generation) return;
      final message = error is ApiException ? error.message : _historyFailure;
      state = state.copyWith(isLoadingHistory: false, error: message);
    }
  }

  /// The newest conversation id, or null when the account has no conversation yet.
  Future<String?> _latestConversationId() async {
    final raw = await ref
        .read(apiClientProvider)
        .getJson('/api/conversations', query: const <String, String>{'limit': '1'});
    if (raw is! List<dynamic>) return null;
    final items = raw
        .whereType<JsonMap>()
        .map(ConversationListItem.fromJson)
        .toList(growable: false);
    return items.isEmpty ? null : items.first.id;
  }

  Future<ConversationMessages> _fetchThread(String conversationId) async {
    final raw = await ref
        .read(apiClientProvider)
        .getJson('/api/conversations/${Uri.encodeComponent(conversationId)}/messages');
    if (raw is! JsonMap) throw FormatException(_historyFailure);
    return ConversationMessages.fromJson(raw);
  }

  void _onScopeChanged(String? scope) {
    final wasLoaded = _hasLoaded;
    _cancelActiveStream();
    _lastRequest = null;
    _hasLoaded = false;
    state = const ChatState();
    if (wasLoaded && scope != null) unawaited(ensureLoaded());
  }

  String _nextId() => 'chat-${++_sequence}';
}

/// A turn to send. Kept in memory only, so a failed turn can be retried; the
/// receipt base64 is never written to history or logs.
class _ChatRequest {
  const _ChatRequest({
    required this.text,
    this.receiptBase64,
    this.receiptFilename,
    this.receiptContentType,
    this.approvalId,
    this.approvalDecision,
    this.readAloud = false,
  });

  final String text;
  final String? receiptBase64;
  final String? receiptFilename;
  final String? receiptContentType;
  final String? approvalId;
  final String? approvalDecision;
  final bool readAloud;
}

final chatControllerProvider = NotifierProvider<ChatController, ChatState>(ChatController.new);
