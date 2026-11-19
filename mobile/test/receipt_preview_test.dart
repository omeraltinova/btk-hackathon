import 'dart:convert';

import 'package:cuzdan_kocu/data/api_client.dart';
import 'package:cuzdan_kocu/data/models.dart';
import 'package:cuzdan_kocu/data/services.dart';
import 'package:cuzdan_kocu/data/session.dart';
import 'package:cuzdan_kocu/features/receipts/receipt_confirm_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class ReceiptSession extends SessionController {
  @override
  SessionState build() => const SessionState(
    user: AuthUser(
      id: 'u',
      email: 'u@example.com',
      name: 'Ayşe',
      role: 'parent',
      financeLevel: 'beginner',
      isDemo: false,
    ),
    token: 'token',
    restoring: false,
  );
}

class ReceiptTransactions extends TransactionService {
  ReceiptTransactions()
    : super(ApiClient(SessionController(), tokenOverride: 'test'));
  Map<String, dynamic>? saved;
  @override
  Future<Transaction> create(Map<String, dynamic> payload) async {
    saved = payload;
    return Transaction(
      id: 't',
      userId: 'u',
      amount: payload['amount'] as String,
      type: 'expense',
      merchant: payload['merchant'] as String?,
      occurredAt: payload['occurred_at'] as String,
      source: 'receipt_ocr',
    );
  }
}

void main() {
  testWidgets(
    'receipt review displays the selected image without fetching the storage URL',
    (tester) async {
      final bytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/lXcAAAAASUVORK5CYII=',
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sessionProvider.overrideWith(ReceiptSession.new)],
          child: MaterialApp(
            home: ReceiptConfirmDialog(
              localPreview: bytes,
              categories: const [],
              candidate: const ReceiptCandidate(
                amount: '10.00',
                occurredAt: '2026-05-15T10:00:00Z',
                description: 'OCR açıklaması',
                receiptImageUrl: 'http://inaccessible/receipt.png',
                rawOcrData: {},
                items: [],
                confidence: '0.8',
              ),
            ),
          ),
        ),
      );
      final image = tester.widget<Image>(find.byType(Image).first);
      expect(image.image, isA<MemoryImage>());
      expect(find.text('OCR açıklaması'), findsOneWidget);
    },
  );
  testWidgets(
    'receipt confirmation preserves the Istanbul timestamp and OCR note',
    (tester) async {
      final service = ReceiptTransactions();
      final bytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/lXcAAAAASUVORK5CYII=',
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith(ReceiptSession.new),
            transactionServiceProvider.overrideWithValue(service),
          ],
          child: MaterialApp(
            home: ReceiptConfirmDialog(
              localPreview: bytes,
              categories: const [],
              candidate: const ReceiptCandidate(
                merchant: 'Market',
                amount: '10.00',
                occurredAt: '2026-05-15T22:30:00Z',
                description: 'OCR açıklaması',
                receiptImageUrl: 'http://inaccessible/receipt.png',
                rawOcrData: {},
                items: [],
                confidence: '0.8',
              ),
            ),
          ),
        ),
      );
      expect(find.text('16.05.2026 01:30'), findsOneWidget);
      await tester.ensureVisible(find.text('Fişi işleme dönüştür'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fişi işleme dönüştür'));
      await tester.pumpAndSettle();
      expect(
        DateTime.parse(service.saved!['occurred_at'] as String),
        DateTime.utc(2026, 5, 15, 22, 30),
      );
      expect(service.saved!['description'], 'OCR açıklaması');
    },
  );
}
