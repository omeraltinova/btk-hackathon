import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuzdan_kocu/core/auth/kid_mode.dart';
import 'package:cuzdan_kocu/core/storage/app_preferences.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/theme/app_theme.dart';
import 'package:cuzdan_kocu/core/widgets/onboarding_tour.dart';

const String _firstStep = "Cüzdan Koçu'nun mini turuna hazır mısın?";

Future<void> _pump(WidgetTester tester, {required bool kid, required SharedPreferences prefs}) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [
        isKidModeProvider.overrideWithValue(kid),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: MaterialApp(
        theme: buildAppTheme(AppPalette.light),
        home: const Scaffold(body: OnboardingTourHost(child: Text('İşlemler'))),
      ),
    ),
  );
}

void main() {
  testWidgets('the tour opens once after the page is shown, and skipping records it', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    await _pump(tester, kid: false, prefs: prefs);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(find.text(_firstStep), findsOneWidget);

    await tester.tap(find.text('Şimdi atla'));
    await tester.pumpAndSettle();
    expect(prefs.getString(onboardingTourStorageKey), 'skipped');
  });

  testWidgets('a tour that was already seen stays closed', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      onboardingTourStorageKey: 'completed',
    });
    final prefs = await SharedPreferences.getInstance();
    await _pump(tester, kid: false, prefs: prefs);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(find.text(_firstStep), findsNothing);
  });

  testWidgets('kids never see the tour', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    await _pump(tester, kid: true, prefs: prefs);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(find.text(_firstStep), findsNothing);
  });
}
