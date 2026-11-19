import 'dart:async';
import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/transactions/transactions_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'transactions_flow_test.dart' as fake;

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
  ageStatus: 'minor',
  financeLevel: 'child',
  isDemo: false,
);

class TestSession extends SessionController {
  @override
  SessionState build() =>
      const SessionState(user: parent, token: 'p', restoring: false);
  void switchChild() =>
      state = state.copyWith(activeProfileUser: child, activeProfileToken: 'c');
}

Transaction tx(String id, String name) => Transaction(
  id: id,
  userId: id,
  amount: '15.00',
  type: 'expense',
  merchant: name,
  occurredAt: '2026-01-01T00:00:00Z',
  source: 'manual',
);

class DelayedTransactions extends TransactionService {
  DelayedTransactions()
    : super(ApiClient(SessionController(), tokenOverride: 'unused'));
  final requests = <Completer<List<Transaction>>>[];
  @override
  Future<List<Transaction>> list({int? limit}) {
    final request = Completer<List<Transaction>>();
    requests.add(request);
    return request.future;
  }
}

class DeletableTransactions extends TransactionService {
  DeletableTransactions()
    : super(ApiClient(SessionController(), tokenOverride: 'unused'));
  final deleted = <String>[];
  @override
  Future<List<Transaction>> list({int? limit}) async => [
    tx('p', 'Ebeveyn kaydı'),
  ];
  @override
  Future<void> delete(String id) async {
    deleted.add(id);
  }
}

ProviderContainer containerFor(TransactionService transactions) =>
    ProviderContainer(
      overrides: [
        sessionProvider.overrideWith(TestSession.new),
        transactionServiceProvider.overrideWithValue(transactions),
        categoryServiceProvider.overrideWithValue(fake.FakeCategories()),
        subscriptionServiceProvider.overrideWithValue(fake.FakeSubscriptions()),
        recurringServiceProvider.overrideWithValue(fake.FakeRecurring()),
        insightServiceProvider.overrideWithValue(fake.FakeInsights()),
      ],
    );
Widget app(ProviderContainer container) => UncontrolledProviderScope(
  container: container,
  child: const MaterialApp(home: Scaffold(body: TransactionsPage())),
);
void main() {
  testWidgets('late transaction list does not replace the new profile', (
    tester,
  ) async {
    final service = DelayedTransactions();
    final container = containerFor(service);
    addTearDown(container.dispose);
    await tester.pumpWidget(app(container));
    await tester.pump();
    await tester.pump();
    expect(service.requests, hasLength(1));
    (container.read(sessionProvider.notifier) as TestSession).switchChild();
    await tester.pump();
    await tester.pump();
    expect(service.requests, hasLength(2));
    service.requests[1].complete([tx('c', 'Çocuk kaydı')]);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Çocuk kaydı'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Çocuk kaydı'), findsWidgets);
    service.requests[0].complete([tx('p', 'Ebeveyn kaydı')]);
    await tester.pumpAndSettle();
    expect(find.text('Çocuk kaydı'), findsWidgets);
    expect(find.text('Ebeveyn kaydı'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('a delete confirmation from the previous profile cannot delete', (
    tester,
  ) async {
    final service = DeletableTransactions();
    final container = containerFor(service);
    addTearDown(container.dispose);
    await tester.pumpWidget(app(container));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Ebeveyn kaydı'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PopupMenuButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('İşlemi sil'));
    await tester.pumpAndSettle();
    (container.read(sessionProvider.notifier) as TestSession).switchChild();
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
    await tester.pumpAndSettle();
    expect(service.deleted, isEmpty);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
