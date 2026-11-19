import 'package:cuzdan_kocu/app.dart' as shell;
import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/main.dart' as app;
import 'package:cuzdan_kocu/shared/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const enabled = bool.fromEnvironment('RUN_DEVICE_SMOKE');

Future<void> waitFor(
  WidgetTester tester,
  bool Function() ready,
  String label,
) async {
  for (var attempt = 0; attempt < 100; attempt++) {
    await tester.pump(const Duration(milliseconds: 200));
    if (ready()) return;
  }
  fail('Timed out waiting for $label');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('demo login, transaction and family switch against the backend', (
    tester,
  ) async {
    // The test is opt-in and intended only for a disposable demo database.
    await const FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true),
    ).deleteAll();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cuzdan-kocu.onboarding-tour', 'done');
    await app.main();
    await waitFor(
      tester,
      () => find.byType(TextFormField).evaluate().length >= 2,
      'login form',
    );
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'ayse@demo.cuzdan-kocu.app',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'demo123');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Giriş yap'));
    await tester.tap(find.widgetWithText(FilledButton, 'Giriş yap'));
    await waitFor(
      tester,
      () => shell.rootContainer?.read(sessionProvider).isLoggedIn ?? false,
      'authenticated session',
    );
    await waitFor(
      tester,
      () => find.text('İşlemler').evaluate().isNotEmpty,
      'dashboard navigation',
    );

    final container = shell.rootContainer!;
    final session = container.read(sessionProvider.notifier);
    final parentToken = session.parentToken!;
    final parentApi = ApiClient(session, tokenOverride: parentToken);
    final transactions = TransactionService(parentApi);
    final family = FamilyService(parentApi, session);
    final child = (await family.members())
        .firstWhere((member) => member.user.name == 'Elif Yılmaz')
        .user;
    final marker = 'Mobil deneme ${DateTime.now().microsecondsSinceEpoch}';
    String? transactionId;
    try {
      await tester.tap(find.text('İşlemler').first);
      await waitFor(
        tester,
        () => find.byType(TextFormField).evaluate().length >= 3,
        'transaction form',
      );
      await tester.enterText(find.byType(TextFormField).at(0), '12,34');
      await tester.enterText(find.byType(TextFormField).at(1), '');
      await tester.enterText(find.byType(TextFormField).at(2), marker);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('Tek seferlik kaydı ekle'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Tek seferlik kaydı ekle'));
      for (var attempt = 0; attempt < 60 && transactionId == null; attempt++) {
        await tester.pump(const Duration(milliseconds: 200));
        final rows = await transactions.list();
        for (final row in rows) {
          if (row.merchant == marker) {
            expect(row.amount, '12.34');
            transactionId = row.id;
            break;
          }
        }
      }
      expect(
        transactionId,
        isNotNull,
        reason: 'transaction should reach the backend',
      );
      expect(find.text(marker), findsWidgets);

      await tester.tap(find.text('Daha').first);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Aile'));
      await waitFor(
        tester,
        () => find.text('Aile modu').evaluate().isNotEmpty,
        'family screen',
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.scrollUntilVisible(
        find.text('Elif Yılmaz'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      final card = find
          .ancestor(
            of: find.text('Elif Yılmaz').first,
            matching: find.byType(LedgerCard),
          )
          .first;
      final switchButton = find.descendant(
        of: card,
        matching: find.text('Bu profile geç'),
      );
      await tester.ensureVisible(switchButton);
      await tester.tap(switchButton);
      await waitFor(
        tester,
        () => container.read(sessionProvider).activeProfileUser?.id == child.id,
        'child profile',
      );
      await waitFor(
        tester,
        () => find.text('Cüzdanım').evaluate().isNotEmpty,
        'child navigation',
      );
      final childRows = await TransactionService(ApiClient(session)).list();
      expect(childRows.any((row) => row.id == transactionId), isFalse);
      expect(
        (await transactions.list()).any((row) => row.id == transactionId),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    } finally {
      if (transactionId != null) {
        await transactions.delete(transactionId);
      } else {
        final rows = await transactions.list();
        for (final row in rows.where((row) => row.merchant == marker)) {
          await transactions.delete(row.id);
        }
      }
      await session.logout();
    }
  }, skip: !enabled);
}
