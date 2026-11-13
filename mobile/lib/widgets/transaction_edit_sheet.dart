import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api/api_exception.dart';
import '../core/format/tl_format.dart';
import '../models/category.dart';
import '../models/transaction.dart';
import '../state/app_state.dart';
import 'forms.dart';
import 'ledger.dart';

Future<Transaction?> showTransactionEditSheet(
  BuildContext context, {
  required Transaction transaction,
  required List<Category> categories,
}) {
  return showModalBottomSheet<Transaction>(
    context: context,
    isScrollControlled: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: TransactionEditSheet(
        transaction: transaction,
        categories: categories,
      ),
    ),
  );
}

class TransactionEditSheet extends StatefulWidget {
  const TransactionEditSheet({
    super.key,
    required this.transaction,
    required this.categories,
  });

  final Transaction transaction;
  final List<Category> categories;

  @override
  State<TransactionEditSheet> createState() => _TransactionEditSheetState();
}

class _TransactionEditSheetState extends State<TransactionEditSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _merchant;
  late final TextEditingController _description;
  late String _type;
  late DateTime _occurredAt;
  String? _categoryId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(
      text: TlFormat.inputFromApi(widget.transaction.amount),
    );
    _merchant = TextEditingController(text: widget.transaction.merchant ?? '');
    _description = TextEditingController(
      text: widget.transaction.description ?? '',
    );
    _type = widget.transaction.type;
    _occurredAt =
        TlFormat.parseDateTime(widget.transaction.occurredAt) ??
        TlFormat.nowIstanbul();
    _categoryId = widget.transaction.categoryId;
  }

  @override
  void dispose() {
    _amount.dispose();
    _merchant.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final kurus = TlFormat.tryParseKurus(_amount.text);
    if (kurus == null || kurus <= 0) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final updated = await context.read<AppState>().api.updateTransaction(
        widget.transaction.id,
        TransactionUpdateInput(
          amount: TlFormat.toApiAmount(kurus),
          type: _type,
          categoryId: _categoryId,
          merchant: _merchant.text.trim(),
          description: _description.text.trim().isEmpty
              ? null
              : _description.text.trim(),
          occurredAt: TlFormat.toApiTimestamp(_occurredAt),
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop(updated);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _saving = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'İşlem güncellenemedi, tekrar dener misin?';
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final visibleCategories = widget.categories.where((category) {
      if (_type == 'income') {
        // Zarfs are expense limits; never offer budget-managed categories for
        // income (web `categoriesForType` parity).
        return category.budgetMonthly == null;
      }
      return true;
    }).toList();
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 22),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'İşlemi düzenle',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 2),
              Text(
                'Tutar, tarih, kategori ve not alanlarını güncelleyebilirsin.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              SegmentedToggle(
                options: const ['Gider', 'Gelir'],
                value: _type == 'income' ? 'Gelir' : 'Gider',
                onChanged: (value) => setState(() {
                  _type = value == 'Gelir' ? 'income' : 'expense';
                  if (_type == 'income') {
                    final selected = widget.categories
                        .where((c) => c.id == _categoryId)
                        .firstOrNull;
                    if (selected?.budgetMonthly != null) _categoryId = null;
                  }
                }),
              ),
              const FieldGap(),
              AmountField(controller: _amount),
              const FieldGap(),
              CategoryPicker(
                categories: visibleCategories,
                value: _categoryId,
                onChanged: (value) => setState(() => _categoryId = value),
              ),
              const FieldGap(),
              DateTimeField(
                value: _occurredAt,
                onChanged: (value) => setState(() => _occurredAt = value),
              ),
              const FieldGap(),
              AppTextField(
                controller: _merchant,
                label: 'Satıcı veya kaynak',
                prefixIcon: Icons.storefront_outlined,
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? 'Satıcı veya kaynak zorunlu.'
                    : null,
              ),
              const FieldGap(),
              AppTextField(controller: _description, label: 'Not', maxLines: 2),
              if (_error != null) ...[
                const SizedBox(height: 10),
                ErrorNote(_error!),
              ],
              const SizedBox(height: 16),
              PrimaryButton(
                label: _saving ? 'Güncelleniyor...' : 'İşlemi güncelle',
                loading: _saving,
                icon: Icons.save_outlined,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
