import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/category_groups.dart';
import '../../core/format/tr_format.dart';
import '../../core/theme/app_colors.dart';
import '../../data/api_client.dart';
import '../../data/models/transaction.dart';
import '../../data/repositories/core_repos.dart';
import '../../providers/data_providers.dart';
import '../../providers/providers.dart';
import '../../widgets/common.dart';

/// Create/edit a one-off transaction (income or expense).
///
/// Mirrors the web's single-entry form: amount (TR comma input), type,
/// category suggestion, merchant, description, date.
class TransactionFormSheet extends ConsumerStatefulWidget {
  const TransactionFormSheet({super.key, this.existing});

  final Transaction? existing;

  @override
  ConsumerState<TransactionFormSheet> createState() => _TransactionFormSheetState();
}

class _TransactionFormSheetState extends ConsumerState<TransactionFormSheet> {
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _merchant = TextEditingController();
  final TextEditingController _description = TextEditingController();
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  TransactionType _type = TransactionType.expense;
  String? _categoryId;
  DateTime _occurredAt = DateTime.now();
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final Transaction? t = widget.existing;
    if (t != null) {
      _amount.text = TrFormat.amountInput(t.amount);
      _type = t.type;
      _categoryId = t.categoryId;
      _merchant.text = t.merchant ?? '';
      _description.text = t.description ?? '';
      _occurredAt = t.occurredAt;
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _merchant.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final DateTime? date = await showDatePicker(
      context: context,
      initialDate: _occurredAt,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      locale: const Locale('tr', 'TR'),
      helpText: 'İşlem tarihi',
    );
    if (date == null || !mounted) return;
    final TimeOfDay? time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_occurredAt),
      helpText: 'Saat',
    );
    if (!mounted) return;
    setState(() {
      _occurredAt = DateTime(
        date.year,
        date.month,
        date.day,
        time?.hour ?? 12,
        time?.minute ?? 0,
      );
    });
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);

    // Turkish comma input → backend decimal.
    final String normalized = TrFormat.normalizeAmountInput(_amount.text.trim());
    final TransactionRepository repo = ref.read(transactionRepoProvider);
    try {
      if (_isEdit) {
        await repo.update(
          widget.existing!.id,
          TransactionUpdateInput(
            amount: normalized,
            type: _type,
            categoryId: _categoryId,
            description: _description.text.trim().isEmpty ? null : _description.text.trim(),
            merchant: _merchant.text.trim().isEmpty ? null : _merchant.text.trim(),
            occurredAt: _occurredAt.toUtc().toIso8601String(),
          ),
        );
      } else {
        await repo.create(
          TransactionCreateInput(
            amount: normalized,
            type: _type,
            categoryId: _categoryId,
            description: _description.text.trim().isEmpty ? null : _description.text.trim(),
            merchant: _merchant.text.trim().isEmpty ? null : _merchant.text.trim(),
            occurredAt: _occurredAt.toUtc().toIso8601String(),
          ),
        );
      }
      bumpDataVersion(ref);
      if (mounted) {
        Navigator.of(context).pop();
        showToast(context, _isEdit ? 'İşlem güncellendi' : 'İşlem eklendi');
      }
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.detail, error: true);
    } catch (_) {
      if (mounted) showToast(context, 'Bir sorun çıktı, tekrar dener misin?', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    final List<Category> categories =
        ref.watch(categoriesProvider).valueOrNull ?? const <Category>[];
    final List<Category> typeCategories = CategoryGroups.forType(categories, _type);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: p.border)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _isEdit ? 'İşlemi düzenle' : 'Yeni işlem',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: p.foreground,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<TransactionType>(
                    segments: const [
                      ButtonSegment(
                        value: TransactionType.expense,
                        label: Text('Gider'),
                        icon: Icon(Icons.north_east, size: 17),
                      ),
                      ButtonSegment(
                        value: TransactionType.income,
                        label: Text('Gelir'),
                        icon: Icon(Icons.south_west, size: 17),
                      ),
                    ],
                    selected: {_type},
                    onSelectionChanged: (Set<TransactionType> s) => setState(() {
                      _type = s.first;
                      // Reset category if it no longer matches the type.
                      if (_categoryId != null &&
                          !CategoryGroups.hasForType(categories, _categoryId!, _type)) {
                        _categoryId = null;
                      }
                    }),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    autofocus: !_isEdit,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: p.foreground,
                    ),
                    decoration: InputDecoration(
                      hintText: '0,00',
                      suffixText: '₺',
                      suffixStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.mutedForeground),
                      filled: true,
                    ),
                    validator: (String? v) {
                      final String normalized = TrFormat.normalizeAmountInput(v ?? '');
                      if (!TrFormat.isValidAmount(normalized)) {
                        return 'Geçerli bir tutar gir (örn. 247,50)';
                      }
                      return null;
                    },
                    onChanged: (String v) {
                      // Auto-insert thousands dot? Keep raw; format on save.
                    },
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: _categoryId,
                    decoration: const InputDecoration(
                      labelText: 'Kategori',
                      prefixIcon: Icon(Icons.category_outlined, size: 20),
                    ),
                    items: [
                      const DropdownMenuItem<String>(value: null, child: Text('Kategori seçilmedi')),
                      for (final Category c in typeCategories)
                        DropdownMenuItem<String>(value: c.id, child: Text(c.name)),
                    ],
                    onChanged: (String? v) => setState(() => _categoryId = v),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _merchant,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Satıcı (örn. Migros)',
                      prefixIcon: Icon(Icons.storefront_outlined, size: 20),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _description,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Not (isteğe bağlı)',
                      prefixIcon: Icon(Icons.notes_outlined, size: 20),
                    ),
                  ),
                  const SizedBox(height: 14),
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _pickDate,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Tarih',
                        prefixIcon: Icon(Icons.event_outlined, size: 20),
                      ),
                      child: Text(
                        '${TrFormat.date(_occurredAt)}  ${_occurredAt.hour.toString().padLeft(2, '0')}:${_occurredAt.minute.toString().padLeft(2, '0')}',
                        style: TextStyle(fontSize: 14, color: p.foreground),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _saving ? null : _submit,
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                    child: _saving
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.4, color: p.onPrimary),
                          )
                        : Text(_isEdit ? 'Kaydet' : 'İşlemi ekle'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
