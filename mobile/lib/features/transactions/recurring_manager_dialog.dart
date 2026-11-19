import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format.dart';
import '../../../core/money_input.dart';
import '../../../data/api_client.dart';
import '../../../data/category_groups.dart';
import '../../../data/models.dart';
import '../../../data/services.dart';
import '../../../data/session.dart';
import '../../../shared/widgets.dart';
import 'transaction_edit_dialog.dart';

enum _ManagerMode { future, single }

/// Recurring record manager (mobile port of RecurringManagerDialog):
/// either update the future renewal rule (PATCH subscription) or fix a
/// single past materialized transaction (PATCH transaction).
class RecurringManagerDialog extends ConsumerStatefulWidget {
  final Subscription subscription;
  final List<Category> categories;
  final List<Transaction> transactions;
  final Future<void> Function() onChanged;

  const RecurringManagerDialog({
    super.key,
    required this.subscription,
    required this.categories,
    required this.transactions,
    required this.onChanged,
  });

  @override
  ConsumerState<RecurringManagerDialog> createState() =>
      _RecurringManagerDialogState();
}

class _RecurringManagerDialogState
    extends ConsumerState<RecurringManagerDialog> {
  _ManagerMode _mode = _ManagerMode.future;
  Transaction? _selectedPast;

  // Future-rule form state.
  late String _type;
  late final TextEditingController _name;
  late final TextEditingController _amount;
  late String _billingCycle;
  DateTime? _nextBilling;
  late final TextEditingController _interval;
  late String _recurrenceUnit;
  String? _categoryId;
  late bool _isActive;
  late final TextEditingController _merchant;
  String? _futureError;
  bool _savingFuture = false;
  String? _ownerId;

  @override
  void initState() {
    super.initState();
    final sub = widget.subscription;
    final session = ref.read(sessionProvider);
    _ownerId = session.isLoggedIn ? session.effectiveUser.id : null;
    _type = sub.type;
    _name = TextEditingController(text: sub.name);
    _amount = TextEditingController(text: amountInput(sub.amount));
    _billingCycle = sub.billingCycle;
    _nextBilling = sub.nextBillingDate == null
        ? null
        : DateTime.tryParse(sub.nextBillingDate!);
    _interval = TextEditingController(text: sub.recurrenceInterval.toString());
    _recurrenceUnit = sub.recurrenceUnit;
    _categoryId = sub.categoryId;
    _isActive = sub.isActive;
    _merchant = TextEditingController(text: sub.merchant ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _interval.dispose();
    _merchant.dispose();
    super.dispose();
  }

  bool _isCandidate(Transaction tx, Subscription sub) {
    // FK match wins; a different non-null FK disqualifies.
    if (tx.subscriptionId != null) {
      return tx.subscriptionId == sub.id;
    }
    if (tx.type != sub.type) return false;
    final now = DateTime.now();
    if (DateTime.tryParse(tx.occurredAt)?.isAfter(now) ?? false) return false;
    if (tx.source == 'recurring') return true;
    final merchant = trLower(tx.merchant ?? '');
    final subMerchant = trLower(sub.merchant ?? '');
    final name = trLower(sub.name);
    if (merchant.isNotEmpty &&
        subMerchant.isNotEmpty &&
        (merchant.contains(subMerchant) || subMerchant.contains(merchant))) {
      return true;
    }
    if (merchant.contains(name) ||
        trLower(tx.description ?? '').contains(name)) {
      return true;
    }
    return amountToKurus(tx.amount) == amountToKurus(sub.amount);
  }

  ({List<Transaction> items, bool isFallback}) get _pastCandidates {
    final sub = widget.subscription;
    final now = DateTime.now();
    final sameOwner =
        widget.transactions.where((tx) {
          final date = DateTime.tryParse(tx.occurredAt);
          return tx.userId == sub.userId &&
              tx.type == sub.type &&
              date != null &&
              !date.isAfter(now);
        }).toList()..sort(
          (a, b) => DateTime.parse(
            b.occurredAt,
          ).compareTo(DateTime.parse(a.occurredAt)),
        );
    final matched = sameOwner.where((tx) => _isCandidate(tx, sub)).toList();
    return (
      items: (matched.isEmpty ? sameOwner : matched).take(8).toList(),
      isFallback: matched.isEmpty,
    );
  }

  bool _sameProfile() {
    if (!mounted) return false;
    final session = ref.read(sessionProvider);
    return session.isLoggedIn && session.effectiveUser.id == _ownerId;
  }

  Future<void> _deleteRecurring() async {
    if (_savingFuture || !_sameProfile()) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tekrarlayan kaydı sil'),
        content: Text(
          '"${widget.subscription.name}" tekrarlayan kaydı silinsin mi? Geçmiş işlemler korunur.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true || !_sameProfile()) return;
    setState(() {
      _savingFuture = true;
      _futureError = null;
    });
    try {
      await ref
          .read(subscriptionServiceProvider)
          .delete(widget.subscription.id);
      if (!_sameProfile()) return;
      await widget.onChanged();
      if (mounted && _sameProfile()) Navigator.pop(context);
    } catch (error) {
      if (_sameProfile()) {
        setState(
          () => _futureError = error is ApiException
              ? error.detail
              : 'Tekrarlayan kayıt silinemedi, tekrar dener misin?',
        );
      }
    } finally {
      if (_sameProfile()) setState(() => _savingFuture = false);
    }
  }

  Future<void> _saveFuture() async {
    if (_savingFuture || !_sameProfile()) return;
    final amountRaw = _amount.text.trim();
    final merchant = _merchant.text.trim();
    if (!isValidAmount(amountRaw) ||
        amountToKurus(normalizeAmountInput(amountRaw)) <= 0) {
      setState(
        () => _futureError =
            'Gelecek kayıt tutarını 1250,50 biçiminde girer misin?',
      );
      return;
    }
    if (_name.text.trim().length < 2) {
      setState(() => _futureError = 'Kayıt adı en az iki karakter olmalı.');
      return;
    }
    if (merchant.isEmpty) {
      setState(() => _futureError = 'Kurum veya satıcı zorunlu.');
      return;
    }
    if (_billingCycle == 'custom') {
      final interval = int.tryParse(_interval.text.trim());
      if (interval == null || interval < 1 || interval > 3650) {
        setState(
          () => _futureError =
              'Gelecek kayıtlar için tekrar aralığı 1 veya daha büyük olmalı.',
        );
        return;
      }
    }
    setState(() {
      _futureError = null;
      _savingFuture = true;
    });
    try {
      await ref.read(subscriptionServiceProvider).update(widget.subscription.id, {
        'name': _name.text.trim(),
        'merchant': merchant,
        'amount': normalizeAmountInput(amountRaw),
        'type': _type,
        'billing_cycle': _billingCycle,
        if (_billingCycle == 'custom') ...{
          'recurrence_interval': int.parse(_interval.text.trim()),
          'recurrence_unit': _recurrenceUnit,
        },
        'next_billing_date': _nextBilling == null
            ? null
            : '${_nextBilling!.year.toString().padLeft(4, '0')}-${_nextBilling!.month.toString().padLeft(2, '0')}-${_nextBilling!.day.toString().padLeft(2, '0')}',
        'category_id': _categoryId,
        'is_active': _isActive,
      });
      if (!_sameProfile()) return;
      await widget.onChanged();
      if (mounted && _sameProfile()) Navigator.pop(context);
    } catch (e) {
      if (_sameProfile()) {
        setState(
          () => _futureError = e is ApiException
              ? e.detail
              : 'Gelecek kayıtlar güncellenemedi, tekrar dener misin?',
        );
      }
    } finally {
      if (_sameProfile()) setState(() => _savingFuture = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sub = widget.subscription;
    final candidates = _pastCandidates;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 620),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tekrarlayan kaydı yönet',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tek bir geçmiş gelir/gider kaydını düzeltebilir veya gelecekteki tüm yenilemeleri değiştirebilirsin.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: scheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        sub.name,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    StampChip(
                      sub.isActive ? 'Aktif' : 'Pasif',
                      color: sub.isActive
                          ? scheme.primary
                          : scheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<_ManagerMode>(
                    direction: Axis.vertical,
                    segments: const [
                      ButtonSegment(
                        value: _ManagerMode.future,
                        label: Text('Gelecektekilerin tümü'),
                      ),
                      ButtonSegment(
                        value: _ManagerMode.single,
                        label: Text('Geçmiş tek kayıt'),
                      ),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (set) =>
                        setState(() => _mode = set.first),
                  ),
                ),
                const SizedBox(height: 12),
                _mode == _ManagerMode.future
                    ? _futureForm(scheme)
                    : _singleForm(
                        scheme,
                        candidates.items,
                        candidates.isFallback,
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _futureForm(ColorScheme scheme) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Düzenli kayıt kuralını değiştir',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Bu değişiklik gelecek yenileme planını etkiler; geçmiş işlem kayıtları aynı kalır.',
          style: TextStyle(
            fontSize: 11.5,
            height: 1.4,
            color: scheme.onSurface.withValues(alpha: 0.55),
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _type,
          decoration: const InputDecoration(labelText: 'Tür'),
          items: const [
            DropdownMenuItem(value: 'expense', child: Text('Gider')),
            DropdownMenuItem(value: 'income', child: Text('Gelir')),
          ],
          onChanged: (v) {
            if (v == null) return;
            setState(() {
              _type = v;
              if (!categoriesForType(
                widget.categories,
                v,
              ).any((c) => c.id == _categoryId)) {
                _categoryId = null;
              }
            });
          },
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _name,
          decoration: const InputDecoration(labelText: 'Ad'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Tutar'),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: _billingCycle,
          decoration: const InputDecoration(labelText: 'Yenilenme'),
          items: const [
            DropdownMenuItem(value: 'weekly', child: Text('Haftalık')),
            DropdownMenuItem(value: 'monthly', child: Text('Aylık')),
            DropdownMenuItem(value: 'yearly', child: Text('Yıllık')),
            DropdownMenuItem(value: 'custom', child: Text('Özel')),
          ],
          onChanged: (v) => setState(() => _billingCycle = v ?? 'monthly'),
        ),
        const SizedBox(height: 10),
        InkWell(
          onTap: () async {
            final date = await showDatePicker(
              context: context,
              locale: const Locale('tr', 'TR'),
              initialDate:
                  _nextBilling ?? istanbulNow().add(const Duration(days: 7)),
              firstDate: DateTime(2000),
              lastDate: istanbulNow().add(const Duration(days: 3650)),
            );
            if (date != null && mounted) setState(() => _nextBilling = date);
          },
          borderRadius: BorderRadius.circular(12),
          child: InputDecorator(
            decoration: const InputDecoration(labelText: 'Sonraki tarih'),
            child: Text(
              _nextBilling == null
                  ? 'Seçilmedi'
                  : '${_nextBilling!.day.toString().padLeft(2, '0')}.${_nextBilling!.month.toString().padLeft(2, '0')}.${_nextBilling!.year}',
            ),
          ),
        ),
        if (_billingCycle == 'custom') ...[
          const SizedBox(height: 10),
          TextField(
            controller: _interval,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Tekrar aralığı'),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _recurrenceUnit,
            decoration: const InputDecoration(labelText: 'Aralık birimi'),
            items: const [
              DropdownMenuItem(value: 'day', child: Text('Gün')),
              DropdownMenuItem(value: 'week', child: Text('Hafta')),
              DropdownMenuItem(value: 'month', child: Text('Ay')),
              DropdownMenuItem(value: 'year', child: Text('Yıl')),
            ],
            onChanged: (v) => setState(() => _recurrenceUnit = v ?? 'month'),
          ),
        ],
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          key: ValueKey('category-$_type'),
          initialValue: _categoryId,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Kategori'),
          items: [
            const DropdownMenuItem(value: null, child: Text('Kategori seçme')),
            if (_categoryId != null &&
                !categoriesForType(
                  widget.categories,
                  _type,
                ).any((c) => c.id == _categoryId))
              DropdownMenuItem(
                value: _categoryId,
                child: const Text('Mevcut kategori (kullanılamıyor)'),
              ),
            ...categoriesForType(widget.categories, _type).map(
              (c) => DropdownMenuItem(
                value: c.id,
                child: Text(
                  c.userId != null ? '${c.name} · özel' : c.name,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
          onChanged: (v) => setState(() => _categoryId = v),
        ),
        const SizedBox(height: 10),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Durum'),
          subtitle: Text(_isActive ? 'Aktif' : 'Pasif'),
          value: _isActive,
          onChanged: (v) => setState(() => _isActive = v),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _merchant,
          decoration: const InputDecoration(
            labelText: 'Kurum veya satıcı',
            hintText: 'Örn. Netflix, maaş kurumu',
          ),
        ),
        if (_futureError != null) ...[
          const SizedBox(height: 10),
          ErrorBanner(message: _futureError!),
        ],
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _savingFuture ? null : _saveFuture,
            child: Text(
              _savingFuture
                  ? 'Kaydediliyor...'
                  : 'Gelecekteki tüm kayıtları güncelle',
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _savingFuture ? null : _deleteRecurring,
            icon: const Icon(Icons.delete_outline),
            label: const Text('Tekrarlayan kaydı sil'),
          ),
        ),
      ],
    );
  }

  Widget _singleForm(
    ColorScheme scheme,
    List<Transaction> candidates,
    bool isFallback,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Seçili işlem kaydını düzelt',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Bu bölüm yalnızca seçtiğin geçmiş işlem kaydını değiştirir; gelecek kayıt planı aynı kalır.',
          style: TextStyle(
            fontSize: 11.5,
            height: 1.4,
            color: scheme.onSurface.withValues(alpha: 0.55),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isFallback
              ? 'Benzer kayıt bulunamadı; aynı profile ait son kayıtlar gösteriliyor.'
              : 'Bu tekrarlayan kayda benzeyen geçmiş işlemler.',
          style: TextStyle(
            fontSize: 11.5,
            color: scheme.onSurface.withValues(alpha: 0.55),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${candidates.length} kayıt',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 8),
        if (candidates.isEmpty)
          const EmptyState(
            title: 'Geçmiş kayıt yok',
            description:
                'Önce bu düzenli kayıt için bir işlem eklediğinde burada tek kaydı düzenleyebilirsin.',
          )
        else
          RadioGroup<String>(
            groupValue: _selectedPast?.id,
            onChanged: (value) => setState(() {
              _selectedPast = candidates
                  .where((c) => c.id == value)
                  .firstOrNull;
            }),
            child: Column(
              children: [
                ...candidates.map(
                  (tx) => RadioListTile<String>(
                    value: tx.id,
                    title: Text(
                      tx.merchant ?? tx.description ?? 'İsimsiz işlem',
                      style: const TextStyle(fontSize: 13),
                    ),
                    subtitle: Text(
                      '${formatDateTr(tx.occurredAt)} · ${formatKurus(amountToKurus(tx.amount))}',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
          ),
        if (_selectedPast != null) ...[
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Seçili geçmiş kaydı güncelle'),
              onPressed: () {
                final selected = _selectedPast!;
                final service = ref.read(transactionServiceProvider);
                final onChanged = widget.onChanged;
                final categories = widget.categories;
                final navigator = Navigator.of(context);
                navigator.pop();
                showDialog<void>(
                  context: navigator.context,
                  builder: (_) => TransactionEditDialog(
                    transaction: selected,
                    categories: categories,
                    title: 'Geçmiş kaydı düzenle',
                    description:
                        'Yalnızca bu işlem kaydı güncellenir; gelecek plan değişmez.',
                    onSave: (payload) async {
                      await service.update(selected.id, payload);
                      await onChanged();
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}
