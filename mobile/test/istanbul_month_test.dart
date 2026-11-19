import 'package:cuzdan_kocu/core/format.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/income_expense/income_expense_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'transactions_flow_test.dart' as fake;

void main() {
  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('month filter uses Istanbul at a UTC month boundary at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final now = istanbulNow();
      final boundary = istanbulWallToUtc(DateTime.utc(now.year, now.month, 1));
      final records = fake.FakeTransactions();
      records.records.addAll([
        Transaction(
          id: 'inside',
          userId: 'u',
          amount: '11.00',
          type: 'expense',
          merchant: 'İstanbul içi',
          occurredAt: boundary.toIso8601String(),
          source: 'manual',
        ),
        Transaction(
          id: 'outside',
          userId: 'u',
          amount: '22.00',
          type: 'expense',
          merchant: 'Önceki ay',
          occurredAt: boundary
              .subtract(const Duration(minutes: 1))
              .toIso8601String(),
          source: 'manual',
        ),
      ]);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith(fake.TransactionSession.new),
            transactionServiceProvider.overrideWithValue(records),
            categoryServiceProvider.overrideWithValue(fake.FakeCategories()),
            subscriptionServiceProvider.overrideWithValue(
              fake.FakeSubscriptions(),
            ),
            recurringServiceProvider.overrideWithValue(fake.FakeRecurring()),
          ],
          child: const MaterialApp(
            locale: Locale('tr', 'TR'),
            supportedLocales: [Locale('tr', 'TR')],
            localizationsDelegates: [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(body: IncomeExpensePage()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('İstanbul içi'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('İstanbul içi'), findsOneWidget);
      expect(find.text('Önceki ay'), findsNothing);
    });
  }
}
