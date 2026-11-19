import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/transactions/transaction_edit_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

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

const transaction = Transaction(
  id: 't',
  userId: 'p',
  amount: '12.00',
  type: 'expense',
  merchant: 'Market',
  categoryId: 'archived',
  occurredAt: '2026-05-15T10:00:00Z',
  source: 'manual',
);
void main() {
  testWidgets(
    'edit preserves an unavailable category and displays backend errors in the dialog',
    (tester) async {
      Map<String, dynamic>? submitted;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sessionProvider.overrideWith(TestSession.new)],
          child: MaterialApp(
            home: Scaffold(
              body: TransactionEditDialog(
                transaction: transaction,
                categories: const [],
                onSave: (payload) async {
                  submitted = payload;
                  throw ApiException(500, 'Kayıt güncellenemedi.');
                },
              ),
            ),
          ),
        ),
      );
      expect(find.text('Mevcut kategori (kullanılamıyor)'), findsOneWidget);
      await tester.ensureVisible(find.text('İşlemi güncelle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('İşlemi güncelle'));
      await tester.pumpAndSettle();
      expect(submitted?['category_id'], 'archived');
      expect(find.text('Kayıt güncellenemedi.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'edit rejects a zero amount and refuses writes after profile change',
    (tester) async {
      final container = ProviderContainer(
        overrides: [sessionProvider.overrideWith(TestSession.new)],
      );
      addTearDown(container.dispose);
      var calls = 0;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: TransactionEditDialog(
                transaction: transaction,
                categories: const [],
                onSave: (_) async {
                  calls++;
                },
              ),
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField).first, '0');
      await tester.ensureVisible(find.text('İşlemi güncelle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('İşlemi güncelle'));
      await tester.pumpAndSettle();
      expect(
        find.text('Tutarı 1250,50 biçiminde girer misin?'),
        findsOneWidget,
      );
      expect(calls, 0);
      await tester.enterText(find.byType(TextField).first, '12,00');
      (container.read(sessionProvider.notifier) as TestSession).switchChild();
      await tester.pump();
      await tester.ensureVisible(find.text('İşlemi güncelle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('İşlemi güncelle'));
      await tester.pumpAndSettle();
      expect(
        find.text('Profil değişti. İşlemi yeniden açıp düzenle.'),
        findsOneWidget,
      );
      expect(calls, 0);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
