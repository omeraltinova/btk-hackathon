import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:cuzdan_kocu/core/models/auth_models.dart';
import 'package:cuzdan_kocu/core/models/chat_models.dart';
import 'package:cuzdan_kocu/core/models/family_models.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/models/json_readers.dart';
import 'package:cuzdan_kocu/core/models/misc_models.dart';

Object? _load(String name) => jsonDecode(File('test/fixtures/api/$name.json').readAsStringSync());

List<JsonMap> _list(String name) => (_load(name)! as List<dynamic>)
    .whereType<Map<String, dynamic>>()
    .toList(growable: false);

JsonMap _map(String name) => _load(name)! as JsonMap;

void main() {
  test('parses the signed-in user', () {
    final user = AuthUser.fromJson(_map('auth_me'));
    expect(user.role, 'parent');
    expect(user.email, 'ayse@demo.cuzdan-kocu.app');
    expect(user.roleLabel, 'Ebeveyn');
    expect(user.isMinor, isFalse);
    expect(user.initials, 'AY');
    expect(AuthUser.fromJson(user.toJson()).email, user.email);
  });

  test('parses the six demo accounts and their age buckets', () {
    final accounts = _list('demo_accounts').map(DemoAccount.fromJson).toList();
    expect(accounts, hasLength(6));
    expect(accounts.where((a) => a.role == 'child' && a.isMinor), hasLength(2));
    expect(accounts.where((a) => a.role == 'individual'), hasLength(1));
  });

  test('parses transaction summary, categories and transactions', () {
    final summary = TransactionSummary.fromJson(_map('transaction_summary'));
    expect(summary.periodStart, isNotEmpty);
    expect(summary.income, matches(RegExp(r'^-?\d+(\.\d+)?$')));
    expect(summary.envelopes, isA<List<TransactionBudgetEnvelope>>());

    final categories = _list('categories').map(Category.fromJson).toList();
    expect(categories, isNotEmpty);
    expect(categories.first.name, isNotEmpty);

    final transactions = _list('transactions').map(Transaction.fromJson).toList();
    expect(transactions, isNotEmpty);
    expect(transactions.first.amount, matches(RegExp(r'^-?\d+(\.\d+)?$')));
  });

  test('parses subscriptions, saving goals and progress', () {
    final subscriptions = _list('subscriptions').map(Subscription.fromJson).toList();
    expect(subscriptions, isNotEmpty);
    expect(subscriptions.first.monthlyEquivalent, isNotEmpty);

    final goals = _list('saving_goals').map(SavingGoal.fromJson).toList();
    expect(goals, isNotEmpty);
    expect(goals.any((goal) => goal.isAccumulation || goal.isExpenseReduction), isTrue);

    final progress = SavingGoalProgress.fromJson(_map('saving_goal_progress'));
    expect(progress.goal.id, isNotEmpty);
    expect(progress.progressPercent, isNotEmpty);
  });

  test('parses family members and the parent overview', () {
    final members = _list('family_members').map(FamilyMember.fromJson).toList();
    expect(members, isNotEmpty);
    expect(members.first.user.id, isNotEmpty);

    final overview = FamilyOverview.fromJson(_map('family_overview'));
    expect(overview.members, isNotEmpty);
    expect(overview.members.first.categoryBreakdown, isA<List<FamilyMemberCategoryBreakdown>>());
  });

  test('parses insights and memory entries', () {
    final insights = _list('insights').map(ProactiveInsight.fromJson).toList();
    expect(insights, isNotEmpty);
    expect(insights.first.title, isNotEmpty);

    final memory = _list('memory').map(MemoryEntry.fromJson).toList();
    expect(memory, isA<List<MemoryEntry>>());
  });

  test('parses a stored conversation with its messages', () {
    final messages = ConversationMessages.fromJson(_map('conversation_messages'));
    expect(messages.messages, isNotEmpty);
    expect(messages.messages.first.role, isNot(isEmpty));
  });

  test('parses chart, image and report attachments', () {
    final chart = ConversationAttachment.fromJson(<String, dynamic>{
      'type': 'chart',
      'chart': <String, dynamic>{'type': 'bar', 'title': 'Market', 'data': <dynamic>[]},
    });
    expect(chart, isA<ChartAttachment>());
    expect((chart as ChartAttachment).spec?.title, 'Market');

    final image = ConversationAttachment.fromJson(<String, dynamic>{
      'type': 'image',
      'image_url': 'http://localhost:9000/illustrations/x.jpg',
      'alt_text': 'Faiz',
    });
    expect(image, isA<ImageAttachment>());

    final report = ConversationAttachment.fromJson(<String, dynamic>{
      'type': 'report',
      'report_id': 'r1',
      'download_url': '/api/reports/r1/download',
      'filename': 'rapor.docx',
    });
    expect(report, isA<ReportAttachment>());
    expect(ConversationAttachment.fromJson(<String, dynamic>{'type': 'x'}), isA<UnknownAttachment>());
  });

  test('parses voice session responses for both modes', () {
    final realtime = VoiceSessionResponse.fromJson(<String, dynamic>{
      'provider': 'gemini',
      'mode': 'realtime',
      'ephemeral_token': 'tok',
    });
    expect(realtime.isRealtime, isTrue);

    final cascade = VoiceSessionResponse.fromJson(<String, dynamic>{
      'provider': 'openrouter',
      'mode': 'cascade',
    });
    expect(cascade.isRealtime, isFalse);
  });

  test('builds request bodies that omit unset fields', () {
    final create = TransactionCreateInput(
      amount: '125.50',
      type: 'expense',
      occurredAt: '2026-05-15T11:30:00.000Z',
      merchant: 'Migros',
    ).toJson();
    expect(create['merchant'], 'Migros');
    expect(create['category_id'], isNull);

    final update = AccountUpdateInput(name: 'Ayşe Yılmaz').toJson();
    expect(update, <String, dynamic>{'name': 'Ayşe Yılmaz'});
    expect(const ChildCreateInput(name: 'Elif', birthDate: '2014-03-02', financeLevel: 'child').toJson(),
        containsPair('finance_level', 'child'));
  });
}
