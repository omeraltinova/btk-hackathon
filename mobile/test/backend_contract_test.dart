import 'dart:typed_data';

import 'package:cuzdan_kocu/core/sse.dart';
import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const runBackend = bool.fromEnvironment('RUN_BACKEND_INTEGRATION');
const runReceipt = bool.fromEnvironment('RUN_RECEIPT_INTEGRATION');
late TokenResponse parent;
late TokenResponse child;

class TestSession extends SessionController {
  @override
  SessionState build() => SessionState(
    user: parent.user,
    token: parent.accessToken,
    activeProfileUser: child.user,
    activeProfileToken: child.accessToken,
    restoring: false,
  );
}

void main() {
  test('mobile services match the seeded backend and family scope', () async {
    final anonymous = ApiClient(SessionController(), tokenOverride: 'unused');
    final auth = AuthService(anonymous);
    parent = await auth.login('ayse@demo.cuzdan-kocu.app', 'demo123');
    child = await auth.login('elif@demo.cuzdan-kocu.app', 'demo123');
    expect(parent.user.role, 'parent');
    final parentApi = ApiClient(
      SessionController(),
      tokenOverride: parent.accessToken,
    );
    final childApi = ApiClient(
      SessionController(),
      tokenOverride: child.accessToken,
    );
    final parentTransactions = TransactionService(parentApi);
    final childTransactions = TransactionService(childApi);
    final categories = await CategoryService(parentApi).list();
    expect(categories, isNotEmpty);
    await parentTransactions.summary();
    await SubscriptionService(parentApi).list();
    await SavingGoalService(parentApi).list();
    await InsightService(parentApi).list();
    await MemoryService(parentApi).list();
    await ConversationService(parentApi).list();

    final transaction = await parentTransactions.create({
      'amount': '42.35',
      'type': 'expense',
      'merchant': 'Mobil test',
      'occurred_at': DateTime.now().toUtc().toIso8601String(),
      'source': 'manual',
    });
    try {
      expect(
        (await parentTransactions.list()).any((t) => t.id == transaction.id),
        isTrue,
      );
      expect(
        (await childTransactions.list()).any((t) => t.id == transaction.id),
        isFalse,
      );
      final updated = await parentTransactions.update(transaction.id, {
        'amount': '43.55',
      });
      expect(updated.amount, '43.55');
      final container = ProviderContainer(
        overrides: [sessionProvider.overrideWith(TestSession.new)],
      );
      try {
        final session = container.read(sessionProvider.notifier);
        final family = FamilyService(ApiClient(session), session);
        expect(
          (await family.members()).any((m) => m.user.id == child.user.id),
          isTrue,
        );
        await family.overview();
        expect(
          (await TransactionService(
            ApiClient(session),
          ).list()).any((t) => t.id == transaction.id),
          isFalse,
        );
      } finally {
        container.dispose();
      }
    } finally {
      await parentTransactions.delete(transaction.id);
    }
  }, skip: !runBackend);

  test('recurring records and savings goals round-trip', () async {
    final token = await AuthService(
      ApiClient(SessionController(), tokenOverride: 'unused'),
    ).login('ayse@demo.cuzdan-kocu.app', 'demo123');
    final api = ApiClient(
      SessionController(),
      tokenOverride: token.accessToken,
    );
    final recurring = SubscriptionService(api);
    final sub = await recurring.create({
      'name': 'Mobil test kaydı',
      'amount': '80.25',
      'type': 'expense',
      'billing_cycle': 'custom',
      'recurrence_interval': 2,
      'recurrence_unit': 'week',
      'next_billing_date': '2030-01-01',
    });
    try {
      expect(
        (await recurring.update(sub.id, {'amount': '81.50'})).amount,
        '81.50',
      );
      expect((await recurring.list()).any((s) => s.id == sub.id), isTrue);
    } finally {
      await recurring.delete(sub.id);
    }
    final goals = SavingGoalService(api);
    final goal = await goals.create({
      'goal_type': 'accumulation',
      'title': 'Mobil test hedefi',
      'target_amount': '1000.00',
      'current_amount': '100.00',
      'target_date': DateTime.now()
          .toUtc()
          .add(const Duration(days: 365))
          .toIso8601String(),
    });
    try {
      expect((await goals.progress(goal.id)).goal.id, goal.id);
      expect(
        (await goals.update(goal.id, {
          'contribution_amount': '20.00',
        })).currentAmount,
        '120.00',
      );
    } finally {
      await goals.delete(goal.id);
    }
  }, skip: !runBackend);

  test('chat stream and persisted history use the same conversation', () async {
    final token = await AuthService(
      ApiClient(SessionController(), tokenOverride: 'unused'),
    ).login('ayse@demo.cuzdan-kocu.app', 'demo123');
    final stream = SseClient(token.accessToken);
    final events = await stream
        .stream(
          chatStreamUri(),
          chatStreamRequestBody(message: 'Harcamalarımı göster'),
        )
        .toList();
    final start = events.firstWhere((e) => e['type'] == 'message_start');
    final id = start['conversation_id'] as String;
    final conversations = ConversationService(
      ApiClient(SessionController(), tokenOverride: token.accessToken),
    );
    try {
      expect(events.any((e) => e['type'] == 'delta'), isTrue);
      expect(events.last['type'], 'done');
      final thread = await conversations.messages(id);
      expect(thread.messages.any((m) => m.role == 'user'), isTrue);
      expect(thread.messages.any((m) => m.role == 'assistant'), isTrue);
    } finally {
      await conversations.delete(id);
    }
  }, skip: !runBackend);
  test(
    'parent can create, switch to, and remove a scoped child profile',
    () async {
      final auth = AuthService(
        ApiClient(SessionController(), tokenOverride: 'unused'),
      );
      parent = await auth.login('ayse@demo.cuzdan-kocu.app', 'demo123');
      child = await auth.login('elif@demo.cuzdan-kocu.app', 'demo123');
      final container = ProviderContainer(
        overrides: [sessionProvider.overrideWith(TestSession.new)],
      );
      final session = container.read(sessionProvider.notifier);
      final family = FamilyService(ApiClient(session), session);
      final created = await family.createChild(
        name: 'Mobil Test',
        birthDate: '2014-09-05',
        financeLevel: 'child',
      );
      try {
        final switched = await AuthService(
          ApiClient(session),
        ).switchToChild(created.user.id, parent.accessToken);
        expect(switched.user.id, created.user.id);
        final childApi = ApiClient(
          session,
          tokenOverride: switched.accessToken,
        );
        expect((await AuthService(childApi).me()).id, created.user.id);
        final tx = await TransactionService(childApi).create({
          'amount': '15.25',
          'type': 'expense',
          'merchant': 'Mobil çocuk testi',
          'occurred_at': DateTime.now().toUtc().toIso8601String(),
          'source': 'manual',
        });
        expect(
          (await TransactionService(
            childApi,
          ).list()).any((row) => row.id == tx.id),
          isTrue,
        );
        final parentApi = ApiClient(session, tokenOverride: parent.accessToken);
        expect(
          (await TransactionService(
            parentApi,
          ).list()).any((row) => row.id == tx.id),
          isTrue,
        );
        final otherChildApi = ApiClient(
          session,
          tokenOverride: child.accessToken,
        );
        expect(
          (await TransactionService(
            otherChildApi,
          ).list()).any((row) => row.id == tx.id),
          isFalse,
        );
      } finally {
        await family.deleteChild(created.user.id);
        container.dispose();
      }
    },
    skip: !runBackend,
  );
  test('registration, login and account deletion round-trip', () async {
    final anonymous = AuthService(
      ApiClient(SessionController(), tokenOverride: 'unused'),
    );
    final email =
        'mobile-test-${DateTime.now().microsecondsSinceEpoch}@example.com';
    const password = 'testpass123';
    final created = await anonymous.register(
      email: email,
      password: password,
      name: 'Mobil Test',
      role: 'parent',
      birthDate: '1990-05-06',
    );
    final account = AuthService(
      ApiClient(SessionController(), tokenOverride: created.accessToken),
    );
    try {
      expect(created.user.email, email);
      expect(created.user.role, 'parent');
      expect(created.user.birthDate, '1990-05-06');
      final login = await anonymous.login(email, password);
      expect(login.user.id, created.user.id);
      expect((await account.me()).id, created.user.id);
    } finally {
      await account.deleteAccount(password);
    }
  }, skip: !runBackend);
  test(
    'receipt upload returns a candidate and writes only after confirmation',
    () async {
      final auth = AuthService(
        ApiClient(SessionController(), tokenOverride: 'unused'),
      );
      final owner = await auth.login('elif@demo.cuzdan-kocu.app', 'demo123');
      final adult = await auth.login('ayse@demo.cuzdan-kocu.app', 'demo123');
      final sibling = await auth.login('deniz@demo.cuzdan-kocu.app', 'demo123');
      final ownerApi = ApiClient(
        SessionController(),
        tokenOverride: owner.accessToken,
      );
      final ownerTransactions = TransactionService(ownerApi);
      final before = (await ownerTransactions.list())
          .map((item) => item.id)
          .toSet();
      final candidate = await ReceiptService(ownerApi).upload(
        Uint8List.fromList([137, 80, 78, 71]),
        'fixture.png',
        'image/png',
      );
      expect(candidate.merchant, 'Test Market');
      expect(candidate.amount, '125.50');
      expect(candidate.categoryName, 'Market');
      expect(candidate.items.single.name, 'Ekmek');
      expect(
        (await ownerTransactions.list()).map((item) => item.id).toSet(),
        before,
      );
      final created = await ownerTransactions.create({
        'amount': candidate.amount,
        'type': 'expense',
        'merchant': candidate.merchant,
        'category_id': candidate.categoryId,
        'description': candidate.description,
        'occurred_at': candidate.occurredAt,
        'source': 'receipt_ocr',
        'receipt_image_url': candidate.receiptImageUrl,
        'raw_ocr_data': candidate.rawOcrData,
      });
      try {
        expect(created.userId, owner.user.id);
        expect(created.source, 'receipt_ocr');
        expect(created.receiptImageUrl, contains(owner.user.id));
        final parentApi = ApiClient(
          SessionController(),
          tokenOverride: adult.accessToken,
        );
        final siblingApi = ApiClient(
          SessionController(),
          tokenOverride: sibling.accessToken,
        );
        expect(
          (await TransactionService(
            parentApi,
          ).list()).any((row) => row.id == created.id),
          isTrue,
        );
        expect(
          (await TransactionService(
            siblingApi,
          ).list()).any((row) => row.id == created.id),
          isFalse,
        );
      } finally {
        await ownerTransactions.delete(created.id);
      }
    },
    skip: !runReceipt,
  );
}
