// Transactions hub combining:
// 1. `İşlemler` (One-time entry, Recurring entry, Receipt OCR scanner, custom
//    category creation, recurring monthly balance summary, recent transactions
//    & full-list sheets)
// 2. `Gelir/Gider` analytics tab (hidden automatically in KidLite mode)

import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/ledger_primitives.dart';
import '../../widgets/receipt_scanner_widgets.dart';
import '../../widgets/transaction_edit_sheet.dart';
import 'income_expense_view.dart';

enum TransactionsHubTab { transactions, incomeExpense }

class TransactionsHubScreen extends StatefulWidget {
  const TransactionsHubScreen({
    super.key,
    this.initialTab = TransactionsHubTab.transactions,
  });

  final TransactionsHubTab initialTab;

  @override
  State<TransactionsHubScreen> createState() => _TransactionsHubScreenState();
}

class _TransactionsHubScreenState extends State<TransactionsHubScreen> {
  late TransactionsHubTab _tab;
  List<Category> _categories = <Category>[];
  List<TransactionItem> _transactions = <TransactionItem>[];
  List<SubscriptionItem> _subscriptions = <SubscriptionItem>[];
  int? _loadedRevision;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
  }

  @override
  void didUpdateWidget(covariant TransactionsHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      _tab = widget.initialTab;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppStateScope.of(context);
    if (_loadedRevision != state.profileRevision) {
      _loadedRevision = state.profileRevision;
      _loadAll();
    }
  }

  Future<void> _loadAll() async {
    final state = AppStateScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await state.api.materializeRecurring();
    } catch (_) {}

    try {
      final res = await Future.wait<Object?>(<Future<Object?>>[
        state.api.listCategories(),
        state.api.listTransactions(limit: 200),
        state.api.listSubscriptions(),
      ]);
      if (!mounted) return;
      setState(() {
        _categories = res[0] as List<Category>;
        _transactions = res[1] as List<TransactionItem>;
        _subscriptions = res[2] as List<SubscriptionItem>;
        _loading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = err.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final isKid = state.isKidMode;
    final activeTab = isKid ? TransactionsHubTab.transactions : _tab;

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(18),
        child: ErrorBanner(message: _error!, onRetry: _loadAll),
      );
    }

    return Column(
      children: <Widget>[
        if (!isKid)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<TransactionsHubTab>(
                segments: const <ButtonSegment<TransactionsHubTab>>[
                  ButtonSegment<TransactionsHubTab>(
                    value: TransactionsHubTab.transactions,
                    label: Text('İşlemler & Fiş'),
                    icon: Icon(Icons.receipt_long_rounded, size: 17),
                  ),
                  ButtonSegment<TransactionsHubTab>(
                    value: TransactionsHubTab.incomeExpense,
                    label: Text('Gelir / Gider'),
                    icon: Icon(Icons.pie_chart_outline_rounded, size: 17),
                  ),
                ],
                selected: <TransactionsHubTab>{activeTab},
                onSelectionChanged: (Set<TransactionsHubTab> s) {
                  final chosen = s.first;
                  setState(() => _tab = chosen);
                  state.navigateTo(
                    chosen == TransactionsHubTab.incomeExpense
                        ? AppDestination.incomeExpense
                        : AppDestination.transactions,
                  );
                },
              ),
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadAll,
            child: activeTab == TransactionsHubTab.incomeExpense
                ? IncomeExpenseView(
                    categories: _categories,
                    transactions: _transactions,
                    subscriptions: _subscriptions,
                    onRefresh: _loadAll,
                  )
                : _TransactionsEntryAndListView(
                    categories: _categories,
                    transactions: _transactions,
                    subscriptions: _subscriptions,
                    onRefresh: _loadAll,
                  ),
          ),
        ),
      ],
    );
  }
}

class _TransactionsEntryAndListView extends StatefulWidget {
  const _TransactionsEntryAndListView({
    required this.categories,
    required this.transactions,
    required this.subscriptions,
    required this.onRefresh,
  });

  final List<Category> categories;
  final List<TransactionItem> transactions;
  final List<SubscriptionItem> subscriptions;
  final Future<void> Function() onRefresh;

  @override
  State<_TransactionsEntryAndListView> createState() =>
      _TransactionsEntryAndListViewState();
}

class _TransactionsEntryAndListViewState
    extends State<_TransactionsEntryAndListView> {
  String _entryMode = 'one_time'; // 'one_time' | 'recurring' | 'receipt'

  // One-time transaction fields.
  TransactionType _oneTimeType = TransactionType.expense;
  String _oneTimeCategoryId = '';
  final TextEditingController _oneTimeAmountCtrl = TextEditingController();
  final TextEditingController _oneTimeMerchantCtrl = TextEditingController();
  final TextEditingController _oneTimeDescCtrl = TextEditingController();
  late DateTime _oneTimeOccurredIstanbul;
  bool _submittingOneTime = false;
  String? _oneTimeError;

  // Recurring fields.
  TransactionType _recType = TransactionType.expense;
  String _recCategoryId = '';
  BillingCycle _recCycle = BillingCycle.monthly;
  RecurrenceUnit _recUnit = RecurrenceUnit.month;
  final TextEditingController _recNameCtrl = TextEditingController();
  final TextEditingController _recMerchantCtrl = TextEditingController();
  final TextEditingController _recAmountCtrl = TextEditingController();
  final TextEditingController _recIntervalCtrl = TextEditingController(
    text: '1',
  );
  late DateTime _recNextDate;
  bool _submittingRec = false;
  String? _recError;

  @override
  void initState() {
    super.initState();
    _oneTimeOccurredIstanbul = nowInIstanbul();
    _recNextDate = nowInIstanbul();
    _syncDefaultCategories();
  }

  @override
  void didUpdateWidget(covariant _TransactionsEntryAndListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncDefaultCategories();
  }

  void _syncDefaultCategories() {
    final oneCats = categoriesForType(widget.categories, _oneTimeType);
    if (!oneCats.any((Category c) => c.id == _oneTimeCategoryId)) {
      _oneTimeCategoryId = oneCats.isNotEmpty ? oneCats.first.id : '';
    }
    final recCats = categoriesForType(widget.categories, _recType);
    if (!recCats.any((Category c) => c.id == _recCategoryId)) {
      _recCategoryId = recCats.isNotEmpty ? recCats.first.id : '';
    }
  }

  @override
  void dispose() {
    _oneTimeAmountCtrl.dispose();
    _oneTimeMerchantCtrl.dispose();
    _oneTimeDescCtrl.dispose();
    _recNameCtrl.dispose();
    _recMerchantCtrl.dispose();
    _recAmountCtrl.dispose();
    _recIntervalCtrl.dispose();
    super.dispose();
  }

  Future<void> _promptCreateCustomCategory() async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: const Text('Yeni kategori ekle'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Kategori adı',
              hintText: 'Örn. Evcil hayvan, Kurs',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
              child: const Text('Ekle'),
            ),
          ],
        );
      },
    );
    if (name == null || name.isEmpty || !mounted) return;

    final state = AppStateScope.of(context);
    try {
      final created = await state.api.createCategory(name: name);
      if (!mounted) return;
      await widget.onRefresh();
      if (!mounted) return;
      setState(() {
        if (_entryMode == 'recurring') {
          _recCategoryId = created.id;
        } else {
          _oneTimeCategoryId = created.id;
        }
      });
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('"${created.name}" kategorisi eklendi.')),
      );
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(err.toString())));
    }
  }

  Future<void> _submitOneTime() async {
    final merchant = _oneTimeMerchantCtrl.text.trim();
    if (merchant.isEmpty) {
      setState(() => _oneTimeError = 'Kurum veya mağaza adı zorunludur.');
      return;
    }
    final normalized = normalizeAmountInput(_oneTimeAmountCtrl.text);
    if (!isValidNormalizedAmount(normalized) ||
        amountToKurus(normalized) <= 0) {
      setState(() => _oneTimeError = 'Geçerli bir tutar girer misin?');
      return;
    }

    setState(() {
      _submittingOneTime = true;
      _oneTimeError = null;
    });
    final state = AppStateScope.of(context);
    final occurredUtc = _oneTimeOccurredIstanbul.subtract(kIstanbulOffset);

    try {
      await state.api.createTransaction(
        amount: normalized,
        type: _oneTimeType,
        categoryId: _oneTimeCategoryId.isEmpty ? null : _oneTimeCategoryId,
        merchant: merchant,
        description: _oneTimeDescCtrl.text,
        occurredAtIso: occurredUtc.toUtc().toIso8601String(),
      );
      if (!mounted) return;
      _oneTimeAmountCtrl.clear();
      _oneTimeMerchantCtrl.clear();
      _oneTimeDescCtrl.clear();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('İşlem deftere kaydedildi.')),
      );
      await widget.onRefresh();
    } catch (err) {
      if (!mounted) return;
      setState(() => _oneTimeError = err.toString());
    } finally {
      if (mounted) setState(() => _submittingOneTime = false);
    }
  }

  Future<void> _submitRecurring() async {
    final name = _recNameCtrl.text.trim();
    final merchant = _recMerchantCtrl.text.trim();
    if (name.isEmpty || merchant.isEmpty) {
      setState(
        () => _recError = 'Kayıt adı ve kurum alanlarını doldurur musun?',
      );
      return;
    }
    final normalized = normalizeAmountInput(_recAmountCtrl.text);
    if (!isValidNormalizedAmount(normalized) ||
        amountToKurus(normalized) <= 0) {
      setState(() => _recError = 'Geçerli bir tutar girer misin?');
      return;
    }

    setState(() {
      _submittingRec = true;
      _recError = null;
    });
    final state = AppStateScope.of(context);
    final interval = (int.tryParse(_recIntervalCtrl.text.trim()) ?? 1).clamp(
      1,
      365,
    );

    try {
      await state.api.createSubscription(
        name: name,
        merchant: merchant,
        amount: normalized,
        type: _recType,
        billingCycle: _recCycle,
        recurrenceInterval: _recCycle == BillingCycle.custom ? interval : null,
        recurrenceUnit: _recCycle == BillingCycle.custom ? _recUnit : null,
        nextBillingDate: toApiDateString(_recNextDate),
        categoryId: _recCategoryId.isEmpty ? null : _recCategoryId,
      );
      if (!mounted) return;
      _recNameCtrl.clear();
      _recMerchantCtrl.clear();
      _recAmountCtrl.clear();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Tekrarlayan kayıt oluşturuldu.')),
      );
      await widget.onRefresh();
    } catch (err) {
      if (!mounted) return;
      setState(() => _recError = err.toString());
    } finally {
      if (mounted) setState(() => _submittingRec = false);
    }
  }

  String _categoryNameFor(String? id) {
    if (id == null || id.isEmpty) return 'Kategorisiz';
    for (final c in widget.categories) {
      if (c.id == id) return c.name;
    }
    return 'Kategorisiz';
  }

  void _openAllTransactionsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext sheetCtx) {
        var search = '';
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setSheetState) {
            final filtered = widget.transactions.where((TransactionItem tx) {
              if (search.trim().isEmpty) return true;
              final q = toTurkishLower(search);
              return toTurkishLower(tx.merchant ?? '').contains(q) ||
                  toTurkishLower(tx.description ?? '').contains(q) ||
                  toTurkishLower(_categoryNameFor(tx.categoryId)).contains(q);
            }).toList();

            return DraggableScrollableSheet(
              initialChildSize: 0.85,
              minChildSize: 0.5,
              maxChildSize: 0.95,
              expand: false,
              builder: (BuildContext context, ScrollController scrollCtrl) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                  child: Column(
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              'Tüm işlemler (${filtered.length})',
                              style: ctx.displayStyle(fontSize: 22),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(sheetCtx).pop(),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        onChanged: (String v) =>
                            setSheetState(() => search = v),
                        decoration: const InputDecoration(
                          hintText: 'Mağaza, kategori veya not ara...',
                          prefixIcon: Icon(Icons.search_rounded),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: ListView.separated(
                          controller: scrollCtrl,
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (BuildContext context, int index) {
                            final tx = filtered[index];
                            return _TransactionRowTile(
                              tx: tx,
                              categoryName: _categoryNameFor(tx.categoryId),
                              onTap: () async {
                                Navigator.of(sheetCtx).pop();
                                final changed = await showTransactionEditSheet(
                                  context: this.context,
                                  transaction: tx,
                                  categories: widget.categories,
                                );
                                if (changed == true) {
                                  await widget.onRefresh();
                                }
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final state = AppStateScope.of(context);
    final activeSubs = widget.subscriptions
        .where((SubscriptionItem s) => s.isActive)
        .toList();
    final recIncomeKurus = activeSubs
        .where((SubscriptionItem s) => s.type == TransactionType.income)
        .fold<int>(
          0,
          (int sum, SubscriptionItem s) =>
              sum + amountToKurus(s.monthlyEquivalent),
        );
    final recExpenseKurus = activeSubs
        .where((SubscriptionItem s) => s.type == TransactionType.expense)
        .fold<int>(
          0,
          (int sum, SubscriptionItem s) =>
              sum + amountToKurus(s.monthlyEquivalent),
        );
    final recNetKurus = recIncomeKurus - recExpenseKurus;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: <Widget>[
        LedgerSheet(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              StampBadge(
                label: state.isKidMode ? 'Hareket Ekle' : 'Kayıt Masası',
                icon: Icons.edit_note_rounded,
              ),
              const SizedBox(height: 8),
              Text(
                state.isKidMode
                    ? 'Harçlık, harcama veya fiş ekle'
                    : 'Gelir, gider, tekrarlayan ödeme ve fiş',
                style: context.displayStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<String>(
                  segments: const <ButtonSegment<String>>[
                    ButtonSegment<String>(
                      value: 'one_time',
                      label: Text('Tek seferlik'),
                    ),
                    ButtonSegment<String>(
                      value: 'recurring',
                      label: Text('Tekrarlayan'),
                    ),
                    ButtonSegment<String>(
                      value: 'receipt',
                      label: Text('Fiş tara'),
                    ),
                  ],
                  selected: <String>{_entryMode},
                  onSelectionChanged: (Set<String> s) =>
                      setState(() => _entryMode = s.first),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_entryMode == 'receipt')
          ReceiptUploaderSection(
            categories: widget.categories,
            onTransactionCreated: (_) => widget.onRefresh(),
          )
        else if (_entryMode == 'recurring')
          _buildRecurringForm(context, tokens)
        else
          _buildOneTimeForm(context, tokens),
        const SizedBox(height: 16),
        // Recurring monthly balance overview & list.
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: tokens.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: tokens.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'TEKRARLAYAN AYLIK DENGE',
                          style: context.eyebrowStyle(),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Net: ${formatKurus(recNetKurus)}',
                          style: context.displayStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w900,
                            color: recNetKurus >= 0
                                ? tokens.primary
                                : tokens.destructive,
                            tabular: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                  StampBadge(
                    label: '${activeSubs.length} aktif',
                    tilted: false,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Sabit gelir: ${formatKurus(recIncomeKurus)} · Sabit gider: ${formatKurus(recExpenseKurus)}',
                style: TextStyle(fontSize: 12.5, color: tokens.mutedForeground),
              ),
              if (widget.subscriptions.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                ...widget.subscriptions.take(5).map((SubscriptionItem sub) {
                  final isIncome = sub.type == TransactionType.income;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        final changed = await showRecurringManagerSheet(
                          context: context,
                          subscription: sub,
                          categories: widget.categories,
                          transactions: widget.transactions,
                        );
                        if (changed == true) {
                          await widget.onRefresh();
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: tokens.muted.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: tokens.border),
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              Icons.autorenew_rounded,
                              size: 19,
                              color: sub.isActive
                                  ? tokens.primary
                                  : tokens.mutedForeground,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    sub.name,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    '${sub.recurrenceLabel.isNotEmpty ? sub.recurrenceLabel : sub.billingCycle.labelTr}'
                                    '${sub.nextBillingDate != null ? ' · Sonraki: ${formatDateTR(sub.nextBillingDate)}' : ''}'
                                    '${!sub.isActive ? ' · Duraklatıldı' : ''}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: tokens.mutedForeground,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              formatTransactionAmount(sub.amount, sub.type),
                              style: context.displayStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: isIncome
                                    ? tokens.primary
                                    : tokens.foreground,
                                tabular: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        // Recent transactions preview & full sheet opener.
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: tokens.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: tokens.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('DEFTER KAYITLARI', style: context.eyebrowStyle()),
                        const SizedBox(height: 2),
                        Text(
                          'Son işlemler (${widget.transactions.length})',
                          style: context.displayStyle(fontSize: 21),
                        ),
                      ],
                    ),
                  ),
                  if (widget.transactions.length > 5)
                    TextButton(
                      onPressed: _openAllTransactionsSheet,
                      child: const Text('Tümünü gör'),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (widget.transactions.isEmpty)
                const EmptyStateCard(
                  icon: Icons.receipt_long_outlined,
                  title: 'Henüz kayıtlı işlem yok',
                  description: 'Yukarıdaki formdan ilk gelir, gider veya fiş kaydını ekleyebilirsin.',
                )
              else
                ...widget.transactions.take(8).map((TransactionItem tx) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _TransactionRowTile(
                      tx: tx,
                      categoryName: _categoryNameFor(tx.categoryId),
                      onTap: () async {
                        final changed = await showTransactionEditSheet(
                          context: context,
                          transaction: tx,
                          categories: widget.categories,
                        );
                        if (changed == true) {
                          await widget.onRefresh();
                        }
                      },
                    ),
                  );
                }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOneTimeForm(BuildContext context, LedgerTokens tokens) {
    final cats = categoriesForType(widget.categories, _oneTimeType);

    return ReceiptTapeCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: SegmentedButton<TransactionType>(
                  segments: const <ButtonSegment<TransactionType>>[
                    ButtonSegment<TransactionType>(
                      value: TransactionType.expense,
                      label: Text('Gider'),
                    ),
                    ButtonSegment<TransactionType>(
                      value: TransactionType.income,
                      label: Text('Gelir'),
                    ),
                  ],
                  selected: <TransactionType>{_oneTimeType},
                  onSelectionChanged: (Set<TransactionType> s) {
                    final next = s.first;
                    final nextCats = categoriesForType(widget.categories, next);
                    setState(() {
                      _oneTimeType = next;
                      if (!nextCats.any(
                        (Category c) => c.id == _oneTimeCategoryId,
                      )) {
                        _oneTimeCategoryId = nextCats.isNotEmpty
                            ? nextCats.first.id
                            : '';
                      }
                    });
                  },
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Yeni kategori ekle',
                onPressed: _promptCreateCustomCategory,
                icon: const Icon(Icons.create_new_folder_outlined),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _oneTimeAmountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Tutar (₺)',
                    hintText: 'Örn. 320,50',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: DateTime(
                        _oneTimeOccurredIstanbul.year,
                        _oneTimeOccurredIstanbul.month,
                        _oneTimeOccurredIstanbul.day,
                      ),
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (date == null || !context.mounted) return;
                    final time = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay(
                        hour: _oneTimeOccurredIstanbul.hour,
                        minute: _oneTimeOccurredIstanbul.minute,
                      ),
                    );
                    if (!mounted) return;
                    setState(() {
                      _oneTimeOccurredIstanbul = DateTime.utc(
                        date.year,
                        date.month,
                        date.day,
                        time?.hour ?? _oneTimeOccurredIstanbul.hour,
                        time?.minute ?? _oneTimeOccurredIstanbul.minute,
                      );
                    });
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Tarih ve saat',
                    ),
                    child: Text(
                      formatDateTimeObjectTR(_oneTimeOccurredIstanbul),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            key: ValueKey<String>(
              'one-cat-${_oneTimeType.apiValue}-$_oneTimeCategoryId',
            ),
            initialValue: cats.any((Category c) => c.id == _oneTimeCategoryId)
                ? _oneTimeCategoryId
                : (cats.isNotEmpty ? cats.first.id : null),
            decoration: const InputDecoration(labelText: 'Kategori'),
            items: cats
                .map(
                  (Category c) => DropdownMenuItem<String>(
                    value: c.id,
                    child: Text(c.name),
                  ),
                )
                .toList(),
            onChanged: (String? v) {
              if (v != null) setState(() => _oneTimeCategoryId = v);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _oneTimeMerchantCtrl,
            decoration: const InputDecoration(
              labelText: 'Kurum / mağaza (zorunlu)',
              hintText: 'Örn. BİM, İSKİ, Maaş ödemesi',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _oneTimeDescCtrl,
            decoration: const InputDecoration(
              labelText: 'Açıklama (isteğe bağlı)',
              hintText: 'Kısa not',
            ),
          ),
          if (_oneTimeError != null) ...<Widget>[
            const SizedBox(height: 10),
            ErrorBanner(message: _oneTimeError!),
          ],
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _submittingOneTime ? null : _submitOneTime,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(
              _submittingOneTime ? 'Kaydediliyor...' : 'Deftere kaydet',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecurringForm(BuildContext context, LedgerTokens tokens) {
    final cats = categoriesForType(widget.categories, _recType);

    return ReceiptTapeCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SegmentedButton<TransactionType>(
            segments: const <ButtonSegment<TransactionType>>[
              ButtonSegment<TransactionType>(
                value: TransactionType.expense,
                label: Text('Tekrarlayan gider'),
              ),
              ButtonSegment<TransactionType>(
                value: TransactionType.income,
                label: Text('Tekrarlayan gelir'),
              ),
            ],
            selected: <TransactionType>{_recType},
            onSelectionChanged: (Set<TransactionType> s) {
              final next = s.first;
              final nextCats = categoriesForType(widget.categories, next);
              setState(() {
                _recType = next;
                if (!nextCats.any((Category c) => c.id == _recCategoryId)) {
                  _recCategoryId = nextCats.isNotEmpty ? nextCats.first.id : '';
                }
              });
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _recNameCtrl,
            decoration: const InputDecoration(
              labelText: 'Kayıt başlığı',
              hintText: 'Örn. Ev kirası, İnternet faturası, Aylık maaş',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _recMerchantCtrl,
            decoration: const InputDecoration(
              labelText: 'Kurum / ödeme yeri',
              hintText: 'Örn. Türk Telekom, Ev sahibi',
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _recAmountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Tutar (₺)',
                    hintText: 'Örn. 650,00',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<BillingCycle>(
                  initialValue: _recCycle,
                  decoration: const InputDecoration(labelText: 'Sıklık'),
                  items: BillingCycle.values
                      .map(
                        (BillingCycle c) => DropdownMenuItem<BillingCycle>(
                          value: c,
                          child: Text(c.labelTr),
                        ),
                      )
                      .toList(),
                  onChanged: (BillingCycle? v) {
                    if (v != null) setState(() => _recCycle = v);
                  },
                ),
              ),
            ],
          ),
          if (_recCycle == BillingCycle.custom) ...<Widget>[
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _recIntervalCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Her kaç'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<RecurrenceUnit>(
                    initialValue: _recUnit,
                    decoration: const InputDecoration(labelText: 'Birim'),
                    items: RecurrenceUnit.values
                        .map(
                          (RecurrenceUnit u) =>
                              DropdownMenuItem<RecurrenceUnit>(
                                value: u,
                                child: Text(u.labelTr),
                              ),
                        )
                        .toList(),
                    onChanged: (RecurrenceUnit? v) {
                      if (v != null) setState(() => _recUnit = v);
                    },
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: DropdownButtonFormField<String>(
                  key: ValueKey<String>(
                    'rec-cat-${_recType.apiValue}-$_recCategoryId',
                  ),
                  initialValue: cats.any((Category c) => c.id == _recCategoryId)
                      ? _recCategoryId
                      : (cats.isNotEmpty ? cats.first.id : null),
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: cats
                      .map(
                        (Category c) => DropdownMenuItem<String>(
                          value: c.id,
                          child: Text(c.name),
                        ),
                      )
                      .toList(),
                  onChanged: (String? v) {
                    if (v != null) setState(() => _recCategoryId = v);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: DateTime(
                        _recNextDate.year,
                        _recNextDate.month,
                        _recNextDate.day,
                      ),
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null && mounted) {
                      setState(() => _recNextDate = picked);
                    }
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Sonraki tarih',
                    ),
                    child: Text(
                      formatDateObjectTR(_recNextDate),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_recError != null) ...<Widget>[
            const SizedBox(height: 10),
            ErrorBanner(message: _recError!),
          ],
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _submittingRec ? null : _submitRecurring,
            icon: const Icon(Icons.repeat_rounded, size: 18),
            label: Text(
              _submittingRec ? 'Kaydediliyor...' : 'Tekrarlayan kaydı oluştur',
            ),
          ),
        ],
      ),
    );
  }
}

class _TransactionRowTile extends StatelessWidget {
  const _TransactionRowTile({
    required this.tx,
    required this.categoryName,
    required this.onTap,
  });

  final TransactionItem tx;
  final String categoryName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final isIncome = tx.type == TransactionType.income;

    return InkWell(
      borderRadius: BorderRadius.circular(15),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: tokens.muted.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: tokens.border),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: (isIncome ? tokens.primary : tokens.accent).withValues(
                  alpha: 0.14,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                tx.source == TransactionSource.receiptOcr
                    ? Icons.receipt_rounded
                    : (isIncome
                          ? Icons.north_east_rounded
                          : Icons.south_west_rounded),
                size: 19,
                color: isIncome ? tokens.primary : tokens.accentForeground,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    tx.merchant?.isNotEmpty == true
                        ? tx.merchant!
                        : categoryName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '$categoryName · ${formatDateTR(tx.occurredAt)} · ${tx.source.labelTr}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: tokens.mutedForeground,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formatTransactionAmount(tx.amount, tx.type),
              style: context.displayStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w900,
                color: isIncome ? tokens.primary : tokens.foreground,
                tabular: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
