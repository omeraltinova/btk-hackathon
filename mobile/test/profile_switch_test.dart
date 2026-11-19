import 'package:cuzdan_kocu/app.dart';
import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_test/flutter_test.dart';

const parent = AuthUser(
  id: 'p',
  email: 'p@example.com',
  name: 'Ayşe',
  role: 'parent',
  financeLevel: 'beginner',
  isDemo: false,
);
const child = AuthUser(
  id: 'c',
  email: 'c@example.com',
  name: 'Elif',
  role: 'child',
  financeLevel: 'child',
  isDemo: false,
);

class SwitchableSession extends SessionController {
  @override
  SessionState build() =>
      const SessionState(user: parent, token: 'parent-token', restoring: false);
  void switchToChild() => state = state.copyWith(
    activeProfileUser: child,
    activeProfileToken: 'child-token',
  );
}

class EmptyInsights extends InsightService {
  EmptyInsights()
    : super(ApiClient(SessionController(), tokenOverride: 'unused'));
  @override
  Future<List<ProactiveInsight>> list() async => [];
}

int created = 0;
int disposed = 0;

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    created++;
  }

  @override
  void dispose() {
    disposed++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const Text('Profil içeriği');
}

void main() {
  testWidgets('profile switch disposes the old screen state', (tester) async {
    created = 0;
    disposed = 0;
    final container = ProviderContainer(
      overrides: [
        sessionProvider.overrideWith(SwitchableSession.new),
        insightServiceProvider.overrideWithValue(EmptyInsights()),
      ],
    );
    final router = GoRouter(
      routes: [
        ShellRoute(
          builder: (_, __, child) => AppShell(child: child),
          routes: [
            GoRoute(
              path: '/',
              builder: (_, __) =>
                  ProfileBoundPage(builder: (key) => ProfileScreen(key: key)),
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump();
    expect(created, 1);
    (container.read(sessionProvider.notifier) as SwitchableSession)
        .switchToChild();
    await tester.pump();
    await tester.pump();
    expect(disposed, 1);
    expect(created, 2);
    await tester.pumpWidget(const SizedBox.shrink());
    router.dispose();
    container.dispose();
  });
}
