import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/account/account_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

const parent = AuthUser(
  id: 'parent',
  email: 'parent@example.com',
  name: 'Ayşe',
  role: 'parent',
  financeLevel: 'beginner',
  isDemo: false,
);
const updatedParent = AuthUser(
  id: 'parent',
  email: 'parent@example.com',
  name: 'Ayşe Yeni',
  role: 'parent',
  financeLevel: 'advanced',
  isDemo: false,
);
const child = AuthUser(
  id: 'child',
  email: 'child@example.com',
  name: 'Elif',
  role: 'child',
  financeLevel: 'child',
  isDemo: true,
);

class ActiveChildSession extends SessionController {
  @override
  SessionState build() => const SessionState(
    user: parent,
    token: 'parent-token',
    activeProfileUser: child,
    activeProfileToken: 'child-token',
    restoring: false,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'updating the main user retains the active child and updates parent state',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final container = ProviderContainer(
        overrides: [sessionProvider.overrideWith(ActiveChildSession.new)],
      );
      addTearDown(container.dispose);
      await container
          .read(sessionProvider.notifier)
          .updateSessionUser(updatedParent);
      expect(container.read(sessionProvider).user?.name, 'Ayşe Yeni');
      expect(container.read(sessionProvider).effectiveUser.id, 'child');
      await container.read(sessionProvider.notifier).clearActiveProfile();
      expect(container.read(sessionProvider).effectiveUser.name, 'Ayşe Yeni');
    },
  );

  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets(
      'account form displays the main user while a child is active at $size',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [sessionProvider.overrideWith(ActiveChildSession.new)],
            child: const MaterialApp(home: Scaffold(body: AccountPage())),
          ),
        );
        await tester.pumpAndSettle();
        final name = tester.widget<TextField>(find.byType(TextField).first);
        final email = tester.widget<TextField>(find.byType(TextField).at(1));
        expect(name.controller?.text, 'Ayşe');
        expect(email.controller?.text, 'parent@example.com');
        for (var i = 0; i < 15; i++) {
          await tester.drag(find.byType(ListView).first, const Offset(0, -300));
          await tester.pump();
          expect(tester.takeException(), isNull);
        }
        expect(find.text('Hesabımı sil'), findsOneWidget);
      },
    );
  }
}
