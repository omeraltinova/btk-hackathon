import 'package:cuzdan_kocu/core/config/app_config.dart';
import 'package:cuzdan_kocu/core/utils/category_groups.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/utils/iso_week.dart';
import 'package:cuzdan_kocu/core/utils/money_input.dart';
import 'package:cuzdan_kocu/core/utils/recurring_analysis.dart';
import 'package:cuzdan_kocu/models/finance_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('tr_TR');
  });

  group('Integer kuruş monetary formatting (İK-2)', () {
    test('parses decimal strings cleanly without floating-point drift', () {
      expect(amountToKurus('1250.50'), 125050);
      expect(amountToKurus('1.250,50'), 125050);
      expect(amountToKurus('-450.00'), -45000);
      expect(amountToKurus('0.05'), 5);
      expect(amountToKurus('19.99'), 1999);
      expect(amountToKurus(''), 0);
      expect(amountToKurus(null), 0);
    });

    test('renders Turkish currency as 1.250,50 ₺', () {
      expect(formatKurus(125050), '1.250,50 ₺');
      expect(formatKurus(-45000), '-450,00 ₺');
      expect(formatKurus(0), '0,00 ₺');
      expect(formatKurus(100000099), '1.000.000,99 ₺');
    });

    test('signs transaction amounts by income/expense', () {
      expect(formatTransactionAmount('250.00', 'income'), '250,00 ₺');
      expect(formatTransactionAmount('250.00', 'expense'), '-250,00 ₺');
    });

    test('normalizes Turkish amount inputs for API submission', () {
      expect(normalizeAmountInput('1.250,50'), '1250.50');
      expect(normalizeAmountInput('89,9'), '89.9');
      expect(isValidAmount(normalizeAmountInput('1.250,50')), isTrue);
      expect(isValidAmount('abc'), isFalse);
      expect(isValidAmount('12.345'), isFalse);
      expect(amountInput('1250.50'), '1250,50');
    });
  });

  group('Turkish dates & Europe/Istanbul timezone (İK-3)', () {
    test('shifts UTC midnight boundary into Europe/Istanbul (UTC+3)', () {
      // 2026-05-14T22:30:00Z is 2026-05-15 01:30 in Europe/Istanbul
      expect(formatDateTR('2026-05-14T22:30:00Z'), '15.05.2026');
      expect(formatDateTimeTR('2026-05-14T22:30:00Z'), '15.05.2026 01:30');
      expect(istanbulDateKey('2026-05-14T22:30:00Z'), '2026-05-15');
      expect(istanbulMonthKey('2026-05-14T22:30:00Z'), '2026-05');
    });

    test('keeps pure YYYY-MM-DD dates on the exact same calendar day', () {
      expect(formatDateTR('2014-09-05'), '05.09.2014');
      expect(formatDateKeyTR('2026-05-01'), '01.05.2026');
      expect(formatMonthKeyTR('2026-05'), 'Mayıs 2026');
    });

    test('computes next Monday label in Turkish', () {
      // Saturday 2026-05-16 -> next Monday is 2026-05-18
      final label = nextMondayLabelTR(DateTime.utc(2026, 5, 16, 12));
      expect(label, 'Pazartesi, 18 Mayıs');

      // Monday 2026-05-18 -> next Monday is 2026-05-25
      final nextWeek = nextMondayLabelTR(DateTime.utc(2026, 5, 18, 12));
      expect(nextWeek, 'Pazartesi, 25 Mayıs');
    });

    test('handles Turkish dotted/dotless case folding', () {
      expect(turkishLower('İSTANBUL IŞIK'), 'istanbul ışık');
      expect(turkishUpper('giriş fişi'), 'GİRİŞ FİŞİ');
      expect(turkishCapitalize('istanbul'), 'İstanbul');
      expect(turkishCapitalize('ısparta'), 'Isparta');
    });
  });

  group('Category groups & envelope filtering', () {
    final categories = <CategoryModel>[
      const CategoryModel(id: 'c-salary', name: 'Maaş'),
      const CategoryModel(id: 'c-market', name: 'Market'),
      const CategoryModel(
        id: 'c-open-env',
        userId: 'u1',
        name: 'Tatil Zarfı',
        budgetMonthly: '2500.00',
      ),
      const CategoryModel(
        id: 'c-closed-env',
        userId: 'u1',
        name: 'Kapalı Zarf',
        budgetMonthly: '0.00',
      ),
      const CategoryModel(
        id: 'c-custom-inc',
        userId: 'u1',
        name: 'Kira Geliri',
      ),
    ];

    test('filters income vs expense categories accurately', () {
      final incomeIds = categoriesForType(
        categories,
        'income',
      ).map((c) => c.id).toList();
      final expenseIds = categoriesForType(
        categories,
        'expense',
      ).map((c) => c.id).toList();

      expect(incomeIds, containsAll(<String>['c-salary', 'c-custom-inc']));
      expect(incomeIds, isNot(contains('c-market')));
      expect(incomeIds, isNot(contains('c-open-env')));
      expect(incomeIds, isNot(contains('c-closed-env')));

      expect(expenseIds, containsAll(<String>['c-market', 'c-open-env']));
      expect(expenseIds, isNot(contains('c-salary')));
      expect(expenseIds, isNot(contains('c-closed-env')));
    });
  });

  group('Recurring payment matching & ISO week rotation', () {
    const sub = SubscriptionModel(
      id: 'sub-1',
      userId: 'u1',
      name: 'Netflix',
      amount: '229.99',
      type: 'expense',
      billingCycle: 'monthly',
      recurrenceInterval: 1,
      recurrenceUnit: 'month',
      recurrenceLabel: 'Ayda bir',
      merchant: 'Netflix',
      isActive: true,
      detectedFromTransactions: false,
      monthlyEquivalent: '229.99',
    );

    final txs = <TransactionModel>[
      const TransactionModel(
        id: 'tx-fk-new',
        userId: 'u1',
        subscriptionId: 'sub-1',
        amount: '249.99',
        type: 'expense',
        merchant: 'Netflix',
        source: 'recurring',
        occurredAt: '2026-05-01T10:00:00Z',
      ),
      const TransactionModel(
        id: 'tx-fk-old',
        userId: 'u1',
        subscriptionId: 'sub-1',
        amount: '229.99',
        type: 'expense',
        merchant: 'Netflix',
        source: 'recurring',
        occurredAt: '2026-04-01T10:00:00Z',
      ),
      const TransactionModel(
        id: 'tx-other-fk',
        userId: 'u1',
        subscriptionId: 'sub-2',
        amount: '229.99',
        type: 'expense',
        merchant: 'Netflix',
        source: 'recurring',
        occurredAt: '2026-05-02T10:00:00Z',
      ),
    ];

    test('prioritizes authoritative subscription_id FK and computes delta', () {
      final history = subscriptionPaymentHistory(txs, sub);
      expect(history.map((t) => t.id).toList(), <String>[
        'tx-fk-new',
        'tx-fk-old',
      ]);
      expect(subscriptionPaidTotal(txs, sub), 47998);
      expect(subscriptionLatestIncrease(txs, sub), 2000);
    });

    test('computes ISO week identifiers cleanly', () {
      expect(getIsoWeekId(DateTime.utc(2026, 1, 1)), '2026-W01');
      expect(weekIndexFromId('2026-W19'), 19);
    });

    test('normalizes API URLs cleanly', () {
      expect(
        AppConfig.normalizeBaseUrl('192.168.1.5:8000/'),
        'http://192.168.1.5:8000',
      );
      expect(
        AppConfig.resolveUrl('/api/auth/me', 'https://api.example.com/'),
        'https://api.example.com/api/auth/me',
      );
    });
  });
}
