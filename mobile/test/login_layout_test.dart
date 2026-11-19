import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/auth/login_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeAuth extends AuthService {
  FakeAuth() : super(ApiClient(SessionController()));
  @override
  Future<List<DemoAccount>> demoAccounts() async => [];
}

void main() {
  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('login remains usable at $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(ProviderScope(
        overrides: [authService.overrideWithValue(FakeAuth())],
        child: const MaterialApp(home: LoginPage()),
      ));
      await tester.pump();
      expect(find.text("Cüzdan Koçu'na giriş"), findsOneWidget);
      await tester.ensureVisible(find.text('Giriş yap'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Giriş yap'), findsOneWidget);
    });
  }
}
