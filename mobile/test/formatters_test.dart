import 'dart:convert';
import 'dart:typed_data';

import 'package:cuzdan_kocu_mobile/core/formatters.dart';
import 'package:cuzdan_kocu_mobile/core/voice_service.dart';
import 'package:cuzdan_kocu_mobile/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Turkish kuruş money formatting & arithmetic (İK-2)', () {
    test('parses dot and comma amounts into exact integer kuruş', () {
      expect(amountToKurus('1250.50'), 125050);
      expect(amountToKurus('1.250,50 ₺'), 125050);
      expect(amountToKurus('-450.00'), -45000);
      expect(amountToKurus('0.1'), 10);
      expect(amountToKurus('0.2'), 20);
      // Classic IEEE-754 float trap: 0.1 + 0.2 == 0.30 exactly in kuruş!
      expect(
        formatKurus(amountToKurus('0.10') + amountToKurus('0.20')),
        '0,30 ₺',
      );
    });

    test(
      'renders Turkish currency format with dot thousands and comma kuruş',
      () {
        expect(formatKurus(125050), '1.250,50 ₺');
        expect(formatKurus(-45000), '-450,00 ₺');
        expect(formatKurus(0), '0,00 ₺');
        expect(formatKurus(100000099), '1.000.000,99 ₺');
      },
    );

    test('normalizes Turkish input strings safely', () {
      expect(normalizeAmountInput('1.250,50 ₺'), '1250.50');
      expect(isValidNormalizedAmount('1250.50'), isTrue);
      expect(isValidNormalizedAmount('abc'), isFalse);
    });
  });

  group('Europe/Istanbul timezone & Turkish text helpers (İK-3)', () {
    test(
      'converts late-UTC timestamp to next day in Europe/Istanbul (UTC+3)',
      () {
        expect(formatDateTR('2026-05-14T22:30:00Z'), '15.05.2026');
        expect(formatDateTimeTR('2026-05-14T22:30:00Z'), '15.05.2026 01:30');
        expect(istanbulDateKey('2026-05-14T22:30:00Z'), '2026-05-15');
      },
    );

    test('folds dotted and dotless Turkish I accurately', () {
      expect(toTurkishLower('İSTANBUL IŞIK ŞÖLENİ'), 'istanbul ışık şöleni');
    });

    test('generates stable ISO week IDs', () {
      final week = isoWeekId(DateTime.utc(2026, 5, 18));
      expect(week, startsWith('2026-W'));
      expect(weekIndexFromIsoId('2026-W21'), 21);
    });
  });

  group('Category & envelope type scoping', () {
    const marketGlobal = Category(
      id: 'cat-market',
      userId: null,
      name: 'Market',
      icon: null,
      parentId: null,
      budgetMonthly: null,
    );
    const salaryGlobal = Category(
      id: 'cat-maas',
      userId: null,
      name: 'Maaş',
      icon: null,
      parentId: null,
      budgetMonthly: null,
    );
    const closedCustomZarf = Category(
      id: 'cat-closed',
      userId: 'u1',
      name: 'Özel Zarf',
      icon: null,
      parentId: null,
      budgetMonthly: '0.00',
    );
    const openCustomZarf = Category(
      id: 'cat-open',
      userId: 'u1',
      name: 'Kahve Zarfı',
      icon: null,
      parentId: null,
      budgetMonthly: '750.00',
    );

    test(
      'separates income and expense categories and hides closed envelopes',
      () {
        final all = <Category>[
          marketGlobal,
          salaryGlobal,
          closedCustomZarf,
          openCustomZarf,
        ];
        final expenses = categoriesForType(all, TransactionType.expense);
        final incomes = categoriesForType(all, TransactionType.income);

        expect(
          expenses.map((Category c) => c.id),
          containsAll(<String>['cat-market', 'cat-open']),
        );
        expect(expenses.map((Category c) => c.id), isNot(contains('cat-maas')));
        expect(
          expenses.map((Category c) => c.id),
          isNot(contains('cat-closed')),
        );
        expect(incomes.map((Category c) => c.id), <String>['cat-maas']);
      },
    );
  });

  group('Recurring payment history & WAV PCM wrapper', () {
    test(
      'tracks paid total and latest price increase by subscription_id FK',
      () {
        const sub = SubscriptionItem(
          id: 'sub-1',
          userId: 'u1',
          name: 'İnternet',
          merchant: 'TürkNet',
          amount: '499.90',
          type: TransactionType.expense,
          billingCycle: BillingCycle.monthly,
          recurrenceInterval: 1,
          recurrenceUnit: RecurrenceUnit.month,
          recurrenceLabel: 'Aylık',
          nextBillingDate: '2026-06-01',
          categoryId: 'cat-fatura',
          isActive: true,
          detectedFromTransactions: false,
          usageScore: null,
          monthlyEquivalent: '499.90',
        );

        final txs = <TransactionItem>[
          const TransactionItem(
            id: 'tx-old',
            userId: 'u1',
            amount: '399.90',
            type: TransactionType.expense,
            categoryId: 'cat-fatura',
            subscriptionId: 'sub-1',
            description: null,
            merchant: 'TürkNet',
            occurredAt: '2026-04-01T09:00:00Z',
            source: TransactionSource.recurring,
            receiptImageUrl: null,
          ),
          const TransactionItem(
            id: 'tx-new',
            userId: 'u1',
            amount: '499.90',
            type: TransactionType.expense,
            categoryId: 'cat-fatura',
            subscriptionId: 'sub-1',
            description: null,
            merchant: 'TürkNet',
            occurredAt: '2026-05-01T09:00:00Z',
            source: TransactionSource.recurring,
            receiptImageUrl: null,
          ),
        ];

        expect(subscriptionPaidTotalKurus(txs, sub), 89980);
        expect(subscriptionLatestIncreaseKurus(txs, sub), 10000);
      },
    );

    test('wraps raw PCM16 bytes in valid 44-byte RIFF WAVE header', () {
      final pcm = Uint8List.fromList(<int>[1, 2, 3, 4]);
      final wav = wrapPcm16InWav(pcm, sampleRate: 24000);
      expect(wav.length, 48);
      expect(ascii.decode(wav.sublist(0, 4)), 'RIFF');
      expect(ascii.decode(wav.sublist(8, 12)), 'WAVE');
      expect(ascii.decode(wav.sublist(12, 16)), 'fmt ');
      expect(ascii.decode(wav.sublist(36, 40)), 'data');
    });
  });
}
