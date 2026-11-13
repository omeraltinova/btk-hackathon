import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cuzdan_kocu/core/api/chat_stream_client.dart';
import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/models/chat_models.dart';
import 'package:cuzdan_kocu/features/chat/application/chat_controller.dart';

/// Answers every turn with the same two-part reply, without touching the network.
class _ScriptedChatStream extends ChatStreamClient {
  _ScriptedChatStream()
    : super(
        baseUrl: 'http://localhost',
        tokenProvider: ({required bool useActiveProfile}) async => null,
      );

  @override
  Stream<ChatEvent> stream(ChatStreamRequest request) => Stream<ChatEvent>.fromIterable(
    const <ChatEvent>[
      ChatMessageStartEvent(conversationId: 'conv-1'),
      ChatDeltaEvent(conversationId: 'conv-1', content: 'Market harcaman 702 ₺.'),
      ChatDoneEvent(conversationId: 'conv-1'),
    ],
  );
}

ProviderContainer _container() {
  final container = ProviderContainer(
    overrides: [
      activeScopeProvider.overrideWithValue(null),
      chatStreamClientProvider.overrideWithValue(_ScriptedChatStream()),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('a turn that asks for read-aloud names its finished answer', () async {
    final container = _container();
    await container
        .read(chatControllerProvider.notifier)
        .send('Market harcamam ne kadar?', readAloud: true);

    final state = container.read(chatControllerProvider);
    final answer = state.messages.last;
    expect(answer.isUser, isFalse);
    expect(answer.text, 'Market harcaman 702 ₺.');
    expect(state.readAloudBubbleId, answer.id);
  });

  test('a turn without read-aloud does not name an answer', () async {
    final container = _container();
    await container.read(chatControllerProvider.notifier).send('Merhaba');

    expect(container.read(chatControllerProvider).readAloudBubbleId, isNull);
  });

  test('a later turn without read-aloud keeps the earlier spoken answer', () async {
    final container = _container();
    final chat = container.read(chatControllerProvider.notifier);
    await chat.send('İlk soru', readAloud: true);
    final spoken = container.read(chatControllerProvider).readAloudBubbleId;

    await chat.send('İkinci soru');

    final state = container.read(chatControllerProvider);
    expect(spoken, isNotNull);
    expect(state.readAloudBubbleId, spoken);
    expect(state.messages.last.id, isNot(spoken));
  });

  test('an approval answer carries the read-aloud flag of its turn', () async {
    final container = _container();
    final chat = container.read(chatControllerProvider.notifier);
    await chat.approve('approval-1', approved: true, readAloud: true);

    final state = container.read(chatControllerProvider);
    expect(state.readAloudBubbleId, state.messages.last.id);
  });
}
