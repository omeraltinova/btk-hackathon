import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/auth/kid_mode.dart';
import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/features/transactions/application/transaction_rules.dart';
import 'package:cuzdan_kocu/features/transactions/application/transactions_controller.dart';
import 'package:cuzdan_kocu/features/transactions/data/transactions_repository.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_form_parts.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_format.dart';

/// One-time income or expense entry (`Tek seferlik` on the web).
class OneTimeEntryForm extends ConsumerStatefulWidget {
  const OneTimeEntryForm({super.key});

  @override
  ConsumerState<OneTimeEntryForm> createState() => _OneTimeEntryFormState();
}

class _OneTimeEntryFormState extends ConsumerState<OneTimeEntryForm> {
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _category = TextEditingController();
  final TextEditingController _merchant = TextEditingController();
  final TextEditingController _description = TextEditingController();
  String _type = expenseType;
  DateTime _occurredAt = istanbulNow();
  String? _error;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _amount.dispose();
    _category.dispose();
    _merchant.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isKid = ref.watch(isKidModeProvider);
    final snapshot = visibleSnapshot(ref.watch(transactionsControllerProvider));
    final categories = snapshot?.categories ?? const <Category>[];
    final visible = categoriesForType(categories, _type);
    final isExpense = _type == expenseType;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LabeledField(
          label: 'Tür',
          child: TransactionTypeToggle(
            value: _type,
            expenseLabel: isKid ? 'Harcadım' : 'Gider',
            incomeLabel: isKid ? 'Aldım' : 'Gelir',
            onChanged: _changeType,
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
          label: isExpense ? 'Gider kategorisi / zarf' : 'Gelir kategorisi',
          helper: isExpense
              ? 'Aynı kategoride açık zarf varsa bu gider otomatik o zarfın harcanan tutarına eklenir.'
              : 'Gelir zarfa eklenmez; zarflar sadece gider limitlerini takip eder.',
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
          label: 'Tarih ve saat',
          child: PickerField(
            text: wallDateTimeLabel(_occurredAt),
            placeholder: '',
            icon: Icons.event_outlined,
            onTap: _pickDate,
          ),
        ),
        const SizedBox(height: 14),
        LabeledField(
          label: 'Satıcı veya kaynak',
          child: SuggestionField(
            controller: _merchant,
            options: merchantSuggestions(
              snapshot?.transactions ?? const <Transaction>[],
              snapshot?.subscriptions ?? const <Subscription>[],
            ),
            hintText: 'Örn. Migros, maaş, kira',
          ),
        ),
        const SizedBox(height: 14),
        LabeledField(
          label: 'Not',
          child: TextField(
            controller: _description,
            decoration: const InputDecoration(hintText: 'Kısa açıklama'),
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
              Text(_isSubmitting ? 'Kaydediliyor...' : 'Tek seferlik kaydı ekle'),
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

  Future<void> _pickDate() async {
    final picked = await pickWallDateTime(context, _occurredAt);
    if (picked == null || !mounted) return;
    setState(() => _occurredAt = picked);
  }

  void _fail(String message) => setState(() => _error = message);

  void _reset() {
    setState(() {
      _amount.clear();
      _category.clear();
      _merchant.clear();
      _description.clear();
      _occurredAt = istanbulNow();
    });
  }

  Future<void> _submit() async {
    final kurus = parseAmountKurus(_amount.text);
    final typedCategory = _category.text.trim();
    final merchant = _merchant.text.trim();
    final visible = categoriesForType(_currentCategories(), _type);
    if (kurus == null) {
      _fail('Tutarı 1250,50 biçiminde girer misin?');
      return;
    }
    if (typedCategory.length == 1 && findCategoryByInput(visible, typedCategory) == null) {
      _fail('Yeni kategori adı en az iki karakter olmalı.');
      return;
    }
    if (merchant.isEmpty) {
      _fail('Satıcı veya kaynak zorunlu.');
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
      final description = _description.text.trim();
      await controller.createTransaction(
        TransactionInput(
          amount: Money.toApi(kurus),
          type: _type,
          occurredAt: toApiDateTime(_occurredAt),
          categoryId: categoryId,
          merchant: merchant,
          description: description.isEmpty ? null : description,
        ),
      );
      if (mounted) _reset();
    } on Exception catch (error) {
      if (mounted) {
        _fail(transactionErrorText(error, 'İşlem kaydedilemedi, tekrar dener misin?'));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }
}
