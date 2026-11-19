import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/transactions/recurring_manager_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const user = AuthUser(
  id: 'parent',
  email: 'p@example.com',
  name: 'Ayşe',
  role: 'parent',
  financeLevel: 'beginner',
  isDemo: false,
);

class TestSession extends SessionController {
  @override
  SessionState build() =>
      const SessionState(user: user, token: 'token', restoring: false);
}

const sub = Subscription(
  id: 's',
  userId: 'child',
  name: 'Müzik',
  merchant: 'Müzik Servisi',
  amount: '100.00',
  type: 'expense',
  billingCycle: 'monthly',
  recurrenceInterval: 1,
  recurrenceUnit: 'month',
  recurrenceLabel: 'Aylık',
  nextBillingDate: '2030-01-01',
  categoryId: 'market',
  isActive: true,
  detectedFromTransactions: false,
  monthlyEquivalent: '100.00',
);
const categories = [
  Category(id: 'market', name: 'Market'),
  Category(id: 'salary', name: 'Maaş'),
];
Transaction tx(
  String id,
  String owner,
  String merchant, {
  String? subscriptionId,
  String source = 'manual',
  String type = 'expense',
}) => Transaction(
  id: id,
  userId: owner,
  amount: '100.00',
  type: type,
  merchant: merchant,
  occurredAt: '2025-01-01T10:00:00Z',
  source: source,
  subscriptionId: subscriptionId,
);

class FakeSubscriptions extends SubscriptionService {
  FakeSubscriptions()
    : super(ApiClient(SessionController(), tokenOverride: 'unused'));
  final deleted = <String>[];
  final updates = <Map<String, dynamic>>[];
  @override
  Future<void> delete(String id) async {
    deleted.add(id);
  }

  @override
  Future<Subscription> update(String id, Map<String, dynamic> payload) async {
    updates.add(payload);
    return sub;
  }
}

class FakeTransactions extends TransactionService {
  FakeTransactions()
    : super(ApiClient(SessionController(), tokenOverride: 'unused'));
  final updates = <String>[];
  @override
  Future<Transaction> update(String id, Map<String, dynamic> payload) async {
    updates.add(id);
    return tx(id, 'child', 'Gerçek kayıt', subscriptionId: 's');
  }
}

Widget host(
  FakeSubscriptions service,
  List<Transaction> transactions, {
  void Function()? changed,
  FakeTransactions? transactionsService,
}) => ProviderScope(
  overrides: [
    sessionProvider.overrideWith(TestSession.new),
    subscriptionServiceProvider.overrideWithValue(service),
    if (transactionsService != null)
      transactionServiceProvider.overrideWithValue(transactionsService),
  ],
  child: MaterialApp(
    locale: const Locale('tr', 'TR'),
    supportedLocales: const [Locale('tr', 'TR')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => RecurringManagerDialog(
              subscription: sub,
              categories: categories,
              transactions: transactions,
              onChanged: () async {
                changed?.call();
              },
            ),
          ),
          child: const Text('Aç'),
        ),
      ),
    ),
  ),
);
Future<void> open(WidgetTester tester) async {
  await tester.tap(find.text('Aç'));
  await tester.pumpAndSettle();
}

void main() {
  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets(
      'recurring manager fits at $size and can delete with confirmation',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final service = FakeSubscriptions();
        var changed = 0;
        await tester.pumpWidget(host(service, [], changed: () => changed++));
        await open(tester);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text('Tekrarlayan kaydı sil'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tekrarlayan kaydı sil'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
        await tester.pumpAndSettle();
        expect(service.deleted, ['s']);
        expect(changed, 1);
        expect(find.text('Tekrarlayan kaydı yönet'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'past payment candidates exclude other family members and unrelated linked records',
    (tester) async {
      final service = FakeSubscriptions();
      await tester.pumpWidget(
        host(service, [
          tx('one', 'child', 'Gerçek kayıt', subscriptionId: 's'),
          tx('two', 'parent', 'Başkasının kaydı', source: 'recurring'),
          tx('three', 'child', 'Başka abonelik', subscriptionId: 'other'),
        ]),
      );
      await open(tester);
      await tester.tap(find.text('Geçmiş tek kayıt'));
      await tester.pumpAndSettle();
      expect(find.text('Gerçek kayıt'), findsOneWidget);
      expect(find.text('Başkasının kaydı'), findsNothing);
      expect(find.text('Başka abonelik'), findsNothing);
    },
  );
  testWidgets(
    'past payment fallback shows same owner records when none match',
    (tester) async {
      final service = FakeSubscriptions();
      final unrelated = Transaction(
        id: 'a',
        userId: 'child',
        amount: '33.00',
        type: 'expense',
        merchant: 'Farklı harcama',
        occurredAt: '2025-01-01T00:00:00Z',
        source: 'manual',
      );
      await tester.pumpWidget(
        host(service, [unrelated, tx('other', 'parent', 'Başkasının kaydı')]),
      );
      await open(tester);
      await tester.tap(find.text('Geçmiş tek kayıt'));
      await tester.pumpAndSettle();
      expect(find.text('Farklı harcama'), findsOneWidget);
      expect(find.text('Başkasının kaydı'), findsNothing);
      expect(find.textContaining('Benzer kayıt bulunamadı'), findsOneWidget);
    },
  );
  testWidgets('changing recurring type clears an incompatible category', (
    tester,
  ) async {
    final service = FakeSubscriptions();
    await tester.pumpWidget(host(service, []));
    await open(tester);
    await tester.tap(find.text('Gider').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gelir').last);
    await tester.pumpAndSettle();
    expect(find.text('Kategori seçme'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('selected past payment can be edited after the manager closes', (
    tester,
  ) async {
    final subscriptions = FakeSubscriptions();
    final transactions = FakeTransactions();
    var changed = 0;
    await tester.pumpWidget(
      host(
        subscriptions,
        [tx('one', 'child', 'Gerçek kayıt', subscriptionId: 's')],
        transactionsService: transactions,
        changed: () => changed++,
      ),
    );
    await open(tester);
    await tester.tap(find.text('Geçmiş tek kayıt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gerçek kayıt'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Seçili geçmiş kaydı güncelle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Seçili geçmiş kaydı güncelle'));
    await tester.pumpAndSettle();
    expect(find.text('Geçmiş kaydı düzenle'), findsOneWidget);
    await tester.ensureVisible(find.text('İşlemi güncelle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('İşlemi güncelle'));
    await tester.pumpAndSettle();
    expect(transactions.updates, ['one']);
    expect(changed, 1);
    expect(tester.takeException(), isNull);
  });
  testWidgets('billing date stays on its calendar day', (tester) async {
    await tester.pumpWidget(host(FakeSubscriptions(), []));
    await open(tester);
    expect(find.text('01.01.2030'), findsOneWidget);
  });
}
