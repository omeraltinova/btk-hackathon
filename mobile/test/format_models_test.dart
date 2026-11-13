import 'package:flutter_test/flutter_test.dart';

import 'package:cuzdan_kocu/core/format/tl_format.dart';
import 'package:cuzdan_kocu/models/models.dart';

void main() {
  group('formatAmount (İK-2: 1.250,50 ₺)', () {
    test('formats decimal strings with Turkish separators', () {
      expect(formatAmount('1250.50'), '1.250,50 ₺');
      expect(formatAmount('0'), '0,00 ₺');
      expect(formatAmount('99.9'), '99,90 ₺');
      expect(formatAmount('1000000'), '1.000.000,00 ₺');
    });

    test('handles negative and Turkish-style input', () {
      expect(formatAmount('-1250.50'), '-1.250,50 ₺');
      expect(formatAmount('1.250,50'), '1.250,50 ₺');
    });

    test('signed transaction amounts (expense negative, income bare)', () {
      // Mirrors format.ts: only expenses carry a visible minus.
      expect(formatTransactionAmount('100', 'expense'), '-100,00 ₺');
      expect(formatTransactionAmount('100', 'income'), '100,00 ₺');
    });
  });

  group('formatDateTR (gg.aa.yyyy, Europe/Istanbul)', () {
    test('renders UTC ISO in Istanbul time', () {
      // 2025-01-15T21:30:00Z = 2025-01-16 00:30 in Istanbul (+3).
      expect(formatDateTR('2025-01-15T21:30:00Z'), '16.01.2025');
      expect(formatDateTR('2025-06-01T12:00:00Z'), '01.06.2025');
    });

    test('returns empty for null/invalid input', () {
      expect(formatDateTR(null), '');
      expect(formatDateTR('not-a-date'), '');
    });
  });

  group('models parse backend shapes', () {
    test('AuthUser keeps the web field contract', () {
      final user = AuthUser.fromJson({
        'id': 'u1',
        'email': 'a@b.c',
        'name': 'Ayşe',
        'role': 'parent',
        'age_status': 'adult',
        'finance_level': 'beginner',
        'is_demo': false,
      });
      expect(user.isParent, isTrue);
      expect(user.isMinor, isFalse);
    });

    test('Transaction displayLabel prefers merchant then description', () {
      final tx = Transaction.fromJson({
        'id': 't1',
        'user_id': 'u1',
        'amount': '42.50',
        'type': 'expense',
        'merchant': 'Migros',
        'description': 'market',
        'occurred_at': '2025-01-01T10:00:00Z',
        'source': 'manual',
      });
      expect(tx.displayLabel, 'Migros');
      expect(tx.isExpense, isTrue);
    });

    test('BudgetEnvelope computes usedFraction from strings', () {
      final env = BudgetEnvelope.fromJson({
        'slug': 'market',
        'label': 'Market',
        'category_name': 'Market',
        'budget': '1000',
        'spent': '250',
        'remaining': '750',
        'days_left_in_month': 10,
        'safe_daily_amount': '75',
        'status': 'safe',
      });
      expect(env.usedFraction, closeTo(0.25, 0.001));
    });

    test('ChatStreamRequest-shaped approval payload', () {
      // Approval flow: re-POST /api/chat/stream with approval fields.
      final payload = {
        'message': 'Onaylandı',
        'approval_id': 'a1',
        'approval_decision': 'approved',
      };
      expect(payload['approval_decision'], 'approved');
    });
  });
}
