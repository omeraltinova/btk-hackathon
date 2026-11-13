import 'package:cuzdan_kocu/core/format/tl_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TlFormat.money', () {
    test('formats API decimals as Turkish lira', () {
      expect(TlFormat.money('1250.50'), '1.250,50 ₺');
      expect(TlFormat.money('0'), '0,00 ₺');
      expect(TlFormat.money('-450.00'), '-450,00 ₺');
      expect(TlFormat.money('1234567.89'), '1.234.567,89 ₺');
    });

    test('formats computed lira values without unit confusion', () {
      expect(TlFormat.moneyFromLira(230), '230,00 ₺');
      expect(TlFormat.moneyFromLira(-2.3), '-2,30 ₺');
      expect(TlFormat.moneyFromLira(1250.5), '1.250,50 ₺');
    });

    test('formats signed transaction amounts', () {
      expect(TlFormat.transactionAmount('1250.50', 'expense'), '-1.250,50 ₺');
      expect(TlFormat.transactionAmount('1250.50', 'income'), '1.250,50 ₺');
    });
  });

  group('TlFormat.tryParseKurus', () {
    test('accepts Turkish and machine formats', () {
      expect(TlFormat.tryParseKurus('1.250,50'), 125050);
      expect(TlFormat.tryParseKurus('1250.50'), 125050);
      expect(TlFormat.tryParseKurus('1.250'), 125000);
      expect(TlFormat.tryParseKurus('1250'), 125000);
      expect(TlFormat.tryParseKurus('₺ 1.250,5'), 125050);
      expect(TlFormat.tryParseKurus('-450,00'), -45000);
      expect(TlFormat.tryParseKurus('12,345'), 1234);
    });

    test('rejects malformed input', () {
      expect(TlFormat.tryParseKurus(''), isNull);
      expect(TlFormat.tryParseKurus('abc'), isNull);
      expect(TlFormat.tryParseKurus('1,2,3'), isNull);
    });
  });

  group('TlFormat dates', () {
    test('formats ISO timestamps in Europe/Istanbul', () {
      expect(TlFormat.date('2026-05-15T09:15:00Z'), '15.05.2026');
      expect(TlFormat.dateTime('2026-05-15T09:15:00Z'), '15.05.2026 12:15');
      expect(TlFormat.time('2026-05-15T09:15:00Z'), '12:15');
      expect(TlFormat.date('2026-05-15'), '15.05.2026');
      expect(TlFormat.parseDateTime('2026-05-15')!.day, 15);
      expect(TlFormat.dayMonth('2026-05-15'), '15.05');
      expect(TlFormat.dayMonth('gecersiz'), '—');
    });

    test('round-trips a local Istanbul timestamp', () {
      final local = DateTime(2026, 5, 15, 14, 30);
      final iso = TlFormat.toApiTimestamp(local);
      expect(TlFormat.dateTime(iso), '15.05.2026 14:30');
    });

    test('formats percentages with Turkish comma', () {
      expect(TlFormat.percent('12.5'), '+12,5%');
      expect(TlFormat.percent('-3.2'), '-3,2%');
      expect(TlFormat.percent(null), 'Karşılaştırma yok');
    });
  });

  test('money input sanitizer keeps Turkish thousands and decimals', () {
    expect(MoneyInputFormatter.sanitize('1.250,50'), '1.250,50');
    expect(MoneyInputFormatter.sanitize('1250.50'), '1250.50');
    expect(MoneyInputFormatter.sanitize('12,3456'), '12,34');
    expect(MoneyInputFormatter.sanitize('abc12,5'), '12,5');
    expect(MoneyInputFormatter.sanitize('1.250'), '1.250');
  });

  test('Turkish lowercase handles dotted/dotless i', () {
    expect(TlFormat.trLower('İŞLEM'), 'işlem');
    expect(TlFormat.trLower('ISPARTA'), 'ısparta');
  });
}
