import 'dart:async';
import 'dart:convert';

import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const tokenKey = 'cuzdan-kocu.token';
const userKey = 'cuzdan-kocu.user';
const activeKey = 'cuzdan-kocu.active-profile';
const parent = AuthUser(
  id: 'p',
  email: 'p@example.com',
  name: 'Ayşe',
  role: 'parent',
  financeLevel: 'beginner',
  isDemo: false,
);
const other = AuthUser(
  id: 'q',
  email: 'q@example.com',
  name: 'Deniz',
  role: 'parent',
  financeLevel: 'beginner',
  isDemo: false,
);
const child = AuthUser(
  id: 'c',
  email: 'c@example.com',
  name: 'Elif',
  role: 'child',
  parentId: 'p',
  financeLevel: 'child',
  isDemo: false,
);
const parentLogin = TokenResponse(
  accessToken: 'parent-token',
  tokenType: 'bearer',
  expiresInDays: 7,
  user: parent,
);
const otherLogin = TokenResponse(
  accessToken: 'other-token',
  tokenType: 'bearer',
  expiresInDays: 7,
  user: other,
);
const childLogin = TokenResponse(
  accessToken: 'child-token',
  tokenType: 'bearer',
  expiresInDays: 7,
  user: child,
);

class MemoryStorage extends SessionStorage {
  final values = <String, String>{};
  String? delayedReadKey;
  String? delayedWriteKey;
  final started = Completer<void>();
  final release = Completer<void>();
  @override
  Future<String?> read(String key) async {
    final value = values[key];
    if (key == delayedReadKey) {
      if (!started.isCompleted) started.complete();
      await release.future;
    }
    return value;
  }

  @override
  Future<void> write(String key, String value) async {
    if (key == delayedWriteKey) {
      if (!started.isCompleted) started.complete();
      await release.future;
    }
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async => values.remove(key);
}

ProviderContainer setup(MemoryStorage storage) => ProviderContainer(
  overrides: [sessionStorageProvider.overrideWithValue(storage)],
);

Future<void> start(ProviderContainer container) async {
  container.read(sessionProvider);
  await Future<void>.delayed(Duration.zero);
}

void main() {
  test(
    'late account update cannot overwrite a different login on disk',
    () async {
      final storage = MemoryStorage();
      final container = setup(storage);
      addTearDown(container.dispose);
      await start(container);
      final session = container.read(sessionProvider.notifier);
      await session.applyTokenResponse(parentLogin);
      await session.applyTokenResponse(otherLogin);
      await session.updateSessionUser(parent, expectedToken: 'parent-token');
      expect(container.read(sessionProvider).user?.id, 'q');
      expect(
        (jsonDecode(storage.values[userKey]!) as Map<String, dynamic>)['id'],
        'q',
      );
    },
  );

  test(
    'logout waits for an in-flight child profile write and removes it',
    () async {
      final storage = MemoryStorage()..delayedWriteKey = activeKey;
      final container = setup(storage);
      addTearDown(container.dispose);
      await start(container);
      final session = container.read(sessionProvider.notifier);
      await session.applyTokenResponse(parentLogin);
      final switching = session.setActiveProfile(
        childLogin,
        expectedParentToken: 'parent-token',
      );
      await storage.started.future;
      final logout = session.logout();
      storage.release.complete();
      await Future.wait([switching, logout]);
      expect(container.read(sessionProvider).isLoggedIn, isFalse);
      expect(storage.values, isEmpty);
    },
  );

  test('returning to parent wins over an in-flight child write', () async {
    final storage = MemoryStorage()..delayedWriteKey = activeKey;
    final container = setup(storage);
    addTearDown(container.dispose);
    await start(container);
    final session = container.read(sessionProvider.notifier);
    await session.applyTokenResponse(parentLogin);
    final switching = session.setActiveProfile(childLogin);
    await storage.started.future;
    final returning = session.clearActiveProfile();
    storage.release.complete();
    await Future.wait([switching, returning]);
    expect(container.read(sessionProvider).effectiveUser.id, 'p');
    expect(storage.values.containsKey(activeKey), isFalse);
  });

  test(
    'old parent switch cannot attach a child to a new parent session',
    () async {
      final storage = MemoryStorage();
      final container = setup(storage);
      addTearDown(container.dispose);
      await start(container);
      final session = container.read(sessionProvider.notifier);
      await session.applyTokenResponse(parentLogin);
      await session.applyTokenResponse(otherLogin);
      await session.setActiveProfile(
        childLogin,
        expectedParentToken: 'parent-token',
      );
      expect(container.read(sessionProvider).effectiveUser.id, 'q');
      expect(storage.values.containsKey(activeKey), isFalse);
    },
  );

  test('late restore cannot replace a newer login', () async {
    final storage = MemoryStorage()
      ..values[tokenKey] = 'parent-token'
      ..values[userKey] = jsonEncode(parent.toJson())
      ..delayedReadKey = tokenKey;
    final container = setup(storage);
    addTearDown(container.dispose);
    container.read(sessionProvider);
    await storage.started.future;
    await container
        .read(sessionProvider.notifier)
        .applyTokenResponse(otherLogin);
    storage.release.complete();
    await Future<void>.delayed(Duration.zero);
    expect(container.read(sessionProvider).effectiveUser.id, 'q');
    expect(storage.values[tokenKey], 'other-token');
  });

  for (final valid in [false, true]) {
    test(
      'restore ${valid ? 'accepts bound' : 'discards unbound'} child profile',
      () async {
        final storage = MemoryStorage()
          ..values[tokenKey] = 'parent-token'
          ..values[userKey] = jsonEncode(parent.toJson())
          ..values[activeKey] = jsonEncode({
            'backendToken': 'child-token',
            if (valid) 'parentUserId': 'p',
            'user': child.toJson(),
          });
        final container = setup(storage);
        addTDown() => container.dispose();
        addTearDown(addTDown);
        await start(container);
        final state = container.read(sessionProvider);
        expect(state.effectiveUser.id, valid ? 'c' : 'p');
        expect(state.activeProfileToken, valid ? 'child-token' : null);
        expect(storage.values.containsKey(activeKey), valid);
      },
    );
  }
}
