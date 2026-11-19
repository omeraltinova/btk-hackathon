import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/dashboard/dashboard_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dashboard_layout_test.dart' as fake;
import 'dashboard_profile_test.dart' as profile;

void main() {
  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets(
      'monthly summary displays and copies its financial data at $size',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        SharedPreferences.setMockInitialValues({
          'cuzdan-kocu.onboarding-tour': 'done',
        });
        String? copied;
        Map<Object?, Object?>? shared;
        const shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          shareChannel,
          (call) async {
            shared = Map<Object?, Object?>.from(call.arguments as Map);
            return 'completed';
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            shareChannel,
            null,
          ),
        );
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = (call.arguments as Map)['text'] as String?;
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sessionProvider.overrideWith(fake.DashboardSession.new),
              transactionServiceProvider.overrideWithValue(
                fake.DashboardTransactions(),
              ),
              subscriptionServiceProvider.overrideWithValue(
                fake.DashboardSubscriptions(),
              ),
              savingGoalServiceProvider.overrideWithValue(
                fake.DashboardGoals(),
              ),
              insightServiceProvider.overrideWithValue(
                fake.DashboardInsights(),
              ),
              recurringServiceProvider.overrideWithValue(
                fake.DashboardRecurring(),
              ),
            ],
            child: const MaterialApp(
              locale: Locale('tr', 'TR'),
              supportedLocales: [Locale('tr', 'TR')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: Scaffold(body: DashboardPage()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Aylık özet kartı'),
          350,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Aylık özet kartı'));
        await tester.pumpAndSettle();
        expect(find.text('Ocak 2026'), findsOneWidget);
        expect(find.text('Market — 125,50 ₺'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text('Metni kopyala'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Metni kopyala'));
        await tester.pump();
        expect(find.text('Özet metni panoya kopyalandı.'), findsOneWidget);
        expect(copied, contains('Gelir: 1.000,00 ₺'));
        expect(copied, contains('Gider: 125,50 ₺'));
        expect(copied, contains('Net: 874,50 ₺'));
        expect(copied, contains('Market: 125,50 ₺ (%100)'));
        await tester.ensureVisible(find.text('Paylaş'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Paylaş'));
        await tester.pumpAndSettle();
        expect(shared?['originWidth'], greaterThan(0));
        expect(shared?['originHeight'], greaterThan(0));
        expect(shared?['text'], contains('Gelir: 1.000,00 ₺'));
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('summary sheet closes when the active profile changes', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'cuzdan-kocu.onboarding-tour': 'done',
    });
    final container = ProviderContainer(
      overrides: [
        sessionProvider.overrideWith(profile.TestSession.new),
        transactionServiceProvider.overrideWithValue(
          fake.DashboardTransactions(),
        ),
        subscriptionServiceProvider.overrideWithValue(
          fake.DashboardSubscriptions(),
        ),
        savingGoalServiceProvider.overrideWithValue(fake.DashboardGoals()),
        insightServiceProvider.overrideWithValue(fake.DashboardInsights()),
        recurringServiceProvider.overrideWithValue(fake.DashboardRecurring()),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          locale: Locale('tr', 'TR'),
          supportedLocales: [Locale('tr', 'TR')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(body: DashboardPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Aylık özet kartı'),
      350,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aylık özet kartı'));
    await tester.pumpAndSettle();
    expect(find.text('Metni kopyala'), findsOneWidget);
    (container.read(sessionProvider.notifier) as profile.TestSession)
        .switchChild();
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Metni kopyala'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
