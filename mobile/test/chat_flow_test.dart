import 'dart:async';

import 'package:cuzdan_kocu/core/sse.dart';
import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/local_state.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/chat/chat_page.dart';
import 'package:cuzdan_kocu/features/chat/chat_history_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const user = AuthUser(
  id: 'p',
  email: 'p@example.com',
  name: 'Ayşe',
  role: 'parent',
  financeLevel: 'beginner',
  isDemo: false,
);
const child = AuthUser(
  id: 'c',
  email: 'c@example.com',
  name: 'Elif',
  role: 'child',
  financeLevel: 'child',
  isDemo: false,
);

class ChatSession extends SessionController {
  @override
  SessionState build() =>
      const SessionState(user: user, token: 'parent', restoring: false);
  void switchChild() => state = state.copyWith(
    activeProfileUser: child,
    activeProfileToken: 'child',
  );
}

class FakeConversations extends ConversationService {
  FakeConversations()
    : super(ApiClient(SessionController(), tokenOverride: 'test'));
  int listCalls = 0;
  @override
  Future<List<ConversationListItem>> list({int? limit}) async {
    listCalls++;
    return [
      const ConversationListItem(
        id: 'old',
        startedAt: '2026-01-01',
        messageCount: 1,
      ),
    ];
  }

  @override
  Future<ConversationMessages> messages(String id) async =>
      ConversationMessages(
        conversationId: id,
        startedAt: '2026-01-01',
        messageCount: 2,
        messages: [
          const ConversationMessage(
            id: 'tool',
            role: 'tool',
            content: '',
            createdAt: '',
            attachments: [
              ConversationAttachment(
                type: 'report',
                reportId: 'r',
                downloadUrl: '/api/reports/r/download',
                filename: 'rapor.docx',
                title: 'Önceki rapor',
              ),
            ],
          ),
          const ConversationMessage(
            id: 'answer',
            role: 'assistant',
            content: 'Önceki yanıt',
            createdAt: '',
            attachments: [],
          ),
        ],
      );
}

class DelayedConversations extends FakeConversations {
  final first = Completer<ConversationMessages>();
  final second = Completer<ConversationMessages>();
  @override
  Future<List<ConversationListItem>> list({int? limit}) async => const [
    ConversationListItem(
      id: 'one',
      startedAt: '2026-01-01',
      messageCount: 1,
      preview: 'Birinci',
    ),
    ConversationListItem(
      id: 'two',
      startedAt: '2026-01-02',
      messageCount: 1,
      preview: 'İkinci',
    ),
  ];
  @override
  Future<ConversationMessages> messages(String id) =>
      id == 'one' ? first.future : second.future;
}

ConversationMessages thread(String id, String text) => ConversationMessages(
  conversationId: id,
  startedAt: '2026-01-01',
  messageCount: 1,
  messages: [
    ConversationMessage(
      id: id,
      role: 'assistant',
      content: text,
      createdAt: '',
      attachments: const [],
    ),
  ],
);

class FakeChatStream extends SseClient {
  FakeChatStream(this.requests, {this.incompleteApproval = false})
    : super('test');
  final List<Map<String, dynamic>> requests;
  final bool incompleteApproval;
  @override
  Stream<Map<String, dynamic>> stream(
    Uri uri,
    Map<String, dynamic> body,
  ) async* {
    requests.add(body);
    yield {
      'type': 'message_start',
      'conversation_id': 'new',
      'role': 'assistant',
    };
    if (body['approval_id'] == null) {
      yield {
        'type': 'approval_required',
        'approval_id': 'approval',
        'tool_name': 'create_saving_goal',
        'action_label': 'Hedef oluştur',
        'summary': 'Hedefi oluşturmak için onayın gerekli.',
        'details': <String>[],
        'input': <String, dynamic>{},
      };
      yield {'type': 'delta', 'content': 'Onayını bekliyorum.'};
    } else {
      if (incompleteApproval) return;
      yield {'type': 'delta', 'content': 'Hedef oluşturuldu.'};
    }
    yield {'type': 'done'};
  }
}

void main() {
  test('chat state is cleared when the active profile changes', () {
    final container = ProviderContainer(
      overrides: [sessionProvider.overrideWith(ChatSession.new)],
    );
    addTearDown(container.dispose);
    container
        .read(activeConversationIdProvider.notifier)
        .rememberActiveConversationId('parent-thread');
    container
        .read(pendingChatMessageProvider.notifier)
        .setPendingChatMessage(
          message: 'Özel soru',
          source: 'learn',
          startNew: true,
        );
    (container.read(sessionProvider.notifier) as ChatSession).switchChild();
    expect(container.read(activeConversationIdProvider), isNull);
    expect(container.read(pendingChatMessageProvider), isNull);
  });

  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets(
      'new lesson starts a fresh chat and approval continues at $size',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final conversations = FakeConversations();
        final requests = <Map<String, dynamic>>[];
        final container = ProviderContainer(
          overrides: [
            sessionProvider.overrideWith(ChatSession.new),
            conversationServiceProvider.overrideWithValue(conversations),
            sseClientFactoryProvider.overrideWithValue(
              (_) => FakeChatStream(requests),
            ),
          ],
        );
        container
            .read(pendingChatMessageProvider.notifier)
            .setPendingChatMessage(
              message: 'Faizi anlat',
              source: 'learn',
              startNew: true,
            );
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: Scaffold(body: ChatPage())),
          ),
        );
        await tester.pumpAndSettle();
        expect(conversations.listCalls, 0);
        expect(requests.single['conversation_id'], isNull);
        expect(requests.single['message'], 'Faizi anlat');
        expect(
          find.text('Onayını bekliyorum.', findRichText: true),
          findsOneWidget,
        );
        await tester.ensureVisible(find.text('Onayla'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Onayla'));
        await tester.pumpAndSettle();
        expect(requests.length, 2);
        expect(requests.last['conversation_id'], 'new');
        expect(requests.last['approval_id'], 'approval');
        expect(requests.last['approval_decision'], 'approved');
        expect(
          find.text('Hedef oluşturuldu.', findRichText: true),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        container.dispose();
      },
    );
  }

  testWidgets('chat history restores tool attachments', (tester) async {
    final conversations = FakeConversations();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(ChatSession.new),
          conversationServiceProvider.overrideWithValue(conversations),
        ],
        child: const MaterialApp(home: Scaffold(body: ChatPage())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Önceki yanıt', findRichText: true), findsOneWidget);
    expect(find.text('Önceki rapor'), findsOneWidget);
  });
  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets(
      'history opens a full-width thread and its attachments at $size',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sessionProvider.overrideWith(ChatSession.new),
              conversationServiceProvider.overrideWithValue(
                FakeConversations(),
              ),
            ],
            child: const MaterialApp(home: Scaffold(body: ChatHistoryPage())),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ListTile), findsOneWidget);
        await tester.tap(find.byType(ListTile));
        await tester.pumpAndSettle();
        expect(find.text('Önceki rapor'), findsOneWidget);
        expect(find.byTooltip('Bu sohbeti sürdür'), findsOneWidget);
        expect(find.byTooltip('Sohbet listesine dön'), findsOneWidget);
        await tester.tap(find.byTooltip('Sohbet listesine dön'));
        await tester.pumpAndSettle();
        expect(find.byType(ListTile), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('interrupted approval is not shown as completed', (tester) async {
    final requests = <Map<String, dynamic>>[];
    final container = ProviderContainer(
      overrides: [
        sessionProvider.overrideWith(ChatSession.new),
        conversationServiceProvider.overrideWithValue(FakeConversations()),
        sseClientFactoryProvider.overrideWithValue(
          (_) => FakeChatStream(requests, incompleteApproval: true),
        ),
      ],
    );
    container
        .read(pendingChatMessageProvider.notifier)
        .setPendingChatMessage(
          message: 'Faizi anlat',
          source: 'learn',
          startNew: true,
        );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: ChatPage())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Onayla'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Onayla'));
    await tester.pumpAndSettle();
    expect(find.text('Sonuç doğrulanamadı'), findsOneWidget);
    expect(find.text('Onaylandı'), findsNothing);
    expect(find.textContaining('İşlemin durumunu'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
  });

  testWidgets('late history responses do not replace the selected thread', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final conversations = DelayedConversations();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(ChatSession.new),
          conversationServiceProvider.overrideWithValue(conversations),
        ],
        child: const MaterialApp(home: Scaffold(body: ChatHistoryPage())),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.tap(find.textContaining('İkinci'));
    await tester.pump();
    conversations.second.complete(thread('two', 'İkinci yanıt'));
    await tester.pumpAndSettle();
    expect(find.text('İkinci yanıt', findRichText: true), findsOneWidget);
    conversations.first.complete(thread('one', 'Eski yanıt'));
    await tester.pumpAndSettle();
    expect(find.text('İkinci yanıt', findRichText: true), findsOneWidget);
    expect(find.text('Eski yanıt', findRichText: true), findsNothing);
  });
}
