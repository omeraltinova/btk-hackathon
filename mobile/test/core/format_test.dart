import 'package:flutter_test/flutter_test.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/format/text_case.dart';

void main() {
  test('uppercases Turkish text with dotted capital I', () {
    expect(upperTr('birikim'), 'BİRİKİM');
    expect(upperTr('ışık'), 'IŞIK');
    expect(upperTr('ağustos'), 'AĞUSTOS');
  });

  group('Money', () {
    test('parses API decimal strings into kuruş', () {
      expect(Money.fromApi('1250.50'), 125050);
      expect(Money.fromApi('-450.00'), -45000);
      expect(Money.fromApi('1250'), 125000);
      expect(Money.fromApi('0.5'), 50);
      expect(Money.fromApi('0.05'), 5);
    });

    test('parses Turkish user input', () {
      expect(Money.parseInput('1.250,50 ₺'), 125050);
      expect(Money.parseInput('1.250'), 125000);
      expect(Money.parseInput('1250,5'), 125050);
      expect(Money.parseInput('12.5'), 1250);
      expect(Money.parseInput('1.250.000,00 TL'), 125000000);
      expect(Money.parseInput('-30,00'), -3000);
      expect(Money.parseInput('abc'), isNull);
      expect(Money.parseInput('   '), isNull);
    });

    test('formats Turkish money', () {
      expect(Money.formatKurus(125050), '1.250,50 ₺');
      expect(Money.formatKurus(-45000), '-450,00 ₺');
      expect(Money.formatKurus(0), '0,00 ₺');
      expect(Money.formatKurus(123456789), '1.234.567,89 ₺');
      expect(Money.formatKurus(500, signed: true), '+5,00 ₺');
      expect(Money.formatApi('1250.5'), '1.250,50 ₺');
    });

    test('converts back to API strings', () {
      expect(Money.toApi(125050), '1250.50');
      expect(Money.toApi(-5), '-0.05');
    });

    test('formats percentages with a comma and an explicit sign', () {
      expect(Money.formatPercent(null), 'Karşılaştırma yok');
      expect(Money.formatPercent('12.5'), '+12,5%');
      expect(Money.formatPercent('-3'), '-3%');
      expect(Money.formatPercent('0'), '0%');
    });
  });

  group('Dates (Europe/Istanbul)', () {
    test('formats instants in Istanbul time', () {
      expect(formatDate(DateTime.utc(2026, 5, 15, 12)), '15.05.2026');
      expect(formatDateTime(DateTime.utc(2026, 5, 15, 22, 30)), '16.05.2026 01:30');
      expect(formatTime(DateTime.utc(2026, 5, 15, 11, 5)), '14:05');
    });

    test('formats API date and datetime strings', () {
      expect(formatApiDate('2026-05-15'), '15.05.2026');
      expect(formatApiDate('2026-05-15T10:00:00+03:00'), '15.05.2026');
      expect(formatApiDateTime('2026-05-15T07:00:00Z'), '15.05.2026 10:00');
    });

    test('converts Istanbul wall-clock input to UTC for the API', () {
      expect(toApiDateTime(DateTime(2026, 5, 15, 14, 30)), '2026-05-15T11:30:00.000Z');
      expect(toApiDate(DateTime(2026, 5, 1)), '2026-05-01');
    });

    test('labels months in Turkish', () {
      expect(monthLabel(DateTime(2026, 5)), 'Mayıs 2026');
      expect(monthLabel(DateTime(2026, 8)), 'Ağustos 2026');
    });
  });
}
