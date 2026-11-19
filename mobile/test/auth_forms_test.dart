import 'dart:async';
import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/auth/login_page.dart';
import 'package:cuzdan_kocu/features/auth/register_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

const token = TokenResponse(
  accessToken: 'token',
  tokenType: 'bearer',
  expiresInDays: 7,
  user: AuthUser(
    id: 'user',
    email: 'selin@example.com',
    name: 'Selin',
    role: 'parent',
    financeLevel: 'beginner',
    isDemo: false,
  ),
);

class FakeSession extends SessionController {
  @override
  SessionState build() => const SessionState(restoring: false);
  @override
  Future<void> applyTokenResponse(TokenResponse response) async {
    state = SessionState(
      user: response.user,
      token: response.accessToken,
      restoring: false,
    );
  }
}

class FakeAuth extends AuthService {
  FakeAuth() : super(ApiClient(SessionController(), tokenOverride: 'unused'));
  final loginGate = Completer<TokenResponse>();
  final registerGate = Completer<TokenResponse>();
  final logins = <String>[];
  final registrations = <Map<String, String?>>[];
  @override
  Future<List<DemoAccount>> demoAccounts() async => [];
  @override
  Future<TokenResponse> login(String email, String password) {
    logins.add(email);
    return loginGate.future;
  }

  @override
  Future<TokenResponse> register({
    required String email,
    required String password,
    required String name,
    required String role,
    String? birthDate,
    String financeLevel = 'beginner',
  }) {
    registrations.add({
      'email': email,
      'name': name,
      'role': role,
      'birthDate': birthDate,
    });
    return registerGate.future;
  }
}

void main() {
  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('valid email login submits once and signs in at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final auth = FakeAuth();
      final router = GoRouter(
        initialLocation: '/login',
        routes: [
          GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
          GoRoute(
            path: '/dashboard',
            builder: (_, __) => const Scaffold(body: Text('Panel')),
          ),
        ],
      );
      addTearDown(router.dispose);
      final container = ProviderContainer(
        overrides: [
          authService.overrideWithValue(auth),
          sessionProvider.overrideWith(FakeSession.new),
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
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'selin@example.com',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Giriş yap'),
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Giriş yap'));
      await tester.pump();
      expect(auth.logins, ['selin@example.com']);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(auth.logins, hasLength(1));
      auth.loginGate.complete(token);
      await tester.pumpAndSettle();
      expect(find.text('Panel'), findsOneWidget);
      expect(container.read(sessionProvider).user?.id, 'user');
      expect(tester.takeException(), isNull);
    });
    testWidgets(
      'registration validates email and sends the parent role at $size',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final auth = FakeAuth();
        final router = GoRouter(
          initialLocation: '/register',
          routes: [
            GoRoute(
              path: '/register',
              builder: (_, __) => const RegisterPage(),
            ),
            GoRoute(
              path: '/dashboard',
              builder: (_, __) => const Scaffold(body: Text('Panel')),
            ),
          ],
        );
        addTearDown(router.dispose);
        final container = ProviderContainer(
          overrides: [
            authService.overrideWithValue(auth),
            sessionProvider.overrideWith(FakeSession.new),
          ],
        );
        addTearDown(container.dispose);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(
              routerConfig: router,
              locale: const Locale('tr', 'TR'),
              supportedLocales: const [Locale('tr', 'TR')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField).at(0), 'Selin');
        await tester.enterText(find.byType(TextFormField).at(1), 'bad email');
        await tester.enterText(find.byType(TextFormField).at(2), 'secret123');
        await tester.ensureVisible(
          find.widgetWithText(FilledButton, 'Hesap oluştur'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Hesap oluştur'));
        await tester.pumpAndSettle();
        expect(find.text('Geçerli bir e-posta adresi gir.'), findsOneWidget);
        expect(auth.registrations, isEmpty);
        await tester.enterText(
          find.byType(TextFormField).at(1),
          'selin@example.com',
        );
        await tester.ensureVisible(find.text('Ebeveyn'));
        await tester.tap(find.text('Ebeveyn'));
        await tester.pump();
        await tester.ensureVisible(
          find.widgetWithText(FilledButton, 'Hesap oluştur'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Hesap oluştur'));
        await tester.pump();
        expect(auth.registrations.single, {
          'name': 'Selin',
          'email': 'selin@example.com',
          'role': 'parent',
          'birthDate': null,
        });
        auth.registerGate.complete(token);
        await tester.pumpAndSettle();
        expect(find.text('Panel'), findsOneWidget);
        expect(container.read(sessionProvider).user?.id, 'user');
        expect(tester.takeException(), isNull);
      },
    );
  }
}
