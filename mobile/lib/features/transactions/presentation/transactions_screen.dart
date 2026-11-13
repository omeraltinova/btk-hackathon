import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/auth/kid_mode.dart';
import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/core/widgets/onboarding_tour.dart';
import 'package:cuzdan_kocu/features/income_expense/presentation/income_expense_entry_button.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_actions.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_entry_card.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_sections.dart';

/// İşlemler tab: entry card, recurring summary, latest transactions and recurring
/// rules. Kid lite mode keeps the entry card and the transaction list only.
class TransactionsScreen extends ConsumerWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isKid = ref.watch(isKidModeProvider);
    return AppPageScaffold(
      title: isKid ? 'Hareketler' : 'İşlemler',
      actions: isKid ? const <Widget>[IncomeExpenseEntryButton()] : null,
      body: OnboardingTourHost(
        child: RefreshIndicator(
          onRefresh: () => refreshTransactions(context, ref),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            children: <Widget>[
              const TransactionEntryCard(),
              const SizedBox(height: 24),
              if (!isKid) ...<Widget>[const RecurringSummaryCard(), const SizedBox(height: 24)],
              const RecentTransactionsSection(),
              if (!isKid) ...<Widget>[const SizedBox(height: 24), const RecurringSection()],
            ],
          ),
        ),
      ),
    );
  }
}
