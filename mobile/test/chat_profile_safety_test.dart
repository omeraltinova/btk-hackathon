import 'dart:async';

import 'package:cuzdan_kocu/core/sse.dart';
import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/local_state.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/chat/chat_history_page.dart';
import 'package:cuzdan_kocu/features/chat/chat_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_flow_test.dart' as fake;

ConversationListItem item(String id, String label) => ConversationListItem(
  id: id,
  startedAt: '2026-01-01',
  messageCount: 1,
  preview: label,
);

class QueuedConversations extends ConversationService {
  QueuedConversations()
    : super(ApiClient(SessionController(), tokenOverride: 'unused'));
  final requests = <Completer<List<ConversationListItem>>>[];
  final loaded = <String>[];
  final deleted = <String>[];
  @override
  Future<List<ConversationListItem>> list({int? limit}) {
    final request = Completer<List<ConversationListItem>>();
    requests.add(request);
    return request.future;
  }

  @override
  Future<ConversationMessages> messages(String id) async {
    loaded.add(id);
    return fake.thread(id, '$id yanıtı');
  }

  @override
  Future<void> delete(String id) async => deleted.add(id);
}

class QueuedDetails extends ConversationService {
  QueuedDetails()
    : super(ApiClient(SessionController(), tokenOverride: 'unused'));
  final requests = <Completer<ConversationMessages>>[];
  @override
  Future<List<ConversationListItem>> list({int? limit}) async => [
    item('same', 'Sohbet'),
  ];
  @override
  Future<ConversationMessages> messages(String id) {
    final request = Completer<ConversationMessages>();
    requests.add(request);
    return request.future;
  }
}

class LateStream extends SseClient {
  LateStream() : super('token');
  final events = StreamController<Map<String, dynamic>>();
  var aborted = false;
  @override
  Stream<Map<String, dynamic>> stream(Uri uri, Map<String, dynamic> body) =>
      events.stream;
  @override
  void abort() {
    aborted = true;
  }
}

ProviderContainer setup(
  QueuedConversations conversations, {
  LateStream? stream,
}) => ProviderContainer(
  overrides: [
    sessionProvider.overrideWith(fake.ChatSession.new),
    conversationServiceProvider.overrideWithValue(conversations),
    if (stream != null)
      sseClientFactoryProvider.overrideWithValue((_) => stream),
  ],
);

Widget app(ProviderContainer container, Widget page) =>
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(home: Scaffold(body: page)),
    );

void main() {
  for (final history in [false, true]) {
    testWidgets(
      'late old-profile ${history ? 'history' : 'chat'} list is ignored',
      (tester) async {
        final service = QueuedConversations();
        final container = setup(service);
        addTearDown(container.dispose);
        await tester.pumpWidget(
          app(container, history ? const ChatHistoryPage() : const ChatPage()),
        );
        await tester.pump();
        expect(service.requests, hasLength(1));
        (container.read(sessionProvider.notifier) as fake.ChatSession)
            .switchChild();
        await tester.pump();
        expect(service.requests, hasLength(2));
        service.requests[1].complete([item('child', 'Çocuk sohbeti')]);
        await tester.pumpAndSettle();
        if (history) {
          expect(find.textContaining('Çocuk sohbeti'), findsOneWidget);
        } else {
          expect(find.text('child yanıtı', findRichText: true), findsOneWidget);
        }
        service.requests[0].complete([item('parent', 'Ebeveyn sohbeti')]);
        await tester.pumpAndSettle();
        expect(service.loaded, isNot(contains('parent')));
        expect(find.textContaining('Ebeveyn sohbeti'), findsNothing);
        expect(find.text('parent yanıtı', findRichText: true), findsNothing);
        if (!history) {
          expect(container.read(activeConversationIdProvider), 'child');
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  for (final history in [false, true]) {
    testWidgets(
      'late old-profile ${history ? 'history' : 'chat'} detail is ignored even with the same id',
      (tester) async {
        final service = QueuedDetails();
        final container = ProviderContainer(
          overrides: [
            sessionProvider.overrideWith(fake.ChatSession.new),
            conversationServiceProvider.overrideWithValue(service),
          ],
        );
        addTearDown(container.dispose);
        await tester.pumpWidget(
          app(container, history ? const ChatHistoryPage() : const ChatPage()),
        );
        await tester.pump();
        expect(service.requests, hasLength(1));
        (container.read(sessionProvider.notifier) as fake.ChatSession)
            .switchChild();
        await tester.pump();
        await tester.pump();
        expect(service.requests, hasLength(2));
        service.requests.last.complete(fake.thread('same', 'Çocuk yanıtı'));
        await tester.pumpAndSettle();
        expect(find.text('Çocuk yanıtı', findRichText: true), findsOneWidget);
        service.requests.first.complete(fake.thread('same', 'Ebeveyn yanıtı'));
        await tester.pumpAndSettle();
        expect(find.text('Çocuk yanıtı', findRichText: true), findsOneWidget);
        expect(find.text('Ebeveyn yanıtı', findRichText: true), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('history delete confirmation closes when the profile changes', (
    tester,
  ) async {
    final service = QueuedConversations();
    final container = setup(service);
    addTearDown(container.dispose);
    await tester.pumpWidget(app(container, const ChatHistoryPage()));
    await tester.pump();
    service.requests.first.complete([item('parent', 'Ebeveyn sohbeti')]);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sohbeti sil'));
    await tester.pumpAndSettle();
    expect(
      find.text('Bu sohbeti kalıcı olarak silmek istediğine emin misin?'),
      findsOneWidget,
    );
    (container.read(sessionProvider.notifier) as fake.ChatSession)
        .switchChild();
    await tester.pump();
    service.requests.last.complete([]);
    await tester.pumpAndSettle();
    expect(
      find.text('Bu sohbeti kalıcı olarak silmek istediğine emin misin?'),
      findsNothing,
    );
    expect(service.deleted, isEmpty);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'old stream cannot write messages or conversation id after switch',
    (tester) async {
      final service = QueuedConversations();
      final stream = LateStream();
      final container = setup(service, stream: stream);
      addTearDown(container.dispose);
      container
          .read(pendingChatMessageProvider.notifier)
          .setPendingChatMessage(
            message: 'Eski soru',
            source: 'learn',
            startNew: true,
          );
      await tester.pumpWidget(app(container, const ChatPage()));
      await tester.pump();
      await tester.pump();
      expect(find.text('Eski soru', findRichText: true), findsOneWidget);
      (container.read(sessionProvider.notifier) as fake.ChatSession)
          .switchChild();
      await tester.pump();
      expect(stream.aborted, isTrue);
      expect(find.text('Eski soru', findRichText: true), findsNothing);
      service.requests.single.complete([]);
      await tester.pump();
      stream.events.add({
        'type': 'message_start',
        'conversation_id': 'old-parent',
      });
      stream.events.add({'type': 'delta', 'content': 'Gizli eski yanıt'});
      stream.events.add({'type': 'done'});
      await stream.events.close();
      await tester.pumpAndSettle();
      expect(find.text('Gizli eski yanıt', findRichText: true), findsNothing);
      expect(container.read(activeConversationIdProvider), isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
