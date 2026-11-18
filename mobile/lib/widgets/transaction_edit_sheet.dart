// Shared bottom-sheet editors for:
// 1. One-time transactions (`showTransactionEditSheet`)
// 2. Dual-mode recurring items (`showRecurringManagerSheet` — edit either all
//    future occurrences or a single past materialized payment)

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/models.dart';
import 'ledger_primitives.dart';

Future<bool?> showTransactionEditSheet({
  required BuildContext context,
  required TransactionItem transaction,
  required List<Category> categories,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (BuildContext ctx) =>
        _TransactionEditSheet(transaction: transaction, categories: categories),
  );
}

class _TransactionEditSheet extends StatefulWidget {
  const _TransactionEditSheet({
    required this.transaction,
    required this.categories,
  });

  final TransactionItem transaction;
  final List<Category> categories;

  @override
  State<_TransactionEditSheet> createState() => _TransactionEditSheetState();
}

class _TransactionEditSheetState extends State<_TransactionEditSheet> {
  late TransactionType _type;
  late String _categoryId;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _merchantCtrl;
  late final TextEditingController _descCtrl;
  late DateTime _occurredAtIstanbul;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _type = widget.transaction.type;
    _amountCtrl = TextEditingController(
      text: amountToEditableInput(widget.transaction.amount),
    );
    _merchantCtrl = TextEditingController(
      text: widget.transaction.merchant ?? '',
    );
    _descCtrl = TextEditingController(
      text: widget.transaction.description ?? '',
    );
    _occurredAtIstanbul =
        tryParseIstanbul(widget.transaction.occurredAt) ?? nowInIstanbul();

    final available = categoriesForType(widget.categories, _type);
    if (widget.transaction.categoryId != null &&
        available.any((Category c) => c.id == widget.transaction.categoryId)) {
      _categoryId = widget.transaction.categoryId!;
    } else {
      _categoryId = available.isNotEmpty ? available.first.id : '';
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _merchantCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _changeType(TransactionType nextType) {
    final available = categoriesForType(widget.categories, nextType);
    setState(() {
      _type = nextType;
      if (!available.any((Category c) => c.id == _categoryId)) {
        _categoryId = available.isNotEmpty ? available.first.id : '';
      }
    });
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime(
        _occurredAtIstanbul.year,
        _occurredAtIstanbul.month,
        _occurredAtIstanbul.day,
      ),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _occurredAtIstanbul.hour,
        minute: _occurredAtIstanbul.minute,
      ),
    );
    if (!mounted) return;
    setState(() {
      _occurredAtIstanbul = DateTime.utc(
        date.year,
        date.month,
        date.day,
        time?.hour ?? _occurredAtIstanbul.hour,
        time?.minute ?? _occurredAtIstanbul.minute,
      );
    });
  }

  Future<void> _save() async {
    final merchant = _merchantCtrl.text.trim();
    if (merchant.isEmpty) {
      setState(() => _error = 'Kurum veya mağaza adı zorunludur.');
      return;
    }
    final normalized = normalizeAmountInput(_amountCtrl.text);
    if (!isValidNormalizedAmount(normalized) ||
        amountToKurus(normalized) <= 0) {
      setState(() => _error = 'Geçerli bir tutar girer misin?');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    final state = AppStateScope.of(context);
    final occurredUtc = _occurredAtIstanbul.subtract(kIstanbulOffset);

    try {
      await state.api.updateTransaction(
        id: widget.transaction.id,
        amount: normalized,
        type: _type,
        categoryId: _categoryId.isEmpty ? null : _categoryId,
        merchant: merchant,
        description: _descCtrl.text,
        occurredAtIso: occurredUtc.toUtc().toIso8601String(),
      );
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(const SnackBar(content: Text('İşlem güncellendi.')));
      Navigator.of(context).pop(true);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = err.toString();
      });
    }
  }

  Future<void> _delete() async {
    final state = AppStateScope.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await state.api.deleteTransaction(widget.transaction.id);
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(const SnackBar(content: Text('İşlem silindi.')));
      Navigator.of(context).pop(true);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = err.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final availableCategories = categoriesForType(widget.categories, _type);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 18, 20, 24 + bottomInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'İşlemi düzenle',
                  style: context.displayStyle(fontSize: 22),
                ),
              ),
              IconButton(
                onPressed: _saving ? null : _delete,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: tokens.destructive,
                ),
                tooltip: 'İşlemi sil',
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(false),
                icon: const Icon(Icons.close_rounded),
                tooltip: 'Kapat',
              ),
            ],
          ),
          const SizedBox(height: 12),
          SegmentedButton<TransactionType>(
            segments: const <ButtonSegment<TransactionType>>[
              ButtonSegment<TransactionType>(
                value: TransactionType.expense,
                label: Text('Gider'),
                icon: Icon(Icons.south_west_rounded, size: 16),
              ),
              ButtonSegment<TransactionType>(
                value: TransactionType.income,
                label: Text('Gelir'),
                icon: Icon(Icons.north_east_rounded, size: 16),
              ),
            ],
            selected: <TransactionType>{_type},
            onSelectionChanged: (Set<TransactionType> s) =>
                _changeType(s.first),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Tutar (₺)',
                    hintText: 'Örn. 450,00',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: _pickDateTime,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Tarih ve saat',
                    ),
                    child: Text(
                      formatDateTimeObjectTR(_occurredAtIstanbul),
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
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            key: ValueKey<String>('edit-cat-${_type.apiValue}-$_categoryId'),
            initialValue:
                availableCategories.any((Category c) => c.id == _categoryId)
                ? _categoryId
                : (availableCategories.isNotEmpty
                      ? availableCategories.first.id
                      : null),
            decoration: const InputDecoration(labelText: 'Kategori'),
            items: availableCategories
                .map(
                  (Category c) => DropdownMenuItem<String>(
                    value: c.id,
                    child: Text(c.name),
                  ),
                )
                .toList(),
            onChanged: (String? v) {
              if (v != null) setState(() => _categoryId = v);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _merchantCtrl,
            decoration: const InputDecoration(
              labelText: 'Kurum / mağaza (zorunlu)',
              hintText: 'Örn. Migros, İşveren',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _descCtrl,
            decoration: const InputDecoration(
              labelText: 'Açıklama',
              hintText: 'İsteğe bağlı not',
            ),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 10),
            ErrorBanner(message: _error!),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(
                _saving ? 'Kaydediliyor...' : 'Değişiklikleri kaydet',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens the dual-mode recurring manager sheet (`Gelecektekilerin tümü` vs
/// `Geçmiş tek kayıt`).
Future<bool?> showRecurringManagerSheet({
  required BuildContext context,
  required SubscriptionItem subscription,
  required List<Category> categories,
  required List<TransactionItem> transactions,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (BuildContext ctx) => _RecurringManagerSheet(
      subscription: subscription,
      categories: categories,
      transactions: transactions,
    ),
  );
}

class _RecurringManagerSheet extends StatefulWidget {
  const _RecurringManagerSheet({
    required this.subscription,
    required this.categories,
    required this.transactions,
  });

  final SubscriptionItem subscription;
  final List<Category> categories;
  final List<TransactionItem> transactions;

  @override
  State<_RecurringManagerSheet> createState() => _RecurringManagerSheetState();
}

class _RecurringManagerSheetState extends State<_RecurringManagerSheet> {
  String _mode = 'future'; // 'future' | 'single'
  late final TextEditingController _nameCtrl;
  late final TextEditingController _merchantCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _intervalCtrl;
  late TransactionType _type;
  late BillingCycle _cycle;
  late RecurrenceUnit _unit;
  late String _categoryId;
  late String _nextBillingDate;
  late bool _isActive;

  late List<TransactionItem> _history;
  String? _selectedHistoryTxId;
  late final TextEditingController _singleAmountCtrl;

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final sub = widget.subscription;
    _nameCtrl = TextEditingController(text: sub.name);
    _merchantCtrl = TextEditingController(text: sub.merchant ?? sub.name);
    _amountCtrl = TextEditingController(
      text: amountToEditableInput(sub.amount),
    );
    _intervalCtrl = TextEditingController(
      text: sub.recurrenceInterval.toString(),
    );
    _type = sub.type;
    _cycle = sub.billingCycle;
    _unit = sub.recurrenceUnit;
    _nextBillingDate = sub.nextBillingDate ?? toApiDateString(nowInIstanbul());
    _isActive = sub.isActive;

    final available = categoriesForType(widget.categories, _type);
    if (sub.categoryId != null &&
        available.any((Category c) => c.id == sub.categoryId)) {
      _categoryId = sub.categoryId!;
    } else {
      _categoryId = available.isNotEmpty ? available.first.id : '';
    }

    _history = subscriptionPaymentHistory(widget.transactions, sub);
    _selectedHistoryTxId = _history.isNotEmpty ? _history.first.id : null;
    _singleAmountCtrl = TextEditingController(
      text: _history.isNotEmpty
          ? amountToEditableInput(_history.first.amount)
          : '',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _merchantCtrl.dispose();
    _amountCtrl.dispose();
    _intervalCtrl.dispose();
    _singleAmountCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveFuture() async {
    final name = _nameCtrl.text.trim();
    final merchant = _merchantCtrl.text.trim();
    if (name.isEmpty || merchant.isEmpty) {
      setState(() => _error = 'Başlık ve kurum alanları zorunludur.');
      return;
    }
    final normalized = normalizeAmountInput(_amountCtrl.text);
    if (!isValidNormalizedAmount(normalized) ||
        amountToKurus(normalized) <= 0) {
      setState(() => _error = 'Geçerli bir tutar girer misin?');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    final state = AppStateScope.of(context);
    final interval = int.tryParse(_intervalCtrl.text.trim()) ?? 1;

    try {
      await state.api.updateSubscription(
        id: widget.subscription.id,
        payload: <String, Object?>{
          'name': name,
          'merchant': merchant,
          'amount': normalized,
          'type': _type.apiValue,
          'billing_cycle': _cycle.apiValue,
          'recurrence_interval': _cycle == BillingCycle.custom
              ? interval.clamp(1, 365)
              : null,
          'recurrence_unit': _cycle == BillingCycle.custom
              ? _unit.apiValue
              : null,
          'next_billing_date': _nextBillingDate.isEmpty
              ? null
              : _nextBillingDate,
          'category_id': _categoryId.isEmpty ? null : _categoryId,
          'is_active': _isActive,
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Tekrarlayan kayıt güncellendi.')),
      );
      Navigator.of(context).pop(true);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = err.toString();
      });
    }
  }

  Future<void> _saveSinglePast() async {
    final txId = _selectedHistoryTxId;
    if (txId == null) return;
    final normalized = normalizeAmountInput(_singleAmountCtrl.text);
    if (!isValidNormalizedAmount(normalized) ||
        amountToKurus(normalized) <= 0) {
      setState(() => _error = 'Geçerli bir tutar girer misin?');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final state = AppStateScope.of(context);
    try {
      await state.api.updateTransaction(
        id: txId,
        amount: normalized,
        includeCategory: false,
      );
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Seçili geçmiş ödeme güncellendi.')),
      );
      Navigator.of(context).pop(true);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = err.toString();
      });
    }
  }

  Future<void> _deleteSubscription() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final state = AppStateScope.of(context);
    try {
      await state.api.deleteSubscription(widget.subscription.id);
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Tekrarlayan kayıt silindi.')),
      );
      Navigator.of(context).pop(true);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = err.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final availableCategories = categoriesForType(widget.categories, _type);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 18, 20, 24 + bottomInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Tekrarlayan kaydı yönet',
                  style: context.displayStyle(fontSize: 22),
                ),
              ),
              IconButton(
                onPressed: _saving ? null : _deleteSubscription,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: tokens.destructive,
                ),
                tooltip: 'Tekrarlayan kaydı sil',
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(false),
                icon: const Icon(Icons.close_rounded),
                tooltip: 'Kapat',
              ),
            ],
          ),
          const SizedBox(height: 10),
          SegmentedButton<String>(
            segments: const <ButtonSegment<String>>[
              ButtonSegment<String>(
                value: 'future',
                label: Text('Gelecektekilerin tümü'),
              ),
              ButtonSegment<String>(
                value: 'single',
                label: Text('Geçmiş tek kayıt'),
              ),
            ],
            selected: <String>{_mode},
            onSelectionChanged: (Set<String> s) =>
                setState(() => _mode = s.first),
          ),
          const SizedBox(height: 14),
          if (_mode == 'future') ...<Widget>[
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Kayıt adı'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _merchantCtrl,
              decoration: const InputDecoration(labelText: 'Kurum / mağaza'),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _amountCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Tutar (₺)'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<BillingCycle>(
                    initialValue: _cycle,
                    decoration: const InputDecoration(labelText: 'Döngü'),
                    items: BillingCycle.values
                        .map(
                          (BillingCycle c) => DropdownMenuItem<BillingCycle>(
                            value: c,
                            child: Text(c.labelTr),
                          ),
                        )
                        .toList(),
                    onChanged: (BillingCycle? v) {
                      if (v != null) setState(() => _cycle = v);
                    },
                  ),
                ),
              ],
            ),
            if (_cycle == BillingCycle.custom) ...<Widget>[
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _intervalCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Aralık'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<RecurrenceUnit>(
                      initialValue: _unit,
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
                        if (v != null) setState(() => _unit = v);
                      },
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue:
                  availableCategories.any((Category c) => c.id == _categoryId)
                  ? _categoryId
                  : (availableCategories.isNotEmpty
                        ? availableCategories.first.id
                        : null),
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: availableCategories
                  .map(
                    (Category c) => DropdownMenuItem<String>(
                      value: c.id,
                      child: Text(c.name),
                    ),
                  )
                  .toList(),
              onChanged: (String? v) {
                if (v != null) setState(() => _categoryId = v);
              },
            ),
            const SizedBox(height: 10),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(_isActive ? 'Durum: Aktif' : 'Durum: Duraklatıldı'),
              subtitle: const Text(
                'Duraklatıldığında yeni otomatik işlem üretilmez.',
              ),
              value: _isActive,
              onChanged: (bool v) => setState(() => _isActive = v),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 8),
              ErrorBanner(message: _error!),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : _saveFuture,
                child: Text(
                  _saving ? 'Kaydediliyor...' : 'Gelecek kayıtları güncelle',
                ),
              ),
            ),
          ] else ...<Widget>[
            if (_history.isEmpty)
              const EmptyStateCard(
                icon: Icons.history_rounded,
                title: 'Eşleşen geçmiş ödeme bulunamadı',
                description: 'Bu tekrarlayan kayda ait geçmiş bir işlem henüz oluşmamış.',
              )
            else ...<Widget>[
              DropdownButtonFormField<String>(
                initialValue: _selectedHistoryTxId,
                decoration: const InputDecoration(
                  labelText: 'Geçmiş ödeme seç',
                ),
                items: _history
                    .map(
                      (TransactionItem tx) => DropdownMenuItem<String>(
                        value: tx.id,
                        child: Text(
                          '${formatDateTR(tx.occurredAt)} · ${formatAmountString(tx.amount)}',
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (String? nextId) {
                  if (nextId == null) return;
                  final found = _history.firstWhere(
                    (TransactionItem t) => t.id == nextId,
                  );
                  setState(() {
                    _selectedHistoryTxId = nextId;
                    _singleAmountCtrl.text = amountToEditableInput(
                      found.amount,
                    );
                  });
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _singleAmountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Seçili ödeme tutarı (₺)',
                ),
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 8),
                ErrorBanner(message: _error!),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving ? null : _saveSinglePast,
                  child: Text(
                    _saving ? 'Kaydediliyor...' : 'Sadece bu ödemeyi güncelle',
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
