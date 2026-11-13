import 'package:cuzdan_kocu_mobile/core/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('amountToKurus', () {
    test('parses dot decimals', () {
      expect(amountToKurus('1250.50'), 125050);
    });
    test('parses comma decimals', () {
      expect(amountToKurus('-450,00'), -45000);
    });
    test('parses integers', () {
      expect(amountToKurus('100'), 10000);
    });
  });

  group('formatKurus', () {
    test('formats Turkish money', () {
      expect(formatKurus(125050), '1.250,50 ₺');
    });
    test('formats negatives', () {
      expect(formatKurus(-45000), '-450,00 ₺');
    });
    test('formats zero', () {
      expect(formatKurus(0), '0,00 ₺');
    });
  });

  test('formatTransactionAmount signs by type', () {
    expect(formatTransactionAmount('100.00', 'income'), '100,00 ₺');
    expect(formatTransactionAmount('100.00', 'expense'), '-100,00 ₺');
  });

  group('parseMoneyInput', () {
    test('accepts Turkish format', () {
      expect(parseMoneyInput('1.250,50'), '1250.50');
    });
    test('accepts plain decimals', () {
      expect(parseMoneyInput('1250.5'), '1250.50');
    });
    test('rejects invalid', () {
      expect(parseMoneyInput('abc'), isNull);
      expect(parseMoneyInput('0'), isNull);
      expect(parseMoneyInput('-5'), isNull);
    });
  });

  test('formatDateTR renders Istanbul date', () {
    // 22:30 UTC = 01:30 next day in Istanbul (UTC+3).
    expect(formatDateTR('2026-11-13T22:30:00Z'), '14.11.2026');
    expect(formatDateTR('2026-05-15T10:00:00Z'), '15.05.2026');
  });

  group('formatPercentTR', () {
    test('null means no comparison', () {
      expect(formatPercentTR(null), 'Karşılaştırma yok');
    });
    test('prefixes positives', () {
      expect(formatPercentTR('12.5'), '+12,5%');
    });
  });
}
