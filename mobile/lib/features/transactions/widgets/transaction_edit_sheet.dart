import 'package:cuzdan_kocu/core/network/api_error.dart';
import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/category_groups.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/utils/money_input.dart';
import 'package:cuzdan_kocu/core/widgets/app_toast.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/models/finance_models.dart';
import 'package:cuzdan_kocu/state/dashboard_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Bottom sheet editor for an existing transaction (`PATCH /api/transactions/{id}`),
/// matching `TransactionEditDialog.tsx`.
class TransactionEditSheet extends ConsumerStatefulWidget {
  const TransactionEditSheet({
    super.key,
    required this.transaction,
    required this.categories,
    this.onSaved,
  });

  final TransactionModel transaction;
  final List<CategoryModel> categories;
  final ValueChanged<TransactionModel>? onSaved;

  @override
  ConsumerState<TransactionEditSheet> createState() =>
      _TransactionEditSheetState();
}

class _TransactionEditSheetState extends ConsumerState<TransactionEditSheet> {
  late String _type;
  late TextEditingController _amountCtrl;
  late TextEditingController _merchantCtrl;
  late TextEditingController _descCtrl;
  String? _categoryId;
  late DateTime _occurredAt;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final tx = widget.transaction;
    _type = tx.type;
    _amountCtrl = TextEditingController(text: amountInput(tx.amount));
    _merchantCtrl = TextEditingController(text: tx.merchant ?? '');
    _descCtrl = TextEditingController(text: tx.description ?? '');
    _categoryId = tx.categoryId;
    _occurredAt =
        tryParseIsoDateTime(tx.occurredAt)?.toLocal() ?? DateTime.now();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _merchantCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _occurredAt,
      firstDate: DateTime(2015),
      lastDate: DateTime(2035),
      locale: const Locale('tr', 'TR'),
    );
    if (pickedDate == null || !mounted) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_occurredAt),
    );
    setState(() {
      _occurredAt = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime?.hour ?? _occurredAt.hour,
        pickedTime?.minute ?? _occurredAt.minute,
      );
    });
  }

  Future<void> _submit() async {
    final normalized = normalizeAmountInput(_amountCtrl.text);
    if (!isValidAmount(normalized) || amountToKurus(normalized) <= 0) {
      setState(() => _error = 'Tutarı 1250,50 biçiminde girer misin?');
      return;
    }
    if (_merchantCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Satıcı veya kaynak zorunlu.');
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      final updated = await ref
          .read(dashboardProvider.notifier)
          .updateTransaction(
            id: widget.transaction.id,
            amount: normalized,
            type: _type,
            categoryId: _categoryId,
            merchant: _merchantCtrl.text,
            description: _descCtrl.text,
            occurredAt: _occurredAt,
          );
      widget.onSaved?.call(updated);
      if (mounted) {
        Navigator.of(context).pop();
        showAppToast(context, 'İşlem güncellendi.');
      }
    } on ApiError catch (err) {
      setState(() {
        _isSaving = false;
        _error = err.detail;
      });
    } catch (_) {
      setState(() {
        _isSaving = false;
        _error = 'İşlem güncellenemedi, tekrar dener misin?';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final filteredCategories = categoriesForType(widget.categories, _type);
    final validSelectedId =
        filteredCategories.any((cat) => cat.id == _categoryId)
        ? _categoryId
        : null;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.90,
        ),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: c.border)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: c.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'İşlemi düzenle',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  IconButton(
                    onPressed: _isSaving
                        ? null
                        : () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x, size: 20),
                  ),
                ],
              ),
              Text(
                'Tutar, tarih, kategori ve not alanlarını güncelleyebilirsin.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              if (_error != null) ...<Widget>[
                ErrorCallout(message: _error!),
                const SizedBox(height: 12),
              ],
              Row(
                children: <Widget>[
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _type,
                      decoration: const InputDecoration(labelText: 'Tür'),
                      items: const <DropdownMenuItem<String>>[
                        DropdownMenuItem(
                          value: 'expense',
                          child: Text('Gider'),
                        ),
                        DropdownMenuItem(value: 'income', child: Text('Gelir')),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          _type = v;
                          if (_categoryId != null &&
                              !hasCategoryForType(
                                widget.categories,
                                _categoryId!,
                                v,
                              )) {
                            _categoryId = null;
                          }
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _amountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Tutar',
                        hintText: '1250,50',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: validSelectedId,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: <DropdownMenuItem<String?>>[
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Kategori seçme'),
                  ),
                  ...filteredCategories.map(
                    (cat) => DropdownMenuItem<String?>(
                      value: cat.id,
                      child: Text(
                        cat.isCustom ? '${cat.name} · özel' : cat.name,
                      ),
                    ),
                  ),
                ],
                onChanged: (v) => setState(() => _categoryId = v),
              ),
              const SizedBox(height: 12),
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _pickDateTime,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Tarih ve saat',
                    suffixIcon: Icon(LucideIcons.calendar, size: 18),
                  ),
                  child: Text(formatLocalDateTimeTR(_occurredAt)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _merchantCtrl,
                decoration: const InputDecoration(
                  labelText: 'Satıcı veya kaynak',
                  hintText: 'Örn. Migros, maaş, kira',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _descCtrl,
                decoration: const InputDecoration(
                  labelText: 'Not',
                  hintText: 'Kısa açıklama',
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _isSaving ? null : _submit,
                child: Text(_isSaving ? 'Kaydediliyor...' : 'İşlemi güncelle'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
