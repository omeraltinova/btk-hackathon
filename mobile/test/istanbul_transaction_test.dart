import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/features/transactions/transaction_edit_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'transactions_flow_test.dart' as fake;
import 'package:cuzdan_kocu/data/session.dart';

void main() {
  for (final entry in <(String, String)>[
    ('2026-05-15T22:30:00Z', '16.05.2026 01:30'),
    ('2015-11-08T00:30:00Z', '08.11.2015 03:30'),
    ('2015-11-08T01:30:00Z', '08.11.2015 03:30'),
  ]) {
    testWidgets('editing ${entry.$1} preserves the instant', (tester) async {
      Map<String, dynamic>? saved;
      final transaction = Transaction(
        id: 't',
        userId: 'u',
        amount: '12.00',
        type: 'expense',
        merchant: 'Market',
        occurredAt: entry.$1,
        source: 'manual',
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith(fake.TransactionSession.new),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: TransactionEditDialog(
                transaction: transaction,
                categories: const [],
                onSave: (payload) async {
                  saved = payload;
                },
              ),
            ),
          ),
        ),
      );
      expect(find.text(entry.$2), findsOneWidget);
      await tester.ensureVisible(find.text('İşlemi güncelle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('İşlemi güncelle'));
      await tester.pumpAndSettle();
      expect(
        DateTime.parse(saved!['occurred_at'] as String),
        DateTime.parse(entry.$1),
      );
    });
  }
}
