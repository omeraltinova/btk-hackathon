import 'dart:async';

import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/income_expense/income_expense_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'transactions_flow_test.dart' as fake;
import 'transactions_profile_test.dart' as profiles;

Transaction entry(String id, String name) => Transaction(
  id: id,
  userId: id,
  amount: '15.00',
  type: 'expense',
  merchant: name,
  occurredAt: DateTime.now().toUtc().toIso8601String(),
  source: 'manual',
);

class DelayedLedger extends TransactionService {
  DelayedLedger() : super(fake.fakeApi());
  final requests = <Completer<List<Transaction>>>[];
  @override
  Future<List<Transaction>> list({int? limit}) {
    final request = Completer<List<Transaction>>();
    requests.add(request);
    return request.future;
  }
}

class FailingLedger extends TransactionService {
  FailingLedger() : super(fake.fakeApi());
  @override
  Future<List<Transaction>> list({int? limit}) async => [entry('p', 'Market')];
  @override
  Future<Transaction> update(String id, Map<String, dynamic> payload) async =>
      throw ApiException(500, 'Kayıt güncellenemedi.');
}

class DelayedRecurring extends RecurringService {
  DelayedRecurring() : super(fake.fakeApi());
  final done = Completer<void>();
  @override
  Future<void> materialize() => done.future;
}

class QueuedRecurring extends RecurringService {
  QueuedRecurring() : super(fake.fakeApi());
  final requests = <Completer<void>>[];
  @override
  Future<void> materialize() {
    final request = Completer<void>();
    requests.add(request);
    return request.future;
  }
}

ProviderContainer setup(
  TransactionService ledger,
  RecurringService recurring,
) => ProviderContainer(
  overrides: [
    sessionProvider.overrideWith(profiles.TestSession.new),
    transactionServiceProvider.overrideWithValue(ledger),
    categoryServiceProvider.overrideWithValue(fake.FakeCategories()),
    subscriptionServiceProvider.overrideWithValue(fake.FakeSubscriptions()),
    recurringServiceProvider.overrideWithValue(recurring),
  ],
);

Widget app(ProviderContainer container) => UncontrolledProviderScope(
  container: container,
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
);

void main() {
  testWidgets('ledger loads only after recurring records are materialized', (
    tester,
  ) async {
    final recurring = DelayedRecurring();
    final ledger = DelayedLedger();
    final container = setup(ledger, recurring);
    addTearDown(container.dispose);
    await tester.pumpWidget(app(container));
    await tester.pump();
    expect(ledger.requests, isEmpty);
    recurring.done.complete();
    await tester.pump();
    expect(ledger.requests, hasLength(1));
    ledger.requests.single.complete([entry('p', 'Oluşan kayıt')]);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Oluşan kayıt'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Oluşan kayıt'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('late old-profile ledger cannot replace the new profile', (
    tester,
  ) async {
    final ledger = DelayedLedger();
    final container = setup(ledger, fake.FakeRecurring());
    addTearDown(container.dispose);
    await tester.pumpWidget(app(container));
    await tester.pump();
    expect(ledger.requests, hasLength(1));
    (container.read(sessionProvider.notifier) as profiles.TestSession)
        .switchChild();
    await tester.pump();
    await tester.pump();
    expect(ledger.requests, hasLength(2));
    ledger.requests[1].complete([entry('c', 'Çocuk kaydı')]);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Çocuk kaydı'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Çocuk kaydı'), findsOneWidget);
    ledger.requests[0].complete([entry('p', 'Ebeveyn kaydı')]);
    await tester.pumpAndSettle();
    expect(find.text('Çocuk kaydı'), findsOneWidget);
    expect(find.text('Ebeveyn kaydı'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'a switched profile does not continue the old materialization load',
    (tester) async {
      final recurring = QueuedRecurring();
      final ledger = DelayedLedger();
      final container = setup(ledger, recurring);
      addTearDown(container.dispose);
      await tester.pumpWidget(app(container));
      expect(recurring.requests, hasLength(1));
      (container.read(sessionProvider.notifier) as profiles.TestSession)
          .switchChild();
      await tester.pump();
      expect(recurring.requests, hasLength(2));
      recurring.requests.first.complete();
      await tester.pump();
      expect(ledger.requests, isEmpty);
      recurring.requests.last.complete();
      await tester.pump();
      expect(ledger.requests, hasLength(1));
      ledger.requests.single.complete([]);
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('profile switch immediately clears the displayed ledger', (
    tester,
  ) async {
    final ledger = DelayedLedger();
    final container = setup(ledger, fake.FakeRecurring());
    addTearDown(container.dispose);
    await tester.pumpWidget(app(container));
    await tester.pump();
    ledger.requests.first.complete([entry('p', 'Ebeveyn kaydı')]);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Ebeveyn kaydı'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Ebeveyn kaydı'), findsOneWidget);
    (container.read(sessionProvider.notifier) as profiles.TestSession)
        .switchChild();
    await tester.pump();
    expect(find.text('Ebeveyn kaydı'), findsNothing);
    expect(ledger.requests, hasLength(2));
    ledger.requests.last.complete([]);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'edit failures stay visible and profile changes close the editor',
    (tester) async {
      final container = setup(FailingLedger(), fake.FakeRecurring());
      addTearDown(container.dispose);
      await tester.pumpWidget(app(container));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byTooltip('İşlemi düzenle'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byTooltip('İşlemi düzenle'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('İşlemi güncelle'));
      await tester.tap(find.text('İşlemi güncelle'));
      await tester.pumpAndSettle();
      expect(find.text('Kayıt güncellenemedi.'), findsOneWidget);
      (container.read(sessionProvider.notifier) as profiles.TestSession)
          .switchChild();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text('Kayıt güncellenemedi.'), findsNothing);
      expect(find.text('İşlemi güncelle'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
