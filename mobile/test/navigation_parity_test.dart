import 'package:cuzdan_kocu/app.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/account/account_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'profile_switch_test.dart' as fake;

const adult = AuthUser(
  id: 'a',
  email: 'a@example.com',
  name: 'Ayşe',
  role: 'individual',
  financeLevel: 'beginner',
  isDemo: false,
);
const child = AuthUser(
  id: 'c',
  email: 'c@example.com',
  name: 'Elif',
  role: 'child',
  ageStatus: 'minor',
  financeLevel: 'child',
  isDemo: true,
);

class AdultSession extends SessionController {
  @override
  SessionState build() =>
      const SessionState(user: adult, token: 'a', restoring: false);
}

class ChildSession extends SessionController {
  @override
  SessionState build() =>
      const SessionState(user: child, token: 'c', restoring: false);
  @override
  Future<void> logout() async => state = const SessionState(restoring: false);
}

GoRouter makeRouter() => GoRouter(
  initialLocation: '/dashboard',
  routes: [
    GoRoute(
      path: '/login',
      builder: (_, __) => const Scaffold(body: Text('Giriş ekranı')),
    ),
    ShellRoute(
      builder: (_, __, body) => AppShell(child: body),
      routes: [
        GoRoute(
          path: '/dashboard',
          builder: (_, __) => const Text('Panel içeriği'),
        ),
        GoRoute(path: '/learn', builder: (_, __) => const Text('Ders ekranı')),
        GoRoute(path: '/account', builder: (_, __) => const AccountPage()),
      ],
    ),
  ],
);

void main() {
  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('adult can open lessons from the menu at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final router = makeRouter();
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith(AdultSession.new),
            insightServiceProvider.overrideWithValue(fake.EmptyInsights()),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Daha'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Finans Okulu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Finans Okulu'));
      await tester.pumpAndSettle();
      expect(find.text('Ders ekranı'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
    testWidgets('child can sign out through the profile at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final router = makeRouter();
      addTearDown(router.dispose);
      final container = ProviderContainer(
        overrides: [
          sessionProvider.overrideWith(ChildSession.new),
          insightServiceProvider.overrideWithValue(fake.EmptyInsights()),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Profilim'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Çıkış yap'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Çıkış yap'));
      await tester.pumpAndSettle();
      expect(container.read(sessionProvider).isLoggedIn, isFalse);
      expect(find.text('Giriş ekranı'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
