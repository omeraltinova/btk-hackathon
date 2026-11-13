import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/core/widgets/state_views.dart';
import 'package:cuzdan_kocu/features/transactions/application/transaction_rules.dart';
import 'package:cuzdan_kocu/features/transactions/application/transactions_controller.dart';
import 'package:cuzdan_kocu/features/transactions/data/transactions_repository.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_form_parts.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_format.dart';

// SHARED API (owned by the transactions feature). Opens the edit form for one
// transaction in a bottom sheet. Resolves true when the row was saved or deleted.
Future<bool?> showTransactionEditSheet(BuildContext context, {required Transaction transaction}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: true,
    builder: (_) => _TransactionEditSheet(transaction: transaction),
  );
}

class _TransactionEditSheet extends ConsumerStatefulWidget {
  const _TransactionEditSheet({required this.transaction});

  final Transaction transaction;

  @override
  ConsumerState<_TransactionEditSheet> createState() => _TransactionEditSheetState();
}

class _TransactionEditSheetState extends ConsumerState<_TransactionEditSheet> {
  late String _type;
  late String? _categoryId;
  late DateTime _occurredAt;
  late final TextEditingController _amount;
  late final TextEditingController _merchant;
  late final TextEditingController _description;
  String? _error;
  bool _isSaving = false;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    final transaction = widget.transaction;
    _type = transaction.type;
    _categoryId = transaction.categoryId;
    _occurredAt = wallOf(transaction.occurredAt);
    _amount = TextEditingController(text: amountInputText(transaction.amount));
    _merchant = TextEditingController(text: transaction.merchant ?? '');
    _description = TextEditingController(text: transaction.description ?? '');
  }

  @override
  void dispose() {
    _amount.dispose();
    _merchant.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(transactionsControllerProvider);
    final snapshot = visibleSnapshot(state);
    if (snapshot == null) {
      final error = state.error;
      return TransactionSheetFrame(
        title: 'İşlemi düzenle',
        child: error == null
            ? const LoadingBlock()
            : ErrorState(
                message: transactionErrorText(
                  error,
                  'İşlemler yüklenemedi, biraz sonra tekrar dener misin?',
                ),
                onRetry: () => ref.invalidate(transactionsControllerProvider),
              ),
      );
    }

    final palette = context.palette;
    final menu = categoryMenuItems(
      categories: snapshot.categories,
      type: _type,
      selectedId: _categoryId,
    );
    final isBusy = _isSaving || _isDeleting;

    return TransactionSheetFrame(
      title: 'İşlemi düzenle',
      description: 'Tutar, tarih, kategori ve not alanlarını güncelleyebilirsin.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          LabeledField(
            label: 'Tür',
            child: TransactionTypeToggle(value: _type, onChanged: _changeType),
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
            label: 'Kategori',
            child: SelectField<String?>(
              value: menu.value,
              items: menu.items,
              onChanged: (value) => setState(() => _categoryId = value),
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
            child: TextField(
              controller: _merchant,
              decoration: const InputDecoration(hintText: 'Örn. Migros, maaş, kira'),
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
          const SizedBox(height: 20),
          FilledButton(
            onPressed: isBusy ? null : _save,
            child: Text(_isSaving ? 'Kaydediliyor...' : 'İşlemi güncelle'),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: palette.destructive),
            onPressed: isBusy ? null : _delete,
            child: Text(_isDeleting ? 'Siliniyor...' : 'İşlemi sil'),
          ),
        ],
      ),
    );
  }

  void _changeType(String nextType) {
    final categories = ref.read(transactionsControllerProvider.notifier).visibleCategories;
    setState(() {
      _type = nextType;
      if (!hasCategoryForType(categories, _categoryId, nextType)) _categoryId = null;
    });
  }

  Future<void> _pickDate() async {
    final picked = await pickWallDateTime(context, _occurredAt);
    if (picked == null || !mounted) return;
    setState(() => _occurredAt = picked);
  }

  void _fail(String message) => setState(() => _error = message);

  Future<void> _save() async {
    final kurus = parseAmountKurus(_amount.text);
    if (kurus == null) {
      _fail('Tutarı 1250,50 biçiminde girer misin?');
      return;
    }
    final merchant = _merchant.text.trim();
    if (merchant.isEmpty) {
      _fail('Satıcı veya kaynak zorunlu.');
      return;
    }
    final description = _description.text.trim();
    final categories = ref.read(transactionsControllerProvider.notifier).visibleCategories;
    final categoryId = categoryMenuItems(
      categories: categories,
      type: _type,
      selectedId: _categoryId,
    ).value;
    setState(() {
      _error = null;
      _isSaving = true;
    });
    try {
      await ref
          .read(transactionsControllerProvider.notifier)
          .updateTransaction(
            widget.transaction.id,
            TransactionInput(
              amount: Money.toApi(kurus),
              type: _type,
              occurredAt: toApiDateTime(_occurredAt),
              categoryId: categoryId,
              merchant: merchant,
              description: description.isEmpty ? null : description,
            ),
          );
      if (mounted) Navigator.of(context).pop(true);
    } on Exception catch (error) {
      if (mounted) {
        _fail(transactionErrorText(error, 'İşlem güncellenemedi, tekrar dener misin?'));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'İşlemi sil',
      message: 'Bu işlem kaydı silinsin mi? Bu işlem geri alınamaz.',
      confirmLabel: 'Sil',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _error = null;
      _isDeleting = true;
    });
    try {
      await ref
          .read(transactionsControllerProvider.notifier)
          .deleteTransaction(widget.transaction.id);
      if (mounted) Navigator.of(context).pop(true);
    } on Exception catch (error) {
      if (mounted) _fail(transactionErrorText(error, 'İşlem silinemedi, tekrar dener misin?'));
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }
}
