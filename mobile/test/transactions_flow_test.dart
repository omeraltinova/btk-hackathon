import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/transactions/transactions_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class TransactionSession extends SessionController {
  @override
  SessionState build() => const SessionState(
    restoring: false,
    token: 't',
    user: AuthUser(
      id: 'u',
      email: 'u@example.com',
      name: 'Ayşe',
      role: 'parent',
      financeLevel: 'beginner',
      isDemo: false,
    ),
  );
}

class KidTransactionSession extends SessionController {
  @override
  SessionState build() => const SessionState(
    restoring: false,
    token: 't',
    user: AuthUser(
      id: 'c',
      email: 'c@example.com',
      name: 'Elif',
      role: 'child',
      ageStatus: 'minor',
      financeLevel: 'child',
      isDemo: false,
    ),
  );
}

ApiClient fakeApi() => ApiClient(SessionController(), tokenOverride: 'token');

class FakeTransactions extends TransactionService {
  FakeTransactions() : super(fakeApi());
  final records = <Transaction>[];
  Map<String, dynamic>? lastPayload;
  @override
  Future<List<Transaction>> list({int? limit}) async => List.of(records);
  @override
  Future<Transaction> create(Map<String, dynamic> payload) async {
    lastPayload = payload;
    final tx = Transaction(
      id: 'new',
      userId: 'u',
      amount: payload['amount'] as String,
      type: payload['type'] as String,
      merchant: payload['merchant'] as String?,
      categoryId: payload['category_id'] as String?,
      occurredAt: payload['occurred_at'] as String,
      source: 'manual',
    );
    records.add(tx);
    return tx;
  }
}

class FakeCategories extends CategoryService {
  FakeCategories() : super(fakeApi());
  @override
  Future<List<Category>> list() async => [
    const Category(id: 'market', name: 'Market'),
  ];
}

class FakeSubscriptions extends SubscriptionService {
  FakeSubscriptions() : super(fakeApi());
  int createCalls = 0;
  @override
  Future<Subscription> create(Map<String, dynamic> payload) async {
    createCalls++;
    throw StateError('unexpected create');
  }

  @override
  Future<List<Subscription>> list() async => [];
}

class FakeRecurring extends RecurringService {
  FakeRecurring() : super(fakeApi());
  @override
  Future<void> materialize() async {}
}

class FakeInsights extends InsightService {
  FakeInsights() : super(fakeApi());
  @override
  Future<List<ProactiveInsight>> refresh() async => [];
}

void main() {
  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('transaction screen stays usable at $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final transactions = FakeTransactions();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith(TransactionSession.new),
            transactionServiceProvider.overrideWithValue(transactions),
            categoryServiceProvider.overrideWithValue(FakeCategories()),
            subscriptionServiceProvider.overrideWithValue(FakeSubscriptions()),
            recurringServiceProvider.overrideWithValue(FakeRecurring()),
            insightServiceProvider.overrideWithValue(FakeInsights()),
          ],
          child: const MaterialApp(home: Scaffold(body: TransactionsPage())),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Market').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Market').first);
      final fields = find.byType(EditableText);
      await tester.enterText(fields.at(1), '');
      await tester.enterText(fields.at(0), '125,50');
      await tester.enterText(fields.at(2), 'Marketim');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Tek seferlik kaydı ekle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tek seferlik kaydı ekle'));
      await tester.pump();
      await tester.pump();
      expect(transactions.lastPayload?['amount'], '125.50');
      expect(transactions.lastPayload?['merchant'], 'Marketim');
      expect(transactions.lastPayload?['category_id'], isNull);
      final occurred = DateTime.parse(transactions.lastPayload!['occurred_at'] as String);
      expect(DateTime.now().difference(occurred).abs(), lessThan(const Duration(minutes: 1)));
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('recurring income cannot use an expense-only category', (
    tester,
  ) async {
    final subscriptions = FakeSubscriptions();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(TransactionSession.new),
          transactionServiceProvider.overrideWithValue(FakeTransactions()),
          categoryServiceProvider.overrideWithValue(FakeCategories()),
          subscriptionServiceProvider.overrideWithValue(subscriptions),
          recurringServiceProvider.overrideWithValue(FakeRecurring()),
          insightServiceProvider.overrideWithValue(FakeInsights()),
        ],
        child: const MaterialApp(home: Scaffold(body: TransactionsPage())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tekrarlayan').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gider').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gelir').last);
    await tester.pumpAndSettle();
    final fields = find.byType(EditableText);
    await tester.enterText(fields.at(0), 'Maaş');
    await tester.enterText(fields.at(1), '100');
    await tester.enterText(fields.at(2), 'Market');
    await tester.enterText(fields.at(3), 'İş yeri');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Tekrarlayan kaydı ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tekrarlayan kaydı ekle'));
    await tester.pumpAndSettle();
    expect(subscriptions.createCalls, 0);
    expect(
      find.textContaining('Bu kategori gider/zarf için ayrılmış'),
      findsOneWidget,
    );
  });

  testWidgets('child can open receipt capture without recurring controls', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(KidTransactionSession.new),
          transactionServiceProvider.overrideWithValue(FakeTransactions()),
          categoryServiceProvider.overrideWithValue(FakeCategories()),
          subscriptionServiceProvider.overrideWithValue(FakeSubscriptions()),
          recurringServiceProvider.overrideWithValue(FakeRecurring()),
          insightServiceProvider.overrideWithValue(FakeInsights()),
        ],
        child: const MaterialApp(home: Scaffold(body: TransactionsPage())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tekrarlayan'), findsNothing);
    await tester.tap(find.text('Fiş tara'));
    await tester.pumpAndSettle();
    expect(find.text('Fiş fotoğrafı ekle'), findsOneWidget);
  });
}
