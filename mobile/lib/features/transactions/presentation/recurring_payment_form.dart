import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/money_text.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/core/widgets/stamp_label.dart';
import 'package:cuzdan_kocu/features/transactions/application/transaction_rules.dart';
import 'package:cuzdan_kocu/features/transactions/application/transactions_controller.dart';
import 'package:cuzdan_kocu/features/transactions/data/transactions_repository.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_form_parts.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_format.dart';

/// Picks one past payment of a recurring rule and edits only that record.
/// The rule itself and its future renewals are not touched.
class RecurringPaymentForm extends ConsumerStatefulWidget {
  const RecurringPaymentForm({super.key, required this.subscription});

  final Subscription subscription;

  @override
  ConsumerState<RecurringPaymentForm> createState() => _RecurringPaymentFormState();
}

class _RecurringPaymentFormState extends ConsumerState<RecurringPaymentForm> {
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _merchant = TextEditingController();
  final TextEditingController _description = TextEditingController();
  String? _selectedId;
  late String _type;
  String? _categoryId;
  DateTime _occurredAt = istanbulNow();
  String? _error;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _type = widget.subscription.type;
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
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final snapshot = visibleSnapshot(ref.watch(transactionsControllerProvider));
    final categories = snapshot?.categories ?? const <Category>[];
    final names = categoryNamesById(categories);
    final candidates = candidatePaymentsFor(
      widget.subscription,
      snapshot?.transactions ?? const <Transaction>[],
      DateTime.now(),
    );
    final hasSelection = _selectedId != null;
    final menu = categoryMenuItems(categories: categories, type: _type, selectedId: _categoryId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(
            color: palette.background.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(palette.radius),
            border: Border.all(color: palette.primary.withValues(alpha: 0.3)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              'Bu bölüm yalnızca seçtiğin geçmiş işlem kaydını değiştirir; gelecek kayıt planı aynı kalır.',
              style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Geçmiş kayıt seç', style: textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    candidates.isFallback
                        ? 'Benzer kayıt bulunamadı; aynı profile ait son kayıtlar gösteriliyor.'
                        : 'Bu tekrarlayan kayda benzeyen geçmiş işlemler.',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            StampLabel('${candidates.payments.length} kayıt', tilt: false),
          ],
        ),
        const SizedBox(height: 12),
        if (candidates.payments.isEmpty)
          ReceiptTape(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Geçmiş kayıt yok', style: textTheme.titleLarge),
                const SizedBox(height: 6),
                Text(
                  'Önce bu düzenli kayıt için bir işlem eklediğinde burada tek kaydı düzenleyebilirsin.',
                  style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
                ),
              ],
            ),
          )
        else
          for (final transaction in candidates.payments) ...<Widget>[
            _PaymentCandidate(
              transaction: transaction,
              categoryName: transaction.categoryId == null
                  ? 'Kategorisiz'
                  : names[transaction.categoryId] ?? 'Kategori',
              isSelected: _selectedId == transaction.id,
              onTap: () => _select(transaction),
            ),
            const SizedBox(height: 8),
          ],
        if (hasSelection) ...<Widget>[
          const SizedBox(height: 10),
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
            label: 'Kategori',
            child: SelectField<String?>(
              value: menu.value,
              items: menu.items,
              onChanged: (value) => setState(() => _categoryId = value),
            ),
          ),
          const SizedBox(height: 14),
          LabeledField(
            label: 'Tür',
            child: TransactionTypeToggle(value: _type, onChanged: _changeType),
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
        ],
        if (_error case final message?) ...<Widget>[
          const SizedBox(height: 14),
          FormErrorNote(message: message),
        ],
        const SizedBox(height: 18),
        FilledButton(
          onPressed: !hasSelection || _isSaving ? null : _save,
          child: Text(_isSaving ? 'Kaydediliyor...' : 'Seçili geçmiş kaydı güncelle'),
        ),
      ],
    );
  }

  void _fail(String message) => setState(() => _error = message);

  List<Category> _currentCategories() =>
      ref.read(transactionsControllerProvider.notifier).visibleCategories;

  void _select(Transaction transaction) {
    setState(() {
      _selectedId = transaction.id;
      _type = transaction.type;
      _categoryId = transaction.categoryId;
      _occurredAt = wallOf(transaction.occurredAt);
      _amount.text = amountInputText(transaction.amount);
      _merchant.text = transaction.merchant ?? '';
      _description.text = transaction.description ?? '';
      _error = null;
    });
  }

  void _changeType(String nextType) {
    setState(() {
      _type = nextType;
      if (!hasCategoryForType(_currentCategories(), _categoryId, nextType)) _categoryId = null;
    });
  }

  Future<void> _pickDate() async {
    final picked = await pickWallDateTime(context, _occurredAt);
    if (picked == null || !mounted) return;
    setState(() => _occurredAt = picked);
  }

  Future<void> _save() async {
    final selectedId = _selectedId;
    if (selectedId == null) {
      _fail('Düzenlemek için bir geçmiş kayıt seç.');
      return;
    }
    final kurus = parseAmountKurus(_amount.text);
    if (kurus == null) {
      _fail('Geçmiş kayıt tutarını 1250,50 biçiminde girer misin?');
      return;
    }
    final merchant = _merchant.text.trim();
    if (merchant.isEmpty) {
      _fail('Satıcı veya kaynak zorunlu.');
      return;
    }
    final description = _description.text.trim();
    final categoryId = categoryMenuItems(
      categories: _currentCategories(),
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
            selectedId,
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
        _fail(transactionErrorText(error, 'Geçmiş kayıt güncellenemedi, tekrar dener misin?'));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

class _PaymentCandidate extends StatelessWidget {
  const _PaymentCandidate({
    required this.transaction,
    required this.categoryName,
    required this.isSelected,
    required this.onTap,
  });

  final Transaction transaction;
  final String categoryName;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final amount = Money.fromApi(transaction.amount);
    return Material(
      color: isSelected ? palette.primary.withValues(alpha: 0.1) : palette.card,
      borderRadius: BorderRadius.circular(palette.radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(palette.radius),
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(palette.radius),
            border: Border.all(
              color: isSelected ? palette.primary : palette.border.withValues(alpha: 0.7),
              width: isSelected ? 1.6 : 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        transaction.merchant ?? transaction.description ?? 'İsimsiz kayıt',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${formatDate(transaction.occurredAt)} / $categoryName',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                MoneyText.kurus(
                  transaction.isIncome ? amount : -amount,
                  signed: true,
                  style: textTheme.titleMedium?.copyWith(
                    color: transaction.isIncome ? palette.income : palette.expense,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
