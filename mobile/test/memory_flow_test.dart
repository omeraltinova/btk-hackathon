import 'dart:async';

import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/account/memory_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const parent = AuthUser(
  id: 'parent',
  email: 'p@example.com',
  name: 'Ayşe',
  role: 'parent',
  financeLevel: 'beginner',
  isDemo: false,
);
const child = AuthUser(
  id: 'child',
  email: 'c@example.com',
  name: 'Elif',
  role: 'child',
  financeLevel: 'child',
  isDemo: false,
);
const entry = MemoryEntry(
  key: 'not_çay?1',
  value: {'text': 'Çayı severim'},
  createdAt: '2026-01-01T00:00:00Z',
  updatedAt: '2026-01-01T00:00:00Z',
);

class TestSession extends SessionController {
  @override
  SessionState build() =>
      const SessionState(user: parent, token: 'parent-token', restoring: false);
  void switchToChild() => state = state.copyWith(
    activeProfileUser: child,
    activeProfileToken: 'child-token',
  );
}

class FakeMemory extends MemoryService {
  FakeMemory() : super(ApiClient(SessionController(), tokenOverride: 'unused'));
  final pending = <Completer<List<MemoryEntry>>>[];
  final deleted = <String>[];
  @override
  Future<List<MemoryEntry>> list() {
    final completer = Completer<List<MemoryEntry>>();
    pending.add(completer);
    return completer.future;
  }

  @override
  Future<void> delete(String key) async => deleted.add(key);
}

class RecordingApi extends ApiClient {
  RecordingApi() : super(SessionController(), tokenOverride: 'unused');
  String? path;
  @override
  Future<void> delete(String path, {Object? body, bool silent = false}) async {
    this.path = path;
  }
}

void main() {
  test('memory key is encoded as one URL component', () async {
    final api = RecordingApi();
    await MemoryService(api).delete('not_çay?1');
    expect(api.path, '/api/memory/not_%C3%A7ay%3F1');
  });
  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('memory entries can be read and deleted at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final memory = FakeMemory();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith(TestSession.new),
            memoryServiceProvider.overrideWithValue(memory),
          ],
          child: const MaterialApp(home: Scaffold(body: MemoryPage())),
        ),
      );
      await tester.pump();
      memory.pending.single.complete([entry]);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Sil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sil'));
      await tester.pumpAndSettle();
      expect(memory.deleted, [entry.key]);
      expect(find.text('Henüz kayıt yok'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('late memory response cannot replace a newly selected profile', (
    tester,
  ) async {
    final memory = FakeMemory();
    final container = ProviderContainer(
      overrides: [
        sessionProvider.overrideWith(TestSession.new),
        memoryServiceProvider.overrideWithValue(memory),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: MemoryPage())),
      ),
    );
    await tester.pump();
    (container.read(sessionProvider.notifier) as TestSession).switchToChild();
    await tester.pump();
    expect(memory.pending, hasLength(2));
    memory.pending[1].complete([]);
    await tester.pump();
    memory.pending[0].complete([entry]);
    await tester.pumpAndSettle();
    expect(find.text('Henüz kayıt yok'), findsOneWidget);
    expect(find.text(entry.key), findsNothing);
  });
}
