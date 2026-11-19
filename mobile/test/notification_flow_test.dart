import 'dart:async';
import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/notifications/notification_bell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const user = AuthUser(
  id: 'user',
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
const insight = ProactiveInsight(
  id: 'i',
  userId: 'user',
  insightType: 'monthly_status',
  title: 'Bütçe notu',
  content: 'Bu ay harcamaların değişti.',
  severity: 'info',
  isDismissed: false,
  createdAt: '2026-01-01T00:00:00Z',
  updatedAt: '2026-01-01T00:00:00Z',
);

class TestSession extends SessionController {
  @override
  SessionState build() =>
      const SessionState(user: user, token: 'token', restoring: false);
  void endSession() => state = const SessionState(restoring: false);
  void switchToChild() => state = state.copyWith(
    activeProfileUser: child,
    activeProfileToken: 'child-token',
  );
}

class FakeInsights extends InsightService {
  FakeInsights()
    : super(ApiClient(SessionController(), tokenOverride: 'unused'));
  final loading = Completer<List<ProactiveInsight>>();
  final dismissed = <String>[];
  @override
  Future<List<ProactiveInsight>> list() => loading.future;
  @override
  Future<ProactiveInsight> dismiss(String id) async {
    dismissed.add(id);
    return insight;
  }
}

void main() {
  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets(
      'notification panel updates when an open load completes at $size',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final service = FakeInsights();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sessionProvider.overrideWith(TestSession.new),
              insightServiceProvider.overrideWithValue(service),
            ],
            child: const MaterialApp(
              home: Scaffold(appBar: null, body: NotificationBell()),
            ),
          ),
        );
        await tester.pump();
        await tester.tap(find.byTooltip('Bildirimler'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        service.loading.complete([insight]);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Bütçe notu'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byTooltip('Bildirimi kapat'));
        await tester.pump();
        expect(find.text('Bütçe notu'), findsNothing);
        await tester.tap(find.text('Geri al'));
        await tester.pump();
        expect(find.text('Bütçe notu'), findsOneWidget);
        await tester.pump(const Duration(seconds: 6));
        expect(service.dismissed, isEmpty);
        await tester.tap(find.byTooltip('Bildirimi kapat'));
        await tester.pump(const Duration(seconds: 5));
        expect(service.dismissed, ['i']);
        expect(find.text('Geri al'), findsNothing);
      },
    );
  }
  testWidgets(
    'switching profiles closes the old panel and cancels its pending dismissal',
    (tester) async {
      final service = FakeInsights();
      service.loading.complete([insight]);
      final container = ProviderContainer(
        overrides: [
          sessionProvider.overrideWith(TestSession.new),
          insightServiceProvider.overrideWithValue(service),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) {
                  final id = ref.watch(sessionProvider).effectiveUser.id;
                  return NotificationBell(key: ValueKey(id));
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Bildirimler'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Bildirimi kapat'));
      await tester.pump();
      expect(find.text('Geri al'), findsOneWidget);
      (container.read(sessionProvider.notifier) as TestSession).switchToChild();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text('Geri al'), findsNothing);
      expect(find.text('Koç notları'), findsNothing);
      await tester.pump(const Duration(seconds: 6));
      expect(service.dismissed, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('late notification failure after logout is ignored', (
    tester,
  ) async {
    final service = FakeInsights();
    final container = ProviderContainer(
      overrides: [
        sessionProvider.overrideWith(TestSession.new),
        insightServiceProvider.overrideWithValue(service),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: NotificationBell())),
      ),
    );
    await tester.pump();
    (container.read(sessionProvider.notifier) as TestSession).endSession();
    await tester.pump();
    service.loading.completeError(StateError('offline'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
