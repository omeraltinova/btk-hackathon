import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/features/transactions/application/transaction_rules.dart';
import 'package:cuzdan_kocu/features/transactions/application/transactions_controller.dart';
import 'package:cuzdan_kocu/features/transactions/data/transactions_repository.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_form_parts.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_format.dart';

/// Creates a recurring income or expense rule (`Tekrarlayan` on the web).
class RecurringEntryForm extends ConsumerStatefulWidget {
  const RecurringEntryForm({super.key});

  @override
  ConsumerState<RecurringEntryForm> createState() => _RecurringEntryFormState();
}

class _RecurringEntryFormState extends ConsumerState<RecurringEntryForm> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _interval = TextEditingController(text: '1');
  final TextEditingController _category = TextEditingController();
  final TextEditingController _merchant = TextEditingController();
  String _type = expenseType;
  String _cycle = 'monthly';
  String _unit = 'month';
  DateTime? _nextBillingDate;
  String? _error;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _interval.dispose();
    _category.dispose();
    _merchant.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = visibleSnapshot(ref.watch(transactionsControllerProvider));
    final categories = snapshot?.categories ?? const <Category>[];
    final visible = categoriesForType(categories, _type);
    final isExpense = _type == expenseType;
    final isCustom = _cycle == 'custom';
    final nextDate = _nextBillingDate;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LabeledField(
          label: 'Tür',
          child: TransactionTypeToggle(value: _type, onChanged: _changeType),
        ),
        const SizedBox(height: 14),
        LabeledField(
          label: 'Ad',
          child: TextField(
            controller: _name,
            decoration: InputDecoration(hintText: isExpense ? 'Ödeme adı' : 'Maaş, kira geliri'),
          ),
        ),
        const SizedBox(height: 14),
        LabeledField(
          label: 'Tutar',
          child: TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(hintText: 'Tutar gir'),
          ),
        ),
        const SizedBox(height: 14),
        LabeledField(
          label: 'Yenilenme',
          child: SelectField<String>(
            value: _cycle,
            items: <DropdownMenuItem<String>>[
              for (final entry in billingCycleLabels.entries)
                DropdownMenuItem<String>(value: entry.key, child: Text(entry.value)),
            ],
            onChanged: (value) {
              if (value != null) _changeCycle(value);
            },
          ),
        ),
        if (isCustom) ...<Widget>[
          const SizedBox(height: 14),
          LabeledField(
            label: 'Tekrar aralığı',
            child: TextField(
              controller: _interval,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(hintText: '1'),
            ),
          ),
          const SizedBox(height: 14),
          LabeledField(
            label: 'Aralık birimi',
            child: SelectField<String>(
              value: _unit,
              items: <DropdownMenuItem<String>>[
                for (final entry in recurrenceUnitLabels.entries)
                  DropdownMenuItem<String>(value: entry.key, child: Text(entry.value)),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _unit = value);
              },
            ),
          ),
        ],
        const SizedBox(height: 14),
        LabeledField(
          label: 'Sonraki tarih',
          child: PickerField(
            text: nextDate == null ? null : wallDateLabel(nextDate),
            placeholder: 'Tarih seç (isteğe bağlı)',
            icon: Icons.calendar_today_outlined,
            onTap: _pickNextDate,
            onClear: nextDate == null ? null : () => setState(() => _nextBillingDate = null),
          ),
        ),
        const SizedBox(height: 14),
        LabeledField(
          label: isExpense ? 'Gider kategorisi / zarf' : 'Gelir kategorisi',
          helper: isExpense
              ? 'Aynı kategoride açık zarf varsa gerçekleşen gider otomatik o zarfı doldurur.'
              : 'Gelir zarfa eklenmez; zarflar sadece gerçekleşen giderleri takip eder.',
          child: SuggestionField(
            controller: _category,
            options: uniqueSuggestions(visible.map((category) => category.name)),
            hintText: isExpense
                ? 'Zarf kategorisi seç veya yeni yaz'
                : 'Gelir kategorisi seç veya yeni yaz',
          ),
        ),
        const SizedBox(height: 14),
        LabeledField(
          label: 'Kurum veya satıcı',
          child: SuggestionField(
            controller: _merchant,
            options: merchantSuggestions(
              snapshot?.transactions ?? const <Transaction>[],
              snapshot?.subscriptions ?? const <Subscription>[],
            ),
            hintText: 'Örn. Netflix, maaş kurumu',
          ),
        ),
        if (_error case final message?) ...<Widget>[
          const SizedBox(height: 14),
          FormErrorNote(message: message),
        ],
        const SizedBox(height: 18),
        FilledButton(
          onPressed: _isSubmitting ? null : _submit,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(_isSubmitting ? 'Kaydediliyor...' : 'Tekrarlayan kaydı ekle'),
              const SizedBox(width: 8),
              const Icon(Icons.add, size: 18),
            ],
          ),
        ),
      ],
    );
  }

  List<Category> _currentCategories() =>
      ref.read(transactionsControllerProvider.notifier).visibleCategories;

  void _changeType(String nextType) {
    final visibleNext = categoriesForType(_currentCategories(), nextType);
    setState(() {
      _type = nextType;
      if (findCategoryByInput(visibleNext, _category.text) == null) _category.clear();
    });
  }

  /// Weekly, yearly and monthly (also custom) reset the interval the way the web does.
  void _changeCycle(String nextCycle) {
    setState(() {
      _cycle = nextCycle;
      _interval.text = '1';
      _unit = switch (nextCycle) {
        'weekly' => 'week',
        'yearly' => 'year',
        _ => 'month',
      };
    });
  }

  Future<void> _pickNextDate() async {
    final picked = await pickWallDate(context, _nextBillingDate);
    if (picked == null || !mounted) return;
    setState(() => _nextBillingDate = picked);
  }

  void _fail(String message) => setState(() => _error = message);

  void _reset() {
    setState(() {
      _name.clear();
      _amount.clear();
      _category.clear();
      _merchant.clear();
      _type = expenseType;
      _cycle = 'monthly';
      _unit = 'month';
      _interval.text = '1';
      _nextBillingDate = null;
    });
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    final kurus = parseAmountKurus(_amount.text);
    final isCustom = _cycle == 'custom';
    final interval = int.tryParse(_interval.text.trim());
    final typedCategory = _category.text.trim();
    final merchant = _merchant.text.trim();
    final visible = categoriesForType(_currentCategories(), _type);
    final nextDate = _nextBillingDate;
    if (name.length < 2) {
      _fail('Tekrarlayan kayıt adı en az iki karakter olmalı.');
      return;
    }
    if (kurus == null) {
      _fail('Tekrarlayan kayıt tutarını 1250,50 biçiminde girer misin?');
      return;
    }
    if (isCustom && (interval == null || interval < 1)) {
      _fail('Özel tekrar aralığını 1 veya daha büyük bir sayı olarak girer misin?');
      return;
    }
    if (typedCategory.length == 1 && findCategoryByInput(visible, typedCategory) == null) {
      _fail('Yeni kategori adı en az iki karakter olmalı.');
      return;
    }
    if (merchant.isEmpty) {
      _fail('Kurum veya satıcı zorunlu.');
      return;
    }

    setState(() {
      _error = null;
      _isSubmitting = true;
    });
    try {
      final controller = ref.read(transactionsControllerProvider.notifier);
      final categoryId = await controller.resolveCategoryId(
        input: typedCategory,
        type: _type,
        allowed: visible,
      );
      await controller.createSubscription(
        SubscriptionInput(
          name: name,
          merchant: merchant,
          amount: Money.toApi(kurus),
          type: _type,
          billingCycle: _cycle,
          recurrenceInterval: isCustom ? interval : null,
          recurrenceUnit: isCustom ? _unit : null,
          nextBillingDate: nextDate == null ? null : toApiDate(nextDate),
          categoryId: categoryId,
          isActive: true,
        ),
      );
      if (mounted) _reset();
    } on Exception catch (error) {
      if (mounted) {
        _fail(transactionErrorText(error, 'Tekrarlayan kayıt kaydedilemedi, tekrar dener misin?'));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }
}
