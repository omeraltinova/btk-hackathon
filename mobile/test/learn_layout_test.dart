import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/learn/learn_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class LearnSession extends SessionController {
  @override
  SessionState build() => const SessionState(
    restoring: false,
    token: 'token',
    user: AuthUser(
      id: 'p',
      email: 'p@example.com',
      name: 'Ayşe',
      role: 'parent',
      financeLevel: 'beginner',
      isDemo: false,
    ),
  );
}

void main() {
  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('lesson screen scrolls without overflow at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sessionProvider.overrideWith(LearnSession.new)],
          child: const MaterialApp(home: Scaffold(body: LearnPage())),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 14; i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -350));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'scroll step $i');
      }
    });
  }
}
