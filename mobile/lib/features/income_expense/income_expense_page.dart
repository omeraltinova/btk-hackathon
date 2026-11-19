/// Income/expense detail ledger — mobile port of the web's
/// `IncomeExpenseClient` ("Detay defteri").
///
/// Sections: hero, type toggle, date-range filter, KPI tiles, monthly
/// breakdown, category donut, editable dated list, recurring analysis.
/// All aggregation happens in integer kuruş (İK-2) and every user-facing
/// string is Turkish (İK-4). The subscription-payment matching logic is a
/// 1:1 port of `frontend/lib/recurring-analysis.ts`.
library;

import 'package:cuzdan_kocu/features/transactions/transaction_edit_dialog.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app_theme.dart';
import '../../core/format.dart';
import '../../data/category_groups.dart';
import '../../data/models.dart';
import '../../data/services.dart';
import '../../data/session.dart';
import '../../shared/widgets.dart';

// ---------------------------------------------------------------------------
// Date-range model + helpers (port of IncomeExpenseClient.tsx date logic).
// ---------------------------------------------------------------------------

/// Date range filter; empty strings mean "open" on that side.
class _DateRange {
  final String start; // yyyy-MM-dd (local date) or ''
  final String end; // yyyy-MM-dd (local date) or ''

  const _DateRange(this.start, this.end);
}

enum _DateRangePreset { thisMonth, lastMonth, last3Months, all }

const _presetLabels = <_DateRangePreset, String>{
  _DateRangePreset.thisMonth: 'Bu ay',
  _DateRangePreset.lastMonth: 'Geçen ay',
  _DateRangePreset.last3Months: 'Son 3 ay',
  _DateRangePreset.all: 'Tüm kayıtlar',
};

String _pad2(int value) => value.toString().padLeft(2, '0');

String _dateKeyOf(DateTime value) =>
    '${value.year}-${_pad2(value.month)}-${_pad2(value.day)}';

/// Local yyyy-MM-dd key of an ISO timestamp (Europe/Istanbul on device).
String? _localDateKey(String iso) {
  final date = istanbulWallTime(iso);
  if (date == null) return null;
  return _dateKeyOf(date);
}

String _formatDateKeyTr(String key) {
  final parts = key.split('-');
  if (parts.length != 3) return key;
  return '${parts[2]}.${parts[1]}.${parts[0]}';
}

_DateRange _rangeForPreset(_DateRangePreset preset) {
  final now = istanbulNow();
  switch (preset) {
    case _DateRangePreset.all:
      return const _DateRange('', '');
    case _DateRangePreset.lastMonth:
      final firstOfPrevious = DateTime.utc(now.year, now.month - 1, 1);
      final lastOfPrevious = DateTime.utc(now.year, now.month, 0);
      return _DateRange(
        _dateKeyOf(firstOfPrevious),
        _dateKeyOf(lastOfPrevious),
      );
    case _DateRangePreset.last3Months:
      final start = DateTime.utc(now.year, now.month - 3, 1);
      final end = DateTime.utc(now.year, now.month + 1, 0);
      return _DateRange(_dateKeyOf(start), _dateKeyOf(end));
    case _DateRangePreset.thisMonth:
      return _DateRange(
        _dateKeyOf(DateTime.utc(now.year, now.month, 1)),
        _dateKeyOf(DateTime.utc(now.year, now.month + 1, 0)),
      );
  }
}

bool _rangesEqual(_DateRange left, _DateRange right) =>
    left.start == right.start && left.end == right.end;

String _rangeSummaryText(_DateRange range) {
  if (range.start.isEmpty && range.end.isEmpty) return 'Tüm kayıtlar';
  if (range.start.isNotEmpty && range.end.isNotEmpty) {
    return '${_formatDateKeyTr(range.start)} - ${_formatDateKeyTr(range.end)}';
  }
  if (range.start.isNotEmpty) return '${_formatDateKeyTr(range.start)} sonrası';
  return '${_formatDateKeyTr(range.end)} öncesi';
}

bool _transactionInRange(Transaction transaction, _DateRange range) {
  final key = _localDateKey(transaction.occurredAt);
  if (key == null) return false;
  if (range.start.isNotEmpty && key.compareTo(range.start) < 0) return false;
  if (range.end.isNotEmpty && key.compareTo(range.end) > 0) return false;
  return true;
}

/// "Ocak 2026" style label from a yyyy-MM month key (intl tr, capitalized).
String _monthLabel(String key) {
  final parts = key.split('-');
  if (parts.length != 2) return key;
  final year = int.tryParse(parts[0]) ?? 0;
  final month = int.tryParse(parts[1]) ?? 1;
  final raw = DateFormat.MMMM('tr').format(DateTime(year, month, 1));
  final capitalized = raw.isEmpty
      ? raw
      : '${raw[0].toUpperCase()}${raw.substring(1)}';
  return '$capitalized $year';
}

// ---------------------------------------------------------------------------
// Recurring-payment matching — ported 1:1 from lib/recurring-analysis.ts.
// ---------------------------------------------------------------------------

/// tr-TR aware lowercase token (İ→i, I→ı like the web's toLocaleLowerCase).
String _textToken(String? value) => trLower((value ?? '').trim());

bool _isPastTransaction(Transaction transaction) {
  final date = DateTime.tryParse(transaction.occurredAt);
  if (date == null) return false;
  return !date.isAfter(DateTime.now());
}

bool _isSubscriptionPaymentCandidate(
  Transaction transaction,
  Subscription subscription,
) {
  // Prefer the authoritative FK: a positive match is unambiguous and skips
  // the fuzzy heuristics below.
  if (transaction.subscriptionId == subscription.id) return true;
  // A row that claims a subscription_id but a DIFFERENT one is not ours.
  if (transaction.subscriptionId != null) return false;

  if (transaction.userId != subscription.userId ||
      transaction.type != subscription.type) {
    return false;
  }
  if (!_isPastTransaction(transaction)) return false;

  final subscriptionMerchant = _textToken(subscription.merchant);
  final subscriptionName = _textToken(subscription.name);
  final transactionMerchant = _textToken(transaction.merchant);
  final transactionDescription = _textToken(transaction.description);
  final merchantMatches =
      subscriptionMerchant.isNotEmpty &&
      transactionMerchant.isNotEmpty &&
      (transactionMerchant.contains(subscriptionMerchant) ||
          subscriptionMerchant.contains(transactionMerchant));
  final nameMatches =
      subscriptionName.isNotEmpty &&
      (transactionMerchant.contains(subscriptionName) ||
          transactionDescription.contains(subscriptionName));
  final amountMatches =
      amountToKurus(transaction.amount) == amountToKurus(subscription.amount);

  return transaction.source == 'recurring' ||
      merchantMatches ||
      nameMatches ||
      amountMatches;
}

int _epochMillis(String iso) =>
    DateTime.tryParse(iso)?.millisecondsSinceEpoch ?? 0;

/// Matching payments sorted newest → oldest.
List<Transaction> _paymentHistory(
  List<Transaction> transactions,
  Subscription subscription,
) {
  final result =
      [
        for (final transaction in transactions)
          if (_isSubscriptionPaymentCandidate(transaction, subscription))
            transaction,
      ]..sort(
        (left, right) => _epochMillis(
          right.occurredAt,
        ).compareTo(_epochMillis(left.occurredAt)),
      );
  return result;
}

/// Raw (positive) kuruş sum of matched payments; sign-adjusted on display.
int _paidTotal(List<Transaction> transactions, Subscription subscription) {
  var total = 0;
  for (final transaction in _paymentHistory(transactions, subscription)) {
    total += amountToKurus(transaction.amount);
  }
  return total;
}

int? _latestIncrease(
  List<Transaction> transactions,
  Subscription subscription,
) {
  final history = _paymentHistory(transactions, subscription);
  if (history.length < 2) return null;
  return amountToKurus(history[0].amount) - amountToKurus(history[1].amount);
}

/// Web's formatRecurringKurus: expenses render negative.
String _formatRecurringKurus(int value, String type) =>
    formatKurus(type == 'income' ? value : -value);

String _categoryDisplayName(
  Map<String, String> categoryNameById,
  Transaction transaction,
) {
  final id = transaction.categoryId;
  if (id == null) return 'Kategorisiz';
  return categoryNameById[id] ?? 'Kategori';
}

Color _chartColor(int index) =>
    AppPalette.chartPalette[index % AppPalette.chartPalette.length];

// ---------------------------------------------------------------------------
// Derived data (recomputed per build; lists are capped at ~100 rows).
// ---------------------------------------------------------------------------

class _MonthTotals {
  int income = 0;
  int expense = 0;
}

class _MonthRow {
  final String key;
  final String label;
  final int income;
  final int expense;
  final int net;

  const _MonthRow({
    required this.key,
    required this.label,
    required this.income,
    required this.expense,
    required this.net,
  });
}

class _CategoryPoint {
  final String name;
  final int value;
  final int percent;

  const _CategoryPoint({
    required this.name,
    required this.value,
    required this.percent,
  });
}

class _Snapshot {
  final Map<String, String> categoryNameById;
  final List<Category> visibleCategories;
  final String rangeSummary;
  final List<Transaction> rangeTransactions;
  final List<Transaction> rangeTypedTransactions;
  final int totalSelectedRange;
  final int totalAllTime;
  final int nextMonthIncomeEstimate;
  final int nextMonthExpenseEstimate;
  final int nextMonthNetEstimate;
  final List<_MonthRow> monthlyRows;
  final List<_CategoryPoint> categoryPoints;
  final Map<String, int> paidTotalsBySubscriptionId;

  const _Snapshot({
    required this.categoryNameById,
    required this.visibleCategories,
    required this.rangeSummary,
    required this.rangeTransactions,
    required this.rangeTypedTransactions,
    required this.totalSelectedRange,
    required this.totalAllTime,
    required this.nextMonthIncomeEstimate,
    required this.nextMonthExpenseEstimate,
    required this.nextMonthNetEstimate,
    required this.monthlyRows,
    required this.categoryPoints,
    required this.paidTotalsBySubscriptionId,
  });
}

// ---------------------------------------------------------------------------
// Page.
// ---------------------------------------------------------------------------

class IncomeExpensePage extends ConsumerStatefulWidget {
  const IncomeExpensePage({super.key});

  @override
  ConsumerState<IncomeExpensePage> createState() => _IncomeExpensePageState();
}

class _IncomeExpensePageState extends ConsumerState<IncomeExpensePage> {
  List<Transaction> _transactions = [];
  List<Category> _categories = [];
  List<Subscription> _subscriptions = [];

  String _activeType = 'expense'; // expense | income
  _DateRange _dateRange = _rangeForPreset(_DateRangePreset.thisMonth);
  String? _selectedSubscriptionId;
  int _touchedSlice = -1; // donut slice selected via tap
  bool _isLoading = true;
  String? _error;

  int _profileGeneration = 0;
  int _loadGeneration = 0;
  NavigatorState? _editNavigator;
  ModalRoute<dynamic>? _editRoute;

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      sessionProvider.select(
        (state) => state.isLoggedIn ? state.effectiveUser.id : null,
      ),
      (previous, next) {
        if (previous == next) return;
        _profileGeneration++;
        _loadGeneration++;
        final navigator = _editNavigator;
        final route = _editRoute;
        _editNavigator = null;
        _editRoute = null;
        if (navigator != null && route != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (navigator.mounted && route.isActive) {
              navigator.removeRoute(route);
            }
          });
        }
        setState(() {
          _transactions = [];
          _categories = [];
          _subscriptions = [];
          _selectedSubscriptionId = null;
          _touchedSlice = -1;
          _error = null;
          _isLoading = next != null;
        });
        if (next != null) _load();
      },
    );
    _load();
  }

  bool _sameProfile(String userId, int profileGeneration) =>
      mounted &&
      profileGeneration == _profileGeneration &&
      ref.read(sessionProvider).isLoggedIn &&
      ref.read(sessionProvider).effectiveUser.id == userId;

  bool _currentLoad(String userId, int profileGeneration, int loadGeneration) =>
      _sameProfile(userId, profileGeneration) &&
      loadGeneration == _loadGeneration;

  Future<void> _load() async {
    if (!mounted || !ref.read(sessionProvider).isLoggedIn) return;
    final userId = ref.read(sessionProvider).effectiveUser.id;
    final profileGeneration = _profileGeneration;
    final loadGeneration = ++_loadGeneration;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      // Due recurring records must be materialized before reading the ledger.
      // Failure is non-fatal, as on the web.
      try {
        await ref.read(recurringServiceProvider).materialize();
      } catch (_) {
        // Keep the existing ledger available if materialization fails.
      }
      if (!_currentLoad(userId, profileGeneration, loadGeneration)) return;
      final (transactions, categories, subscriptions) = await (
        ref.read(transactionServiceProvider).list(limit: 100),
        ref.read(categoryServiceProvider).list(),
        ref.read(subscriptionServiceProvider).list(),
      ).wait;
      if (!_currentLoad(userId, profileGeneration, loadGeneration)) return;
      setState(() {
        _transactions = transactions;
        _categories = categories;
        _subscriptions = subscriptions;
        _touchedSlice = -1;
        _isLoading = false;
      });
    } catch (_) {
      if (!_currentLoad(userId, profileGeneration, loadGeneration)) return;
      setState(() {
        _error = 'Gelir/gider detayları yüklenemedi, tekrar dener misin?';
        _isLoading = false;
      });
    }
  }

  void _openEditDialog(Transaction transaction) {
    final userId = ref.read(sessionProvider).effectiveUser.id;
    final profileGeneration = _profileGeneration;
    ModalRoute<dynamic>? openedRoute;
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        _editNavigator = Navigator.of(dialogContext);
        _editRoute = ModalRoute.of(dialogContext);
        openedRoute = _editRoute;
        return TransactionEditDialog(
          transaction: transaction,
          categories: _categories,
          onSave: (payload) async {
            if (!_sameProfile(userId, profileGeneration)) return;
            final updated = await ref
                .read(transactionServiceProvider)
                .update(transaction.id, payload);
            if (!_sameProfile(userId, profileGeneration)) return;
            // An earlier list request must not overwrite the updated row.
            _loadGeneration++;
            setState(() {
              _transactions = [
                for (final item in _transactions)
                  if (item.id == updated.id) updated else item,
              ];
              _isLoading = false;
            });
          },
        );
      },
    ).whenComplete(() {
      if (_editRoute == openedRoute) {
        _editNavigator = null;
        _editRoute = null;
      }
    });
  }

  Future<void> _pickDate({required bool isStart}) async {
    final session = ref.read(sessionProvider);
    if (!session.isLoggedIn) return;
    final userId = session.effectiveUser.id;
    final profileGeneration = _profileGeneration;
    final now = istanbulNow();
    final lastDate = now.add(const Duration(days: 365));
    final raw = isStart ? _dateRange.start : _dateRange.end;
    var initial = raw.isEmpty ? now : (istanbulWallTime(raw) ?? now);
    if (initial.isBefore(DateTime.utc(2000))) initial = DateTime.utc(2000);
    if (initial.isAfter(lastDate)) initial = lastDate;
    final picked = await showDatePicker(
      context: context,
      locale: const Locale('tr', 'TR'),
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: lastDate,
    );
    if (picked == null || !_sameProfile(userId, profileGeneration)) return;
    setState(() {
      _dateRange = isStart
          ? _DateRange(_dateKeyOf(picked), _dateRange.end)
          : _DateRange(_dateRange.start, _dateKeyOf(picked));
      _touchedSlice = -1;
    });
  }

  void _applyPreset(_DateRangePreset preset) {
    setState(() {
      _dateRange = _rangeForPreset(preset);
      _touchedSlice = -1;
    });
  }

  _Snapshot _computeSnapshot() {
    final categoryNameById = <String, String>{
      for (final category in _categories) category.id: category.name,
    };
    final visibleCategories = categoriesForType(_categories, _activeType);
    final hasInvalidRange =
        _dateRange.start.isNotEmpty &&
        _dateRange.end.isNotEmpty &&
        _dateRange.start.compareTo(_dateRange.end) > 0;
    final rangeSummary = hasInvalidRange
        ? 'Tarih aralığını düzelt'
        : _rangeSummaryText(_dateRange);

    final rangeTransactions = <Transaction>[];
    if (!hasInvalidRange) {
      for (final transaction in _transactions) {
        if (_transactionInRange(transaction, _dateRange)) {
          rangeTransactions.add(transaction);
        }
      }
    }
    final rangeTypedTransactions = [
      for (final transaction in rangeTransactions)
        if (transaction.type == _activeType) transaction,
    ];

    var totalSelectedRange = 0;
    for (final transaction in rangeTypedTransactions) {
      totalSelectedRange += amountToKurus(transaction.amount);
    }
    var totalAllTime = 0;
    for (final transaction in _transactions) {
      if (transaction.type == _activeType) {
        totalAllTime += amountToKurus(transaction.amount);
      }
    }

    var nextMonthIncomeEstimate = 0;
    var nextMonthExpenseEstimate = 0;
    for (final subscription in _subscriptions) {
      if (!subscription.isActive) continue;
      if (subscription.type == 'income') {
        nextMonthIncomeEstimate += amountToKurus(
          subscription.monthlyEquivalent,
        );
      } else if (subscription.type == 'expense') {
        nextMonthExpenseEstimate += amountToKurus(
          subscription.monthlyEquivalent,
        );
      }
    }

    final monthTotals = <String, _MonthTotals>{};
    for (final transaction in rangeTransactions) {
      final date = istanbulWallTime(transaction.occurredAt);
      if (date == null) continue;
      final key = '${date.year}-${_pad2(date.month)}';
      final totals = monthTotals.putIfAbsent(key, _MonthTotals.new);
      if (transaction.type == 'income') {
        totals.income += amountToKurus(transaction.amount);
      } else {
        totals.expense += amountToKurus(transaction.amount);
      }
    }
    final monthKeys = monthTotals.keys.toList()
      ..sort((left, right) => right.compareTo(left));
    final monthlyRows = <_MonthRow>[
      for (final key in monthKeys.take(6))
        _MonthRow(
          key: key,
          label: _monthLabel(key),
          income: monthTotals[key]!.income,
          expense: monthTotals[key]!.expense,
          net: monthTotals[key]!.income - monthTotals[key]!.expense,
        ),
    ];

    final categoryTotals = <String, int>{};
    for (final transaction in rangeTypedTransactions) {
      final name = _categoryDisplayName(categoryNameById, transaction);
      categoryTotals[name] =
          (categoryTotals[name] ?? 0) + amountToKurus(transaction.amount);
    }
    var categoryTotal = 0;
    for (final value in categoryTotals.values) {
      categoryTotal += value;
    }
    final categoryEntries = categoryTotals.entries.toList()
      ..sort((left, right) => right.value.compareTo(left.value));
    final categoryPoints = <_CategoryPoint>[
      for (final entry in categoryEntries)
        _CategoryPoint(
          name: entry.key,
          value: entry.value,
          percent: categoryTotal == 0
              ? 0
              : ((entry.value / categoryTotal) * 100).round(),
        ),
    ];

    final paidTotals = <String, int>{};
    for (final subscription in _subscriptions) {
      paidTotals[subscription.id] = _paidTotal(rangeTransactions, subscription);
    }

    return _Snapshot(
      categoryNameById: categoryNameById,
      visibleCategories: visibleCategories,
      rangeSummary: rangeSummary,
      rangeTransactions: rangeTransactions,
      rangeTypedTransactions: rangeTypedTransactions,
      totalSelectedRange: totalSelectedRange,
      totalAllTime: totalAllTime,
      nextMonthIncomeEstimate: nextMonthIncomeEstimate,
      nextMonthExpenseEstimate: nextMonthExpenseEstimate,
      nextMonthNetEstimate: nextMonthIncomeEstimate - nextMonthExpenseEstimate,
      monthlyRows: monthlyRows,
      categoryPoints: categoryPoints,
      paidTotalsBySubscriptionId: paidTotals,
    );
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _computeSnapshot();

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          if (_error != null) ...[
            ErrorBanner(message: _error!, onRetry: _load),
            const SizedBox(height: 14),
          ],
          _buildHero(context),
          const SizedBox(height: 14),
          _buildTypeToggle(),
          const SizedBox(height: 14),
          _buildDateRangeCard(context, snapshot),
          const SizedBox(height: 14),
          _buildKpiGrid(snapshot),
          const SizedBox(height: 14),
          _buildMonthlyCard(context, snapshot),
          const SizedBox(height: 14),
          _buildCategoryCard(context, snapshot),
          const SizedBox(height: 14),
          _buildListCard(context, snapshot),
          const SizedBox(height: 14),
          _buildRecurringCard(context, snapshot),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Section 1 — hero.
  // -------------------------------------------------------------------------

  Widget _buildHero(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const StampChip('Detay defteri'),
          const SizedBox(height: 14),
          Text(
            'Gelir ve giderleri ayrı ayrı incele.',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              height: 1.08,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Özet panel kısa kalır; burada dağılımları, tarihli kayıtları ve '
            'tekrarlayan kayıt geçmişini daha ayrıntılı görebilirsin.',
            style: TextStyle(
              fontSize: 13.5,
              height: 1.55,
              color: scheme.onSurface.withValues(alpha: 0.75),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Section 2 — type toggle (drives the whole page).
  // -------------------------------------------------------------------------

  Widget _buildTypeToggle() {
    return SegmentedButton<String>(
      segments: const [
        ButtonSegment(
          value: 'expense',
          label: Text('Giderler'),
          icon: Icon(Icons.south_east_rounded),
        ),
        ButtonSegment(
          value: 'income',
          label: Text('Gelirler'),
          icon: Icon(Icons.north_east_rounded),
        ),
      ],
      selected: {_activeType},
      onSelectionChanged: (selection) {
        setState(() {
          _activeType = selection.first;
          _touchedSlice = -1;
        });
      },
    );
  }

  // -------------------------------------------------------------------------
  // Section 3 — date range card.
  // -------------------------------------------------------------------------

  Widget _buildDateRangeCard(BuildContext context, _Snapshot snapshot) {
    final scheme = Theme.of(context).colorScheme;
    final hasInvalidRange = snapshot.rangeSummary == 'Tarih aralığını düzelt';
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.calendar_month_rounded,
                size: 16,
                color: scheme.primary,
              ),
              const SizedBox(width: 6),
              const Eyebrow('Tarih aralığı'),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Defterin hangi günlerini görmek isteyorsun?',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            snapshot.rangeSummary,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          if (hasInvalidRange) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: scheme.error.withValues(alpha: 0.08),
                border: Border.all(color: scheme.error.withValues(alpha: 0.5)),
              ),
              child: Text(
                'Başlangıç tarihi, bitiş tarihinden sonra olamaz.',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _DateFieldButton(
                  label: 'Başlangıç',
                  value: _dateRange.start,
                  onTap: () => _pickDate(isStart: true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _DateFieldButton(
                  label: 'Bitiş',
                  value: _dateRange.end,
                  onTap: () => _pickDate(isStart: false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => _applyPreset(_DateRangePreset.all),
              child: const Text('Temizle'),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in _presetLabels.entries)
                ChoiceChip(
                  label: Text(entry.value),
                  selected: _rangesEqual(
                    _dateRange,
                    _rangeForPreset(entry.key),
                  ),
                  onSelected: (_) => _applyPreset(entry.key),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Section 4 — KPI tiles.
  // -------------------------------------------------------------------------

  Widget _buildKpiGrid(_Snapshot snapshot) {
    final typeTotalLabel = _activeType == 'income'
        ? 'Gelir toplamı'
        : 'Gider toplamı';
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: StatTile(
                label: 'Seçili aralık',
                value: formatKurus(snapshot.totalSelectedRange),
                sub: '$typeTotalLabel / ${snapshot.rangeSummary}',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatTile(
                label: 'Tüm kayıtlar',
                value: formatKurus(snapshot.totalAllTime),
                sub: 'Son 100 işlem içinde',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: StatTile(
                label: 'Kategori seti',
                value: '${snapshot.visibleCategories.length}',
                sub: _activeType == 'income'
                    ? 'Gelire özel seçenek'
                    : 'Gidere özel seçenek',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatTile(
                label: 'Tekrarlayan net',
                value: formatKurus(snapshot.nextMonthNetEstimate),
                sub:
                    'Gelir ${formatKurus(snapshot.nextMonthIncomeEstimate)} / '
                    'gider ${formatKurus(snapshot.nextMonthExpenseEstimate)}.',
              ),
            ),
          ],
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // Section 5 — monthly breakdown.
  // -------------------------------------------------------------------------

  Widget _buildMonthlyCard(BuildContext context, _Snapshot snapshot) {
    final scheme = Theme.of(context).colorScheme;
    final stamp = (_dateRange.start.isNotEmpty || _dateRange.end.isNotEmpty)
        ? 'Seçili aralık'
        : 'Son 6 ay';
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardHeader(
            eyebrow: 'Ay ay ayrım',
            title: 'Gelir, gider ve net durum',
            trailing: StampChip(stamp),
          ),
          const SizedBox(height: 14),
          if (snapshot.monthlyRows.isEmpty)
            const EmptyState(
              title: 'Aylık ayrım için kayıt yok',
              description:
                  'Seçili tarihlerde gelir veya gider yok. Aralığı genişletebilir '
                  'ya da yeni kayıt ekleyebilirsin.',
            )
          else
            Column(
              children: [
                for (final row in snapshot.monthlyRows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: scheme.outline.withValues(alpha: 0.7),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            row.label,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _MonthColumn(
                                  label: 'Gelir',
                                  amount: formatKurus(row.income),
                                ),
                              ),
                              Expanded(
                                child: _MonthColumn(
                                  label: 'Gider',
                                  amount: formatKurus(row.expense),
                                ),
                              ),
                              Expanded(
                                child: _MonthColumn(
                                  label: 'Net',
                                  amount: formatKurus(row.net),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Section 6 — category donut.
  // -------------------------------------------------------------------------

  Widget _buildCategoryCard(BuildContext context, _Snapshot snapshot) {
    final scheme = Theme.of(context).colorScheme;
    final points = snapshot.categoryPoints;
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardHeader(
            eyebrow: 'Seçili aralık',
            title: 'Kategori dağılımı',
            subtitle: snapshot.rangeSummary,
            trailing: Icon(
              Icons.receipt_long_rounded,
              color: scheme.primary,
              size: 22,
            ),
          ),
          const SizedBox(height: 14),
          if (_isLoading)
            Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 10),
                Text(
                  'Detaylar yükleniyor...',
                  style: TextStyle(
                    fontSize: 13,
                    color: scheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            )
          else if (points.isEmpty)
            EmptyState(
              title: 'Dağılım için kayıt yok',
              description:
                  'Seçili tarihlerde ${_activeType == 'income' ? 'gelir' : 'gider'} '
                  'yok. Aralığı değiştirdiğinde grafik de birlikte güncellenir.',
            )
          else ...[
            SizedBox(
              height: 260,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 48,
                      pieTouchData: PieTouchData(
                        touchCallback: (event, response) {
                          if (event is FlTapUpEvent ||
                              event is FlPanEndEvent ||
                              event is FlLongPressEnd) {
                            setState(() {
                              _touchedSlice =
                                  response
                                      ?.touchedSection
                                      ?.touchedSectionIndex ??
                                  -1;
                            });
                          }
                        },
                      ),
                      sections: [
                        for (var i = 0; i < points.length; i++)
                          PieChartSectionData(
                            value: points[i].value.toDouble(),
                            color: _chartColor(i),
                            radius: 74,
                            showTitle: false,
                          ),
                      ],
                    ),
                  ),
                  if (_touchedSlice >= 0 && _touchedSlice < points.length)
                    _buildSliceOverlay(
                      context,
                      points[_touchedSlice],
                      _chartColor(_touchedSlice),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < points.length; i++)
              _buildLegendRow(context, points[i], _chartColor(i)),
          ],
        ],
      ),
    );
  }

  Widget _buildSliceOverlay(
    BuildContext context,
    _CategoryPoint point,
    Color color,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(maxWidth: 104),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            point.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatKurus(point.value),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: scheme.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Dağılım payı %${point.percent}',
            style: TextStyle(
              fontSize: 10.5,
              color: scheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendRow(
    BuildContext context,
    _CategoryPoint point,
    Color color,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              point.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${formatKurus(point.value)} / %${point.percent}',
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Section 7 — dated, editable list.
  // -------------------------------------------------------------------------

  Widget _buildListCard(BuildContext context, _Snapshot snapshot) {
    final rows = snapshot.rangeTypedTransactions;
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardHeader(
            eyebrow: 'Tarihli liste',
            title: 'Kayıt ayrıntıları',
            subtitle: snapshot.rangeSummary,
            trailing: const StampChip('Düzenlenebilir'),
          ),
          const SizedBox(height: 14),
          if (rows.isEmpty)
            const EmptyState(
              title: 'Kayıt yok',
              description:
                  'Seçili tarihlerde bu türde kayıt yok. Farklı bir aralık '
                  'seçebilir ya da yeni gelir/gider ekleyebilirsin.',
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: rows.length,
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildTransactionRow(context, rows[index], snapshot),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTransactionRow(
    BuildContext context,
    Transaction transaction,
    _Snapshot snapshot,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final title =
        transaction.merchant ?? transaction.description ?? 'İsimsiz işlem';
    final category = _categoryDisplayName(
      snapshot.categoryNameById,
      transaction,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${formatDateTr(transaction.occurredAt)} / $category',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatTransactionAmount(transaction.amount, transaction.type),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
          IconButton(
            tooltip: 'İşlemi düzenle',
            icon: const Icon(Icons.edit_outlined, size: 18),
            onPressed: () => _openEditDialog(transaction),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Section 8 — recurring analysis.
  // -------------------------------------------------------------------------

  Widget _buildRecurringCard(BuildContext context, _Snapshot snapshot) {
    final scheme = Theme.of(context).colorScheme;
    Subscription? selected;
    for (final subscription in _subscriptions) {
      if (subscription.id == _selectedSubscriptionId) {
        selected = subscription;
        break;
      }
    }
    selected ??= _subscriptions.isEmpty ? null : _subscriptions.first;

    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardHeader(
            eyebrow: 'Tekrarlayan kayıt analizi',
            title: 'Geçmiş kayıt ve artış özeti',
            subtitle: snapshot.rangeSummary,
            trailing: Icon(
              Icons.repeat_rounded,
              color: scheme.primary,
              size: 22,
            ),
          ),
          const SizedBox(height: 14),
          if (_subscriptions.isEmpty)
            const EmptyState(
              title: 'Tekrarlayan kayıt yok',
              description:
                  'Düzenli gelir veya ödeme eklediğinde geçmiş kayıt tahmini '
                  'burada görünür.',
            )
          else ...[
            for (final subscription in _subscriptions)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildSubscriptionOption(
                  context,
                  subscription,
                  selected?.id == subscription.id,
                  snapshot.paidTotalsBySubscriptionId[subscription.id] ?? 0,
                ),
              ),
            if (selected != null) ...[
              const SizedBox(height: 6),
              _buildRecurringDetail(context, selected, snapshot),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildSubscriptionOption(
    BuildContext context,
    Subscription subscription,
    bool isSelected,
    int paidTotal,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: () => setState(() => _selectedSubscriptionId = subscription.id),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? scheme.primary
                : scheme.outline.withValues(alpha: 0.7),
            width: isSelected ? 1.6 : 1,
          ),
          color: isSelected
              ? scheme.primary.withValues(alpha: 0.08)
              : Colors.transparent,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              subscription.name,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Bugünkü tutar '
              '${formatTransactionAmount(subscription.amount, subscription.type)} '
              '/ geçmişte eşleşen '
              '${_formatRecurringKurus(paidTotal, subscription.type)}',
              style: TextStyle(
                fontSize: 12,
                height: 1.4,
                color: scheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecurringDetail(
    BuildContext context,
    Subscription subscription,
    _Snapshot snapshot,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final historyDesc = _paymentHistory(
      snapshot.rangeTransactions,
      subscription,
    );
    final historyAsc = historyDesc.reversed.toList();
    final paidTotal = snapshot.paidTotalsBySubscriptionId[subscription.id] ?? 0;
    final increase = _latestIncrease(snapshot.rangeTransactions, subscription);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subscription.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${subscription.recurrenceLabel} / aylık etki '
                      '${formatTransactionAmount(subscription.monthlyEquivalent, subscription.type)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StampChip(
                subscription.isActive ? 'Aktif' : 'Pasif',
                color: subscription.isActive
                    ? scheme.primary
                    : scheme.onSurface.withValues(alpha: 0.5),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _RecurringStat(
                  label: 'Geçmiş toplam',
                  value: _formatRecurringKurus(paidTotal, subscription.type),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _RecurringStat(
                  label: 'Eşleşen kayıt',
                  value: '${historyDesc.length}',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _RecurringStat(
                  label: 'Son artış',
                  value: increase == null ? 'Yok' : formatKurus(increase),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (historyAsc.isEmpty)
            Container(
              height: 190,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: scheme.primary.withValues(alpha: 0.35),
                ),
              ),
              child: Text(
                'Bu tekrarlayan kayıt için geçmiş işlem eşleşmedi. Aynı kaynak '
                'veya benzer tutarla işlem eklediğinde grafik oluşur.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.5,
                  color: scheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            )
          else
            _buildHistoryBarChart(context, historyAsc),
        ],
      ),
    );
  }

  bool _showBarLabel(int index, int count) {
    if (count <= 4) return true;
    final step = (count / 4).ceil();
    return index % step == 0 || index == count - 1;
  }

  Widget _buildHistoryBarChart(
    BuildContext context,
    List<Transaction> historyAscending,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final count = historyAscending.length;
    final rodWidth = count <= 8 ? 18.0 : (count <= 16 ? 10.0 : 6.0);
    final foreground = scheme.onSurface;
    return SizedBox(
      height: 230,
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.center,
          gridData: FlGridData(
            drawVerticalLine: false,
            getDrawingHorizontalLine: (value) => FlLine(
              color: scheme.outline.withValues(alpha: 0.5),
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 32,
                interval: 1,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index < 0 || index >= count) {
                    return const SizedBox.shrink();
                  }
                  if (!_showBarLabel(index, count)) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      formatDateTr(historyAscending[index].occurredAt),
                      style: TextStyle(
                        fontSize: 9,
                        color: foreground.withValues(alpha: 0.6),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (group) => scheme.surface,
              tooltipRoundedRadius: 10,
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                final transaction = historyAscending[groupIndex];
                return BarTooltipItem(
                  formatDateTr(transaction.occurredAt),
                  TextStyle(
                    color: foreground,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                  children: [
                    TextSpan(
                      text:
                          '\n${formatKurus(amountToKurus(transaction.amount))}',
                      style: TextStyle(
                        color: foreground,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextSpan(
                      text: '\nGeçmiş kayıt tutarı',
                      style: TextStyle(
                        color: foreground.withValues(alpha: 0.7),
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          barGroups: [
            for (var i = 0; i < count; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: amountToKurus(historyAscending[i].amount).toDouble(),
                    color: scheme.primary,
                    width: rodWidth,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(8),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Small private widgets.
// ---------------------------------------------------------------------------

/// Standard section header: eyebrow + bold title + optional subtitle/stamp.
class _CardHeader extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const _CardHeader({
    required this.eyebrow,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Eyebrow(eyebrow),
              const SizedBox(height: 6),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}

/// Date picker field showing the selected local date (or a placeholder).
class _DateFieldButton extends StatelessWidget {
  final String label;
  final String value; // yyyy-MM-dd or ''
  final VoidCallback onTap;

  const _DateFieldButton({
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasValue = value.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: scheme.outline),
              color: scheme.surface,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.calendar_month_rounded,
                  size: 16,
                  color: scheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    hasValue ? _formatDateKeyTr(value) : 'Seçilmedi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: hasValue ? FontWeight.w700 : FontWeight.w500,
                      color: hasValue
                          ? scheme.onSurface
                          : scheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// One of the three amount columns of a monthly breakdown row.
class _MonthColumn extends StatelessWidget {
  final String label;
  final String amount;

  const _MonthColumn({required this.label, required this.amount});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: scheme.onSurface.withValues(alpha: 0.55),
          ),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            amount,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}

/// Mini stat box used in the recurring detail panel.
class _RecurringStat extends StatelessWidget {
  final String label;
  final String value;

  const _RecurringStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}
