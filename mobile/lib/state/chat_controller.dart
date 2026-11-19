import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cuzdan_kocu/core/network/api_error.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/models/chat_models.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

class PendingReceiptAttachment {
  const PendingReceiptAttachment({
    required this.filename,
    required this.contentType,
    required this.base64Data,
  });

  final String filename;
  final String contentType;
  final String base64Data;
}

class ChatState {
  const ChatState({
    this.conversationId,
    this.messages = const <ChatMessageItem>[],
    this.toolTrace = const <ToolTraceItem>[],
    this.isHydrating = false,
    this.isStreaming = false,
    this.historyError,
    this.streamError,
    this.pendingReceipt,
  });

  final String? conversationId;
  final List<ChatMessageItem> messages;
  final List<ToolTraceItem> toolTrace;
  final bool isHydrating;
  final bool isStreaming;
  final String? historyError;
  final String? streamError;
  final PendingReceiptAttachment? pendingReceipt;

  bool get hasPendingApproval => messages.any(
    (m) => m.approval != null && m.approval!.status == 'pending',
  );

  ChatState copyWith({
    String? conversationId,
    bool clearConversationId = false,
    List<ChatMessageItem>? messages,
    List<ToolTraceItem>? toolTrace,
    bool? isHydrating,
    bool? isStreaming,
    String? historyError,
    bool clearHistoryError = false,
    String? streamError,
    bool clearStreamError = false,
    PendingReceiptAttachment? pendingReceipt,
    bool clearPendingReceipt = false,
  }) {
    return ChatState(
      conversationId: clearConversationId
          ? null
          : (conversationId ?? this.conversationId),
      messages: messages ?? this.messages,
      toolTrace: toolTrace ?? this.toolTrace,
      isHydrating: isHydrating ?? this.isHydrating,
      isStreaming: isStreaming ?? this.isStreaming,
      historyError: clearHistoryError
          ? null
          : (historyError ?? this.historyError),
      streamError: clearStreamError ? null : (streamError ?? this.streamError),
      pendingReceipt: clearPendingReceipt
          ? null
          : (pendingReceipt ?? this.pendingReceipt),
    );
  }
}

class ChatNotifier extends Notifier<ChatState> {
  http.Client? _activeStreamClient;
  int _idCounter = 0;

  String _nextId(String prefix) {
    _idCounter += 1;
    return '$prefix-${DateTime.now().millisecondsSinceEpoch}-$_idCounter';
  }

  @override
  ChatState build() {
    ref.onDispose(() {
      _activeStreamClient?.close();
      _activeStreamClient = null;
    });

    final auth = ref.watch(authProvider);
    if (auth.isAuthenticated) {
      Future<void>.microtask(hydrate);
    }
    return const ChatState();
  }

  Future<void> hydrate() async {
    if (!ref.read(authProvider).isAuthenticated) return;
    final store = ref.read(localStoreProvider);
    final pending = store.readPendingChatMessage();

    if (pending != null && pending.startNew) {
      await store.clearActiveConversationId();
      state = const ChatState();
      await consumePendingMessageIfAny();
      return;
    }

    state = state.copyWith(isHydrating: true, clearHistoryError: true);
    try {
      var targetId = store.readActiveConversationId();
      final api = ref.read(apiClientProvider);

      if (targetId == null || targetId.isEmpty) {
        final rawList = await api.getJson(
          '/api/conversations',
          queryParameters: const {'limit': '1'},
        );
        final list = (rawList as List<dynamic>? ?? const <dynamic>[])
            .map(
              (e) => ConversationListItem.fromJson(e as Map<String, dynamic>),
            )
            .toList();
        targetId = list.isNotEmpty ? list.first.id : null;
      }

      if (targetId == null) {
        state = state.copyWith(
          clearConversationId: true,
          messages: const <ChatMessageItem>[],
          toolTrace: const <ToolTraceItem>[],
          isHydrating: false,
        );
        await consumePendingMessageIfAny();
        return;
      }

      final rawThread = await api.getJson(
        '/api/conversations/$targetId/messages',
      );
      final thread = ConversationMessagesModel.fromJson(
        rawThread as Map<String, dynamic>,
      );
      await store.writeActiveConversationId(thread.conversationId);

      state = state.copyWith(
        conversationId: thread.conversationId,
        messages: _messagesFromThread(thread),
        toolTrace: const <ToolTraceItem>[],
        isHydrating: false,
      );
      await consumePendingMessageIfAny();
    } catch (_) {
      state = state.copyWith(
        isHydrating: false,
        historyError: 'Son sohbetin yüklenemedi.',
      );
    }
  }

  /// Reconstructs `/chat` message bubbles from stored history: attaches any
  /// intermediate `tool` message attachments (charts/images/reports) onto the
  /// following `assistant` bubble, matching `ChatStream.tsx`.
  List<ChatMessageItem> _messagesFromThread(ConversationMessagesModel thread) {
    final result = <ChatMessageItem>[];
    final pendingAttachments = <ChatAttachmentItem>[];

    for (final msg in thread.messages) {
      if (msg.role == 'tool') {
        pendingAttachments.addAll(msg.attachments);
        continue;
      }
      if (msg.role == 'assistant') {
        final combined = <ChatAttachmentItem>[
          ...pendingAttachments,
          ...msg.attachments,
        ];
        pendingAttachments.clear();
        result.add(
          ChatMessageItem(
            id: msg.id,
            role: 'assistant',
            content: msg.content,
            attachments: combined,
          ),
        );
      } else if (msg.role == 'user') {
        result.add(
          ChatMessageItem(id: msg.id, role: 'user', content: msg.content),
        );
      }
    }
    return result;
  }

  Future<void> consumePendingMessageIfAny() async {
    if (state.isStreaming || state.isHydrating) return;
    final store = ref.read(localStoreProvider);
    final pending = store.readPendingChatMessage();
    if (pending == null) return;
    await store.clearPendingChatMessage();
    await sendMessage(pending.message, resetConversation: pending.startNew);
  }

  Future<void> resumeConversation(String conversationId) async {
    abortActiveStream();
    await ref
        .read(localStoreProvider)
        .writeActiveConversationId(conversationId);
    await hydrate();
  }

  Future<void> startNewConversation() async {
    abortActiveStream();
    await ref.read(localStoreProvider).clearActiveConversationId();
    state = const ChatState();
  }

  void attachReceipt({
    required Uint8List bytes,
    required String filename,
    required String contentType,
  }) {
    state = state.copyWith(
      pendingReceipt: PendingReceiptAttachment(
        filename: filename,
        contentType: contentType,
        base64Data: base64Encode(bytes),
      ),
    );
  }

  void clearPendingReceipt() {
    state = state.copyWith(clearPendingReceipt: true);
  }

  void abortActiveStream() {
    _activeStreamClient?.close();
    _activeStreamClient = null;
    if (state.isStreaming) {
      state = state.copyWith(
        isStreaming: false,
        messages: state.messages
            .map((m) => m.isStreaming ? m.copyWith(isStreaming: false) : m)
            .toList(),
      );
    }
  }

  /// Streams a chat turn (regular text, optional receipt image, or approval
  /// decision) and returns the final assistant text + whether an approval card
  /// arrived during this turn (used by Voice Chat).
  Future<({String assistantText, bool approvalRequired})> sendMessage(
    String rawMessage, {
    bool resetConversation = false,
    String? approvalId,
    String? approvalDecision,
    void Function(String delta)? onDelta,
  }) async {
    final trimmed = rawMessage.trim();
    if (trimmed.isEmpty) {
      return (assistantText: '', approvalRequired: false);
    }

    abortActiveStream();

    final effectiveConvId = resetConversation ? null : state.conversationId;
    final receipt = state.pendingReceipt;

    final userMsgId = _nextId('user');
    final assistantMsgId = _nextId('assistant');

    final nextMessages = <ChatMessageItem>[
      if (!resetConversation) ...state.messages,
      ChatMessageItem(id: userMsgId, role: 'user', content: trimmed),
      ChatMessageItem(
        id: assistantMsgId,
        role: 'assistant',
        content: '',
        isStreaming: true,
      ),
    ];

    state = state.copyWith(
      conversationId: effectiveConvId,
      clearConversationId: resetConversation,
      messages: nextMessages,
      toolTrace: resetConversation ? const <ToolTraceItem>[] : state.toolTrace,
      isStreaming: true,
      clearStreamError: true,
      clearPendingReceipt: true,
    );

    final payload = <String, dynamic>{
      'message': trimmed,
      'conversation_id': ?effectiveConvId,
      if (receipt != null) ...<String, dynamic>{
        'receipt_image_base64': receipt.base64Data,
        'receipt_filename': receipt.filename,
        'receipt_content_type': receipt.contentType,
      },
      'approval_id': ?approvalId,
      'approval_decision': ?approvalDecision,
    };

    final streamClient = http.Client();
    _activeStreamClient = streamClient;
    final textBuffer = StringBuffer();
    var approvalTriggered = false;

    try {
      final api = ref.read(apiClientProvider);
      await for (final event in api.streamChat(
        payload,
        streamClient: streamClient,
      )) {
        switch (event) {
          case ChatMessageStartEvent():
            await ref
                .read(localStoreProvider)
                .writeActiveConversationId(event.conversationId);
            state = state.copyWith(conversationId: event.conversationId);

          case ChatToolCallEvent():
            final item = ToolTraceItem(
              id: _nextId('trace'),
              name: event.toolName,
              status: 'running',
              detail: describeToolInput(event.input),
            );
            state = state.copyWith(
              conversationId: event.conversationId,
              toolTrace: <ToolTraceItem>[item, ...state.toolTrace],
            );

          case ChatToolResultEvent():
            final newAttachments = <ChatAttachmentItem>[];
            final chart = ChatChartSpec.tryExtract(event.result);
            if (chart != null) {
              newAttachments.add(
                ChatChartAttachment(id: _nextId('chart'), spec: chart),
              );
            }
            final report = ChatReportAttachment.tryFromToolResult(
              _nextId('report'),
              event.result,
            );
            if (report != null) {
              newAttachments.add(report);
            }

            final detail = describeToolResult(event.toolName, event.result);
            final updatedTrace = _markToolDone(
              state.toolTrace,
              event.toolName,
              detail,
            );
            state = state.copyWith(
              conversationId: event.conversationId,
              toolTrace: updatedTrace,
              messages: newAttachments.isEmpty
                  ? state.messages
                  : _updateMessage(
                      state.messages,
                      assistantMsgId,
                      (m) => m.copyWith(
                        attachments: <ChatAttachmentItem>[
                          ...m.attachments,
                          ...newAttachments,
                        ],
                      ),
                    ),
            );

          case ChatImageEvent():
            final img = ChatImageAttachment(
              id: _nextId('img'),
              imageUrl: event.imageUrl,
              altText: event.altText,
            );
            state = state.copyWith(
              conversationId: event.conversationId,
              messages: _updateMessage(
                state.messages,
                assistantMsgId,
                (m) => m.copyWith(
                  attachments: <ChatAttachmentItem>[...m.attachments, img],
                ),
              ),
            );

          case ChatApprovalRequiredEvent():
            approvalTriggered = true;
            final approval = ApprovalRequestItem(
              approvalId: event.approvalId,
              toolName: event.toolName,
              actionLabel: event.actionLabel,
              summary: event.summary,
              details: event.details,
              input: event.input,
            );
            final traceItem = ToolTraceItem(
              id: _nextId('approval-trace'),
              name: event.toolName,
              status: 'running',
              detail: 'Kullanıcı onayı bekleniyor',
            );
            state = state.copyWith(
              conversationId: event.conversationId,
              toolTrace: <ToolTraceItem>[traceItem, ...state.toolTrace],
              messages: _updateMessage(
                state.messages,
                assistantMsgId,
                (m) => m.copyWith(approval: approval),
              ),
            );

          case ChatDeltaEvent():
            textBuffer.write(event.content);
            onDelta?.call(event.content);
            state = state.copyWith(
              conversationId: event.conversationId,
              messages: _updateMessage(
                state.messages,
                assistantMsgId,
                (m) => m.copyWith(content: m.content + event.content),
              ),
            );

          case ChatDoneEvent():
            state = state.copyWith(
              conversationId: event.conversationId,
              isStreaming: false,
              messages: _updateMessage(
                state.messages,
                assistantMsgId,
                (m) => m.copyWith(isStreaming: false),
              ),
            );
        }
      }

      if (state.isStreaming) {
        state = state.copyWith(
          isStreaming: false,
          messages: _updateMessage(
            state.messages,
            assistantMsgId,
            (m) => m.copyWith(isStreaming: false),
          ),
        );
      }

      return (
        assistantText: textBuffer.toString().trim(),
        approvalRequired: approvalTriggered,
      );
    } on ApiError catch (err) {
      final fallbackText = textBuffer.isEmpty
          ? err.detail
          : textBuffer.toString();
      state = state.copyWith(
        isStreaming: false,
        streamError: err.detail,
        messages: _updateMessage(
          state.messages,
          assistantMsgId,
          (m) => m.copyWith(content: fallbackText, isStreaming: false),
        ),
      );
      return (assistantText: '', approvalRequired: false);
    } catch (_) {
      const msg = 'Koç akışı kesildi, tekrar dener misin?';
      final fallbackText = textBuffer.isEmpty ? msg : textBuffer.toString();
      state = state.copyWith(
        isStreaming: false,
        streamError: msg,
        messages: _updateMessage(
          state.messages,
          assistantMsgId,
          (m) => m.copyWith(content: fallbackText, isStreaming: false),
        ),
      );
      return (assistantText: '', approvalRequired: false);
    } finally {
      if (identical(_activeStreamClient, streamClient)) {
        _activeStreamClient = null;
      }
      streamClient.close();
    }
  }

  Future<({String assistantText, bool approvalRequired})> decideApproval({
    required String approvalId,
    required bool approved,
  }) async {
    final decision = approved ? 'approved' : 'rejected';
    state = state.copyWith(
      messages: state.messages.map((m) {
        if (m.approval?.approvalId == approvalId) {
          return m.copyWith(approval: m.approval!.copyWith(status: decision));
        }
        return m;
      }).toList(),
    );
    return sendMessage(
      approved ? 'Bu işlemi onaylıyorum.' : 'Bu işlemi reddediyorum.',
      approvalId: approvalId,
      approvalDecision: decision,
    );
  }

  List<ChatMessageItem> _updateMessage(
    List<ChatMessageItem> list,
    String id,
    ChatMessageItem Function(ChatMessageItem) transform,
  ) {
    return list.map((m) => m.id == id ? transform(m) : m).toList();
  }

  List<ToolTraceItem> _markToolDone(
    List<ToolTraceItem> trace,
    String toolName,
    String detail,
  ) {
    final idx = trace.indexWhere(
      (t) => t.name == toolName && t.status == 'running',
    );
    if (idx == -1) {
      return <ToolTraceItem>[
        ToolTraceItem(
          id: _nextId('trace-done'),
          name: toolName,
          status: 'done',
          detail: detail,
        ),
        ...trace,
      ];
    }
    final next = List<ToolTraceItem>.from(trace);
    next[idx] = next[idx].copyWith(status: 'done', detail: detail);
    return next;
  }

  /// Matches `describeToolInput()` in `ChatStream.tsx`.
  static String describeToolInput(Map<String, dynamic> input) {
    if (input.containsKey('chart_type')) {
      final chartType = input['chart_type'];
      final label = switch (chartType) {
        'pie' => 'Pasta grafik',
        'monthly' => 'Aylık trend',
        _ => 'Çubuk grafik',
      };
      return '$label / son ${input['days'] ?? 30} gün';
    }
    if (input.containsKey('category') || input.containsKey('days')) {
      return '${input['category'] ?? 'Tüm kategoriler'} / son ${input['days'] ?? 30} gün';
    }
    if (input.containsKey('only_active')) return 'Aktif kayıtlar';
    if (input.containsKey('status')) {
      return input['status'] == 'all' ? 'Tüm hedefler' : 'Aktif hedefler';
    }
    if (input.containsKey('filename')) return '${input['filename']}';
    if (input.containsKey('concept')) return '${input['concept']}';
    if (input.containsKey('scenario')) return 'Senaryo simülasyonu';
    return 'Güvenli oturum kapsamı';
  }

  /// Matches `describeToolResult()` in `ChatStream.tsx`.
  static String describeToolResult(
    String toolName,
    Map<String, dynamic> result,
  ) {
    switch (toolName) {
      case 'get_spending':
        return "${result['total_amount_formatted'] ?? '0,00 ₺'} / ${result['transaction_count'] ?? 0} işlem";
      case 'get_subscriptions':
        final net =
            result['monthly_net_total_formatted'] ??
            result['monthly_total_formatted'] ??
            '0,00 ₺';
        final inc = result['monthly_income_total_formatted'] ?? '0,00 ₺';
        final exp = result['monthly_expense_total_formatted'] ?? '0,00 ₺';
        return '$net net / gelir $inc / gider $exp / ${result['count'] ?? 0} kayıt';
      case 'analyze_receipt':
        final merchant = result['merchant'] ?? 'Fiş';
        final amount = result['amount']?.toString();
        if (amount != null && amount.isNotEmpty) {
          return '$merchant / ${formatKurus(amountToKurus(amount))}';
        }
        return '$merchant';
      case 'explain_concept':
        return 'Çocuk dostu açıklama';
      case 'simulate_scenario':
        return 'Simülasyon hazır';
      case 'visualize_spending':
        return "Grafik hazır / ${result['total_amount_formatted'] ?? '0,00 ₺'}";
      case 'get_saving_goals':
        return '${result['count'] ?? 0} hedef';
      case 'visualize_saving_goals':
        return 'Hedef grafiği hazır / ${result['count'] ?? 0} hedef';
      case 'get_user_memory':
        return '${result['count'] ?? 0} hafıza kaydı';
      case 'illustrate_concept':
        return result['image_url'] is String
            ? 'Görsel hazır'
            : 'Görsel hazırlanamadı';
      case 'generate_monthly_report':
        return result['download_url'] is String
            ? 'Rapor hazır'
            : 'Rapor oluşturulamadı';
      default:
        return 'Sonuç alındı';
    }
  }
}

final chatProvider = NotifierProvider<ChatNotifier, ChatState>(
  ChatNotifier.new,
);
