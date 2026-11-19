import 'dart:convert';
import 'dart:typed_data';

import 'package:cuzdan_kocu/core/audio/wav_encoder.dart';
import 'package:cuzdan_kocu/core/format/category_groups.dart';
import 'package:cuzdan_kocu/core/format/datetime_tr.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/format/recurring_analysis.dart';
import 'package:cuzdan_kocu/core/models/models.dart';
import 'package:cuzdan_kocu/core/network/api_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('money format & kurus math', () {
    test('parses comma/dot strings into integer kurus accurately', () {
      expect(amountToKurus('1250,50'), 125050);
      expect(amountToKurus('1250.50'), 125050);
      expect(amountToKurus('0.00'), 0);
      expect(amountToKurus('-42,75'), -4275);
      expect(amountToKurus(null), 0);
    });

    test('formats kurus in Turkish locale style', () {
      expect(formatKurus(125050), '1.250,50 ₺');
      expect(formatKurus(0), '0,00 ₺');
      expect(formatKurus(-4275), '-42,75 ₺');
    });

    test('normalizes and validates user amount input', () {
      expect(normalizeAmountInput('1.250,50 ₺'), '1250.50');
      expect(isValidPositiveAmount('250,00'), isTrue);
      expect(isValidPositiveAmount('0,00'), isFalse);
      expect(isValidPositiveAmount('abc'), isFalse);
    });
  });

  group('Europe/Istanbul datetime & ISO week helpers', () {
    test('converts UTC timestamp crossing midnight to Istanbul local date', () {
      // 2026-05-01 22:30:00Z is 2026-05-02 01:30:00 in Europe/Istanbul (UTC+3).
      expect(formatDateTR('2026-05-01T22:30:00Z'), '02.05.2026');
    });

    test('ISO week ID and quiz index work deterministically', () {
      final weekId = getIsoWeekId(DateTime(2026, 1, 5));
      expect(weekId, '2026-W02');
      expect(weekIndexFromId(weekId), 2);
    });
  });

  group('category filtering & sorting', () {
    final categories = [
      const Category(
        id: '1',
        userId: null,
        name: 'Market',
        icon: null,
        parentId: null,
        budgetMonthly: '3500',
      ),
      const Category(
        id: '2',
        userId: null,
        name: 'Maaş',
        icon: null,
        parentId: null,
        budgetMonthly: null,
      ),
      const Category(
        id: '3',
        userId: null,
        name: 'Harçlık',
        icon: null,
        parentId: null,
        budgetMonthly: null,
      ),
    ];

    test('filters categories cleanly by transaction type', () {
      final income = categoriesForType(categories, 'income').map((c) => c.name).toList();
      final expense = categoriesForType(categories, 'expense').map((c) => c.name).toList();
      expect(income, containsAll(<String>['Maaş', 'Harçlık']));
      expect(income, isNot(contains('Market')));
      expect(expense, contains('Market'));
    });

    test('detects envelope state cleanly', () {
      expect(isEnvelopeCategory(categories[0]), isTrue);
      expect(isClosedEnvelope(categories[0]), isFalse);
    });
  });

  group('recurring analysis & matching', () {
    const netflix = Subscription(
      id: 'sub-1',
      userId: 'u-1',
      name: 'Netflix',
      merchant: 'Netflix',
      amount: '229.99',
      type: 'expense',
      billingCycle: 'monthly',
      recurrenceInterval: 1,
      recurrenceUnit: 'month',
      recurrenceLabel: 'Aylık',
      nextBillingDate: '2026-06-01',
      categoryId: null,
      isActive: true,
      detectedFromTransactions: false,
      usageScore: null,
    );

    final txs = [
      const AppTransaction(
        id: 't-1',
        userId: 'u-1',
        amount: '189.99',
        type: 'expense',
        categoryId: null,
        subscriptionId: 'sub-1',
        description: null,
        merchant: 'Netflix',
        occurredAt: '2026-03-01T10:00:00Z',
        source: 'recurring',
        receiptImageUrl: null,
      ),
      const AppTransaction(
        id: 't-2',
        userId: 'u-1',
        amount: '229.99',
        type: 'expense',
        categoryId: null,
        subscriptionId: 'sub-1',
        description: null,
        merchant: 'Netflix',
        occurredAt: '2026-04-01T10:00:00Z',
        source: 'recurring',
        receiptImageUrl: null,
      ),
    ];

    test('computes payment history and latest price delta', () {
      expect(subscriptionMonthlyEstimateKurus(netflix), 22999);
      expect(subscriptionPaidTotalKurus(netflix, txs), 18999 + 22999);
      final inc = subscriptionLatestIncrease(netflix, txs);
      expect(inc, isNotNull);
      expect(inc!.deltaKurus, 4000);
    });
  });

  group('SSE parser, models & audio helpers', () {
    test('parses chunked SSE frames with approval and image events', () {
      final buf = StringBuffer();
      final part1 = 'data: {"type":"message_start","conversation_id":"c-1"}\r\n\r\ndata: {"type":"delta",';
      final part2 = '"content":"Merhaba"}\r\n\r\ndata: {"type":"approval_required","approval_id":"a-1","tool_name":"add_transaction","action_label":"İşlem ekle","summary":"100 TL","details":["Market"],"input":{}}\r\n\r\n';

      final e1 = parseSseFrames(part1, buf);
      expect(e1.length, 1);
      expect((e1[0] as ChatMessageStartEvent).conversationId, 'c-1');

      final e2 = parseSseFrames(part2, buf);
      expect(e2.length, 2);
      expect((e2[0] as ChatDeltaEvent).content, 'Merhaba');
      expect((e2[1] as ChatApprovalRequiredEvent).approvalId, 'a-1');
    });

    test('parses DemoAccount password, tagline, bucket & TokenResponse expires_in_days', () {
      final demo = DemoAccount.fromJson(<String, dynamic>{
        'email': 'elif@demo.app',
        'password': 'secret',
        'name': 'Elif Yılmaz',
        'role': 'child',
        'age': 12,
        'age_status': 'minor',
        'finance_level': 'child',
        'family_label': 'Yılmaz ailesi',
        'tagline': '12 yaşında — çocuk lite mod',
      });
      expect(demo.password, 'secret');
      expect(demo.bucket, 'minor_child');
      expect(demo.tagline, '12 yaşında — çocuk lite mod');

      final tok = TokenResponse.fromJson(<String, dynamic>{
        'access_token': 'jwt-token',
        'token_type': 'bearer',
        'expires_in_days': 7,
        'user': {
          'id': 'u1',
          'email': 'elif@demo.app',
          'name': 'Elif',
          'role': 'child',
          'age_status': 'minor',
          'finance_level': 'child',
          'is_demo': true,
        },
      });
      expect(tok.expiresIn, 7);
      expect(tok.user.isKid, isTrue);
    });

    test('wrapPcm16AsWav emits valid 44-byte RIFF header and computePcm16Rms reads signal', () {
      final pcm = Uint8List(4);
      ByteData.view(pcm.buffer).setInt16(0, 16384, Endian.little);
      ByteData.view(pcm.buffer).setInt16(2, -16384, Endian.little);

      final wav = wrapPcm16AsWav(pcm, sampleRate: 16000, channels: 1);
      expect(wav.length, 48);
      expect(ascii.decode(wav.sublist(0, 4)), 'RIFF');
      expect(ascii.decode(wav.sublist(8, 12)), 'WAVE');
      expect(computePcm16Rms(pcm), greaterThan(0.4));
    });

    test('prepareTtsText expands TL symbol and strips markdown', () {
      final tts = prepareTtsText('**Market**: 150,50 ₺ harcadın [link](https://example.com)');
      expect(tts, isNot(contains('**')));
      expect(tts, isNot(contains('https://')));
      expect(tts.toLowerCase(), contains('türk lirası'));
    });

    test('extracts typed attachments from history payload', () {
      final atts = chatAttachmentsFromHistory([
        {
          'type': 'chart',
          'spec': {
            'type': 'bar',
            'title': 'Kategoriler',
            'subtitle': 'Bu ay',
            'unit': 'TRY',
            'data': [
              {'label': 'Market', 'value': 500, 'value_formatted': '500,00 ₺'},
            ],
          },
        },
        {
          'type': 'report',
          'report_id': 'r-1',
          'download_url': '/api/reports/r-1/download',
          'filename': 'rapor.docx',
          'title': 'Aylık Rapor',
          'format': 'docx',
        },
      ]);
      expect(atts.length, 2);
      expect(atts[0], isA<ChatChartAttachment>());
      expect(atts[1], isA<ChatReportAttachment>());
    });
  });
}
