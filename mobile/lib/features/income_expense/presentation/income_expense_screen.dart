import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/widgets/active_profile_banner.dart';
import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/core/widgets/state_views.dart';
import 'package:cuzdan_kocu/features/income_expense/application/income_expense_providers.dart';
import 'package:cuzdan_kocu/features/income_expense/application/income_expense_range.dart';
import 'package:cuzdan_kocu/features/income_expense/application/income_expense_type.dart';
import 'package:cuzdan_kocu/features/income_expense/application/income_expense_view.dart';
import 'package:cuzdan_kocu/features/income_expense/presentation/income_expense_category_pie.dart';
import 'package:cuzdan_kocu/features/income_expense/presentation/income_expense_monthly.dart';
import 'package:cuzdan_kocu/features/income_expense/presentation/income_expense_range_card.dart';
import 'package:cuzdan_kocu/features/income_expense/presentation/income_expense_records.dart';
import 'package:cuzdan_kocu/features/income_expense/presentation/income_expense_recurring.dart';
import 'package:cuzdan_kocu/features/income_expense/presentation/income_expense_summary.dart';
import 'package:cuzdan_kocu/features/income_expense/presentation/income_expense_widgets.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_edit_sheet.dart';

const String _loadErrorMessage = 'Gelir/gider detayları yüklenemedi, tekrar dener misin?';

/// "Gelir / Gider" detail page, pushed from "Daha". Mirrors `IncomeExpenseClient` on the web:
/// one date range and one income/expense switch drive every panel.
class IncomeExpenseScreen extends ConsumerStatefulWidget {
  const IncomeExpenseScreen({super.key});

  @override
  ConsumerState<IncomeExpenseScreen> createState() => _IncomeExpenseScreenState();
}

class _IncomeExpenseScreenState extends ConsumerState<IncomeExpenseScreen> {
  IncomeExpenseType _type = IncomeExpenseType.expense;
  IncomeExpenseDateRange _range = dateRangeForPreset(DateRangePreset.thisMonth, DateTime.now());
  String? _selectedSubscriptionId;

  @override
  Widget build(BuildContext context) {
    final scope = ref.watch(activeScopeProvider);
    final snapshotAsync = ref.watch(incomeExpenseSnapshotProvider);
    final loadedSnapshot = snapshotAsync.value;
    final snapshot = loadedSnapshot?.scope == scope ? loadedSnapshot : null;
    final loadedSummary = ref.watch(incomeExpenseSummaryProvider).value;
    final summary = loadedSummary?.scope == scope ? loadedSummary?.summary : null;
    final now = DateTime.now();

    final children = <Widget>[const _IntroCard(), const SizedBox(height: 16)];
    if (snapshotAsync.hasError && snapshot != null) {
      children
        ..add(IncomeExpenseErrorNote(message: _errorMessage(snapshotAsync.error)))
        ..add(const SizedBox(height: 16));
    }
    if (snapshot == null) {
      children.add(
        snapshotAsync.hasError
            ? ErrorState(message: _errorMessage(snapshotAsync.error), onRetry: _retry)
            : const LoadingBlock(),
      );
    } else {
      final view = IncomeExpenseView.compute(
        snapshot: snapshot,
        type: _type,
        range: _range,
        now: now,
        selectedSubscriptionId: _selectedSubscriptionId,
      );
      children.addAll(_panels(view: view, summary: summary, now: now));
    }

    return AppPageScaffold(
      title: 'Gelir / Gider',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const ActiveProfileBanner(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _panels({
    required IncomeExpenseView view,
    required TransactionSummary? summary,
    required DateTime now,
  }) {
    final rangeSummary = rangeSummaryText(_range);
    return <Widget>[
      IncomeExpenseTypeToggle(selected: _type, onSelected: _selectType),
      const SizedBox(height: 16),
      IncomeExpenseRangeCard(range: _range, now: now, onChanged: _changeRange),
      const SizedBox(height: 16),
      IncomeExpenseTotals(view: view, type: _type, rangeSummary: rangeSummary),
      const SizedBox(height: 16),
      if (summary != null) ...<Widget>[
        IncomeExpenseMonthStrip(summary: summary),
        const SizedBox(height: 16),
      ],
      IncomeExpenseMonthlySection(months: view.months, hasRange: !_range.isUnbounded),
      const SizedBox(height: 16),
      IncomeExpenseCategoryPie(
        key: ValueKey<String>('${_type.apiValue}|${_range.start}|${_range.end}'),
        view: view,
        type: _type,
        rangeSummary: rangeSummary,
      ),
      const SizedBox(height: 16),
      IncomeExpenseRecords(view: view, rangeSummary: rangeSummary, onEdit: _editTransaction),
      const SizedBox(height: 16),
      IncomeExpenseRecurringSection(
        view: view,
        rangeSummary: rangeSummary,
        onSelect: _selectSubscription,
      ),
    ];
  }

  void _selectType(IncomeExpenseType type) => setState(() => _type = type);

  void _changeRange(IncomeExpenseDateRange range) => setState(() => _range = range);

  void _selectSubscription(String subscriptionId) =>
      setState(() => _selectedSubscriptionId = subscriptionId);

  /// Re-runs materialization and the reads, as the web's load does. Errors are shown by the
  /// panel itself, so this future never throws.
  Future<void> _refresh() async {
    ref
      ..invalidate(incomeExpenseMaterializeProvider)
      ..invalidate(incomeExpenseSnapshotProvider)
      ..invalidate(incomeExpenseSummaryProvider);
    try {
      await ref.read(incomeExpenseSnapshotProvider.future);
    } on Exception {
      return;
    }
  }

  void _retry() => unawaited(_refresh());

  Future<void> _editTransaction(Transaction transaction) async {
    final saved = await showTransactionEditSheet(context, transaction: transaction);
    if (saved != true || !context.mounted) return;
    ref
      ..invalidate(incomeExpenseSnapshotProvider)
      ..invalidate(incomeExpenseSummaryProvider);
  }

  String _errorMessage(Object? error) => error is ApiException ? error.message : _loadErrorMessage;
}

class _IntroCard extends StatelessWidget {
  const _IntroCard();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return LedgerSheet(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const IncomeExpenseStamp('Detay defteri'),
          const SizedBox(height: 14),
          Text('Gelir ve giderleri ayrı ayrı incele.', style: textTheme.headlineMedium),
          const SizedBox(height: 10),
          Text(
            'Özet panel kısa kalır; burada dağılımları, tarihli kayıtları ve tekrarlayan kayıt geçmişini daha ayrıntılı görebilirsin.',
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
