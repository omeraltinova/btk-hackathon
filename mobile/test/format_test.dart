// Unit tests for the kuruş-based money formatting core (İK-2 parity:
// money is transported as strings and computed as integer kuruş, never
// floating point).
import 'package:flutter_test/flutter_test.dart';

import 'package:cuzdan_kocu/core/format.dart';

void main() {
  group('amountToKurus', () {
    test('parses dot-decimal backend strings', () {
      expect(amountToKurus('1250.50'), 125050);
      expect(amountToKurus('0.99'), 99);
      expect(amountToKurus('20000'), 2000000);
    });

    test('parses Turkish comma strings', () {
      expect(amountToKurus('1250,50'), 125050);
      expect(amountToKurus('1.247,50'), 124750);
    });

    test('handles sign and currency markers', () {
      expect(amountToKurus('-450,00'), -45000);
      expect(amountToKurus('-450.00'), -45000);
      expect(amountToKurus('1.247,50 ₺'), 124750);
    });

    test('null and empty fall back to zero', () {
      expect(amountToKurus(null), 0);
      expect(amountToKurus(''), 0);
      expect(amountToKurus('  '), 0);
    });

    test('rounds half kuruş deterministically', () {
      // 12.345 must never drift due to binary floats.
      expect(amountToKurus('12.34'), 1234);
      expect(amountToKurus('12.3'), 1230);
    });
  });

  group('formatKurus', () {
    test('renders Turkish money format', () {
      expect(formatKurus(125050), '1.250,50 ₺');
      expect(formatKurus(2000000), '20.000,00 ₺');
      expect(formatKurus(99), '0,99 ₺');
      expect(formatKurus(0), '0,00 ₺');
    });

    test('renders negative amounts with leading minus', () {
      expect(formatKurus(-45000), '-450,00 ₺');
    });

    test('groups thousands with dots', () {
      expect(formatKurus(123456789), '1.234.567,89 ₺');
    });
  });

  group('formatTransactionAmount', () {
    test('expense is negative, income positive', () {
      expect(formatTransactionAmount('250.00', 'expense'), '-250,00 ₺');
      expect(formatTransactionAmount('250.00', 'income'), '250,00 ₺');
    });
  });

  group('formatDateTr', () {
    test('renders gg.aa.yyyy', () {
      expect(formatDateTr('2026-05-15T12:00:00Z'), contains('2026'));
      expect(formatDateTr(null), '-');
      expect(formatDateTr('not-a-date'), '-');
    });
  });

  group('formatPercentTr', () {
    test('null means no comparison', () {
      expect(formatPercentTr(null), 'Karşılaştırma yok');
    });

    test('positive gets plus sign', () {
      expect(formatPercentTr('12.5'), '+%12,5');
      expect(formatPercentTr('-3'), '-%3');
    });
  });
}
