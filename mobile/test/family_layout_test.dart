import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/family/family_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const parent = AuthUser(
  id: 'p',
  email: 'p@example.com',
  name: 'Ayşe',
  role: 'parent',
  age: 38,
  ageStatus: 'adult',
  financeLevel: 'beginner',
  isDemo: false,
);
const child = AuthUser(
  id: 'c',
  email: 'c@example.com',
  name: 'Elif',
  role: 'child',
  birthDate: '2014-09-05',
  age: 12,
  ageStatus: 'minor',
  financeLevel: 'child',
  isDemo: false,
);

class FamilySession extends SessionController {
  @override
  SessionState build() =>
      const SessionState(user: parent, token: 'token', restoring: false);
}

class FakeFamily extends FamilyService {
  FakeFamily()
    : super(
        ApiClient(SessionController(), tokenOverride: 'token'),
        SessionController(),
      );
  final rows = <FamilyMember>[
    const FamilyMember(user: parent, createdAt: '', updatedAt: ''),
    const FamilyMember(user: child, createdAt: '', updatedAt: ''),
  ];
  @override
  Future<List<FamilyMember>> members() async => List.of(rows);
  @override
  Future<FamilyOverview> overview() async => const FamilyOverview(
    periodStart: '2026-05-01T00:00:00Z',
    periodEnd: '2026-06-01T00:00:00Z',
    totalIncome: '12000.00',
    totalExpense: '2500.00',
    totalBalance: '9500.00',
    totalRecurringMonthly: '200.00',
    members: [
      FamilyMemberFinance(
        userId: 'p',
        name: 'Ayşe',
        role: 'parent',
        income: '12000.00',
        expense: '2500.00',
        balance: '9500.00',
        expenseSharePercent: '100.00',
        recurringMonthly: '200.00',
        recurringCount: 1,
        transactionCount: 2,
        receiptTransactionCount: 0,
        categoryBreakdown: [],
      ),
    ],
  );
  @override
  Future<FamilyMember> createChild({
    required String name,
    required String birthDate,
    required String financeLevel,
  }) async {
    final member = FamilyMember(
      user: AuthUser(
        id: 'new',
        email: 'new@example.com',
        name: name,
        role: 'child',
        birthDate: birthDate,
        financeLevel: financeLevel,
        isDemo: false,
      ),
      createdAt: '',
      updatedAt: '',
    );
    rows.add(member);
    return member;
  }
}

void main() {
  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('family page shows profiles and creates a child at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final family = FakeFamily();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith(FamilySession.new),
            familyServiceProvider.overrideWithValue(family),
          ],
          child: const MaterialApp(home: Scaffold(body: FamilyPage())),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Kişi detayını aç'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kişi detayını aç'));
      await tester.pumpAndSettle();
      for (var i = 0; i < 35; i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -350));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'scroll $i');
      }
      await tester.scrollUntilVisible(
        find.text('Yeni profil ekle'),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText).first, 'Deniz');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.ensureVisible(find.text('Aile üyesi ekle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aile üyesi ekle'));
      await tester.pumpAndSettle();
      expect(family.rows.any((m) => m.user.name == 'Deniz'), isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}
