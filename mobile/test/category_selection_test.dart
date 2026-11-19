import 'package:cuzdan_kocu/data/category_groups.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/features/transactions/transaction_edit_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const categories = [
    Category(id: 'market', name: 'Market'),
    Category(id: 'maas', name: 'Maaş'),
    Category(
      id: 'open',
      userId: 'user',
      name: 'Tatil',
      budgetMonthly: '100.00',
    ),
    Category(id: 'closed', userId: 'user', name: 'Okul', budgetMonthly: '0.00'),
  ];
  test(
    'open decimal-budget envelopes remain available as expense categories',
    () {
      final ids = categoriesForType(categories, 'expense').map((c) => c.id);
      expect(ids, contains('open'));
      expect(ids, isNot(contains('closed')));
      expect(
        categoriesForType(categories, 'income').map((c) => c.id),
        isNot(contains('open')),
      );
    },
  );
  testWidgets('changing transaction type clears the incompatible category', (
    tester,
  ) async {
    const transaction = Transaction(
      id: 't',
      userId: 'u',
      amount: '12.00',
      type: 'expense',
      categoryId: 'market',
      occurredAt: '2026-05-01T10:00:00Z',
      source: 'manual',
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: TransactionEditDialog(
              transaction: transaction,
              categories: categories,
              onSave: (_) async {},
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Gider').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gelir').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Kategori seçme'), findsOneWidget);
  });
}
