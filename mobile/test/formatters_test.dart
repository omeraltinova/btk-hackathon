import 'package:cuzdan_kocu_mobile/core/formatters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

Future<void> main() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('tr_TR');
  group('formatTl', () {
    test('formats whole lira with ,00', () {
      expect(formatTl('1250'), '1.250,00 ₺');
    });
    test('formats decimal dot backend value', () {
      expect(formatTl('1250.50'), '1.250,50 ₺');
    });
    test('formats negative', () {
      expect(formatTl('-450.00'), '-450,00 ₺');
    });
  });
  group('parseTlToBackend', () {
    test('parses Turkish formatted input', () {
      expect(parseTlToBackend('1.250,50'), '1250.50');
    });
    test('parses dot decimal', () {
      expect(parseTlToBackend('1250.50'), '1250.50');
    });
    test('parses comma only', () {
      expect(parseTlToBackend('500,00'), '500.00');
    });
  });
  group('formatDateTr', () {
    test('formats ISO to dd.MM.yyyy', () {
      expect(formatDateTr('2026-05-15T10:00:00Z'), '15.05.2026');
    });
  });
  group('isMinorStatus', () {
    test('minor is kid', () {
      expect(isMinorStatus('minor'), isTrue);
      expect(isMinorStatus('adult'), isFalse);
    });
  });
  group('percentToProgress', () {
    test('converts percent string to 0..1', () {
      expect(percentToProgress('50'), 0.5);
      expect(percentToProgress('100'), 1.0);
      expect(percentToProgress('200'), 1.0);
    });
  });
}
