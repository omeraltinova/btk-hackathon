import 'package:cuzdan_kocu/app.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class RestoringSession extends SessionController {
  @override
  SessionState build() => const SessionState(restoring: true);

  void restored() {
    state = const SessionState(
      restoring: false,
      token: 'token',
      user: AuthUser(id: 'u', email: 'a@example.com', name: 'Ayşe',
          role: 'individual', financeLevel: 'beginner', isDemo: false),
    );
  }
}

void main() {
  testWidgets('restored session opens the dashboard instead of login', (tester) async {
    final container = ProviderContainer(overrides: [
      sessionProvider.overrideWith(RestoringSession.new),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container, child: const CuzdanKocuApp()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Giriş yap'), findsNothing);
    (container.read(sessionProvider.notifier) as RestoringSession).restored();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(appRouter.routeInformationProvider.value.uri.path, '/dashboard');
    expect(find.text('Giriş yap'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
