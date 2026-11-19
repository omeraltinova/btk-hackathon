import 'package:cuzdan_kocu/core/network/api_error.dart';
import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/category_groups.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/utils/money_input.dart';
import 'package:cuzdan_kocu/core/utils/recurring_analysis.dart';
import 'package:cuzdan_kocu/core/widgets/app_toast.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/models/finance_models.dart';
import 'package:cuzdan_kocu/state/dashboard_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// 2-mode Recurring Manager Sheet (`Gelecektekilerin tümü` vs `Geçmiş tek kayıt`),
/// matching `RecurringManagerDialog` in `dashboard-client.tsx`.
class RecurringManagerSheet extends ConsumerStatefulWidget {
  const RecurringManagerSheet({super.key, required this.subscription});

  final SubscriptionModel subscription;

  @override
  ConsumerState<RecurringManagerSheet> createState() =>
      _RecurringManagerSheetState();
}

class _RecurringManagerSheetState extends ConsumerState<RecurringManagerSheet> {
  String _mode = 'future'; // 'future' | 'single'
  bool _isSaving = false;
  String? _error;

  // Future-rule form state
  late String _futureType;
  late TextEditingController _nameCtrl;
  late TextEditingController _amountCtrl;
  late TextEditingController _merchantCtrl;
  late String _billingCycle;
  late TextEditingController _intervalCtrl;
  late String _unit;
  DateTime? _nextDate;
  String? _futureCategoryId;
  late bool _isActive;

  // Past-single edit state
  String? _selectedPaymentId;
  String _singleType = 'expense';
  final _singleAmountCtrl = TextEditingController();
  final _singleMerchantCtrl = TextEditingController();
  final _singleDescCtrl = TextEditingController();
  String? _singleCategoryId;
  DateTime _singleOccurredAt = DateTime.now();

  @override
  void initState() {
    super.initState();
    final sub = widget.subscription;
    _futureType = sub.type;
    _nameCtrl = TextEditingController(text: sub.name);
    _amountCtrl = TextEditingController(text: amountInput(sub.amount));
    _merchantCtrl = TextEditingController(text: sub.merchant ?? sub.name);
    _billingCycle = sub.billingCycle;
    _intervalCtrl = TextEditingController(text: '${sub.recurrenceInterval}');
    _unit = sub.recurrenceUnit;
    _nextDate = tryParseIsoDateTime(sub.nextBillingDate)?.toLocal();
    _futureCategoryId = sub.categoryId;
    _isActive = sub.isActive;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    _merchantCtrl.dispose();
    _intervalCtrl.dispose();
    _singleAmountCtrl.dispose();
    _singleMerchantCtrl.dispose();
    _singleDescCtrl.dispose();
    super.dispose();
  }

  void _selectPastCandidate(TransactionModel tx) {
    setState(() {
      _selectedPaymentId = tx.id;
      _singleType = tx.type;
      _singleAmountCtrl.text = amountInput(tx.amount);
      _singleMerchantCtrl.text = tx.merchant ?? '';
      _singleDescCtrl.text = tx.description ?? '';
      _singleCategoryId = tx.categoryId;
      _singleOccurredAt =
          tryParseIsoDateTime(tx.occurredAt)?.toLocal() ?? DateTime.now();
      _error = null;
    });
  }

  Future<void> _saveFuture() async {
    final normalized = normalizeAmountInput(_amountCtrl.text);
    if (!isValidAmount(normalized) || amountToKurus(normalized) <= 0) {
      setState(
        () => _error = 'Gelecek kayıt tutarını 1250,50 biçiminde girer misin?',
      );
      return;
    }
    int? customInterval;
    if (_billingCycle == 'custom') {
      customInterval = int.tryParse(_intervalCtrl.text.trim());
      if (customInterval == null || customInterval < 1) {
        setState(
          () => _error =
              'Gelecek kayıtlar için tekrar aralığı 1 veya daha büyük olmalı.',
        );
        return;
      }
    }
    if (_merchantCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Kurum veya satıcı zorunlu.');
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      await ref
          .read(dashboardProvider.notifier)
          .updateSubscription(
            id: widget.subscription.id,
            body: <String, dynamic>{
              'name': _nameCtrl.text.trim(),
              'merchant': _merchantCtrl.text.trim(),
              'amount': normalized,
              'type': _futureType,
              'billing_cycle': _billingCycle,
              'recurrence_interval': _billingCycle == 'custom'
                  ? customInterval
                  : null,
              'recurrence_unit': _billingCycle == 'custom' ? _unit : null,
              'next_billing_date': _nextDate != null
                  ? formatIsoDateOnly(_nextDate!)
                  : null,
              'category_id': _futureCategoryId,
              'is_active': _isActive,
            },
          );
      if (mounted) {
        Navigator.of(context).pop();
        showAppToast(context, 'Tekrarlayan kayıt güncellendi.');
      }
    } on ApiError catch (err) {
      setState(() {
        _isSaving = false;
        _error = err.detail;
      });
    } catch (_) {
      setState(() {
        _isSaving = false;
        _error = 'Gelecek kayıtlar güncellenemedi, tekrar dener misin?';
      });
    }
  }

  Future<void> _saveSingle() async {
    if (_selectedPaymentId == null) {
      setState(() => _error = 'Düzenlemek için bir geçmiş kayıt seç.');
      return;
    }
    final normalized = normalizeAmountInput(_singleAmountCtrl.text);
    if (!isValidAmount(normalized) || amountToKurus(normalized) <= 0) {
      setState(
        () => _error = 'Geçmiş kayıt tutarını 1250,50 biçiminde girer misin?',
      );
      return;
    }
    if (_singleMerchantCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Satıcı veya kaynak zorunlu.');
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      await ref
          .read(dashboardProvider.notifier)
          .updateTransaction(
            id: _selectedPaymentId!,
            amount: normalized,
            type: _singleType,
            categoryId: _singleCategoryId,
            merchant: _singleMerchantCtrl.text,
            description: _singleDescCtrl.text,
            occurredAt: _singleOccurredAt,
          );
      if (mounted) {
        Navigator.of(context).pop();
        showAppToast(context, 'Seçili geçmiş kayıt güncellendi.');
      }
    } on ApiError catch (err) {
      setState(() {
        _isSaving = false;
        _error = err.detail;
      });
    } catch (_) {
      setState(() {
        _isSaving = false;
        _error = 'Geçmiş kayıt güncellenemedi, tekrar dener misin?';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final dash = ref.watch(dashboardProvider);
    final c = context.colors;
    final sub = widget.subscription;

    // Candidate past records (exact match preferred, else same-user same-type fallback)
    final matchedCandidates = subscriptionPaymentHistory(
      dash.transactions,
      sub,
    );
    final hasMatched = matchedCandidates.isNotEmpty;
    final fallbackCandidates = dash.transactions
        .where(
          (tx) =>
              tx.userId == sub.userId &&
              tx.type == sub.type &&
              isPastTransaction(tx),
        )
        .toList();
    final candidates = (hasMatched ? matchedCandidates : fallbackCandidates)
        .take(8)
        .toList();

    final futureCategories = categoriesForType(dash.categories, _futureType);
    final validFutureCat =
        futureCategories.any((cat) => cat.id == _futureCategoryId)
        ? _futureCategoryId
        : null;

    final singleCategories = categoriesForType(dash.categories, _singleType);
    final validSingleCat =
        singleCategories.any((cat) => cat.id == _singleCategoryId)
        ? _singleCategoryId
        : null;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.92,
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
                      'Tekrarlayan kaydı yönet',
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
                'Tek bir geçmiş gelir/gider kaydını düzeltebilir veya gelecekteki tüm yenilemeleri değiştirebilirsin.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              LedgerCard(
                padding: const EdgeInsets.all(12),
                backgroundColor: c.muted.withValues(alpha: 0.4),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            sub.name,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          Text(
                            '${sub.recurrenceLabel} / ${formatTransactionAmount(sub.amount, sub.type)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    StampLabel(
                      text: sub.isActive ? 'Aktif' : 'Pasif',
                      rotate: false,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _ModeTabButton(
                      title: 'Gelecektekilerin tümü',
                      subtitle: 'Düzenli kuralı değiştir',
                      selected: _mode == 'future',
                      onTap: () => setState(() {
                        _mode = 'future';
                        _error = null;
                      }),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ModeTabButton(
                      title: 'Geçmiş tek kayıt',
                      subtitle: 'Seçili işlemi düzelt',
                      selected: _mode == 'single',
                      onTap: () => setState(() {
                        _mode = 'single';
                        _error = null;
                      }),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_error != null) ...<Widget>[
                ErrorCallout(message: _error!),
                const SizedBox(height: 12),
              ],
              if (_mode == 'future') ...<Widget>[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: c.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Bu değişiklik gelecek yenileme planını etkiler; geçmiş işlem kayıtları aynı kalır.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _futureType,
                        decoration: const InputDecoration(labelText: 'Tür'),
                        items: const <DropdownMenuItem<String>>[
                          DropdownMenuItem(
                            value: 'expense',
                            child: Text('Gider'),
                          ),
                          DropdownMenuItem(
                            value: 'income',
                            child: Text('Gelir'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            _futureType = v;
                            if (_futureCategoryId != null &&
                                !hasCategoryForType(
                                  dash.categories,
                                  _futureCategoryId!,
                                  v,
                                )) {
                              _futureCategoryId = null;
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
                        decoration: const InputDecoration(labelText: 'Tutar'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Ad'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _billingCycle,
                        decoration: const InputDecoration(
                          labelText: 'Yenilenme',
                        ),
                        items: const <DropdownMenuItem<String>>[
                          DropdownMenuItem(
                            value: 'weekly',
                            child: Text('Haftalık'),
                          ),
                          DropdownMenuItem(
                            value: 'monthly',
                            child: Text('Aylık'),
                          ),
                          DropdownMenuItem(
                            value: 'yearly',
                            child: Text('Yıllık'),
                          ),
                          DropdownMenuItem(
                            value: 'custom',
                            child: Text('Özel'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            _billingCycle = v;
                            if (v == 'weekly') {
                              _intervalCtrl.text = '1';
                              _unit = 'week';
                            } else if (v == 'monthly') {
                              _intervalCtrl.text = '1';
                              _unit = 'month';
                            } else if (v == 'yearly') {
                              _intervalCtrl.text = '1';
                              _unit = 'year';
                            }
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<bool>(
                        initialValue: _isActive,
                        decoration: const InputDecoration(labelText: 'Durum'),
                        items: const <DropdownMenuItem<bool>>[
                          DropdownMenuItem(value: true, child: Text('Aktif')),
                          DropdownMenuItem(value: false, child: Text('Pasif')),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _isActive = v);
                        },
                      ),
                    ),
                  ],
                ),
                if (_billingCycle == 'custom') ...<Widget>[
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: _intervalCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Tekrar aralığı',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _unit,
                          decoration: const InputDecoration(
                            labelText: 'Aralık birimi',
                          ),
                          items: const <DropdownMenuItem<String>>[
                            DropdownMenuItem(value: 'day', child: Text('Gün')),
                            DropdownMenuItem(
                              value: 'week',
                              child: Text('Hafta'),
                            ),
                            DropdownMenuItem(value: 'month', child: Text('Ay')),
                            DropdownMenuItem(value: 'year', child: Text('Yıl')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _unit = v);
                          },
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _nextDate ?? DateTime.now(),
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                      locale: const Locale('tr', 'TR'),
                    );
                    if (picked != null) setState(() => _nextDate = picked);
                  },
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Sonraki tarih (isteğe bağlı)',
                      suffixIcon: _nextDate != null
                          ? IconButton(
                              icon: const Icon(LucideIcons.x, size: 16),
                              onPressed: () => setState(() => _nextDate = null),
                            )
                          : const Icon(LucideIcons.calendar, size: 18),
                    ),
                    child: Text(
                      _nextDate != null
                          ? formatDateKeyTR(formatIsoDateOnly(_nextDate!))
                          : 'Tarih seç',
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue: validFutureCat,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: <DropdownMenuItem<String?>>[
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Kategori seçme'),
                    ),
                    ...futureCategories.map(
                      (cat) => DropdownMenuItem<String?>(
                        value: cat.id,
                        child: Text(
                          cat.isCustom ? '${cat.name} · özel' : cat.name,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() => _futureCategoryId = v),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _merchantCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Kurum veya satıcı',
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _isSaving ? null : _saveFuture,
                  child: Text(
                    _isSaving
                        ? 'Kaydediliyor...'
                        : 'Gelecekteki tüm kayıtları güncelle',
                  ),
                ),
              ] else ...<Widget>[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: c.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Bu bölüm yalnızca seçtiğin geçmiş işlem kaydını değiştirir; gelecek kayıt planı aynı kalır.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Geçmiş kayıt seç',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          Text(
                            hasMatched
                                ? 'Bu tekrarlayan kayda benzeyen geçmiş işlemler.'
                                : 'Benzer kayıt bulunamadı; aynı profile ait son kayıtlar gösteriliyor.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    StampLabel(
                      text: '${candidates.length} kayıt',
                      rotate: false,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (candidates.isEmpty)
                  LedgerCard(
                    backgroundColor: c.muted.withValues(alpha: 0.35),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Geçmiş kayıt yok',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Önce bu düzenli kayıt için bir işlem eklediğinde burada tek kaydı düzenleyebilirsin.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  )
                else ...<Widget>[
                  for (final tx in candidates) ...<Widget>[
                    LedgerCard(
                      padding: const EdgeInsets.all(11),
                      backgroundColor: _selectedPaymentId == tx.id
                          ? c.primary.withValues(alpha: 0.12)
                          : c.background.withValues(alpha: 0.7),
                      borderColor: _selectedPaymentId == tx.id
                          ? c.primary
                          : c.border,
                      onTap: () => _selectPastCandidate(tx),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  tx.merchant ??
                                      tx.description ??
                                      'İsimsiz işlem',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                Text(
                                  '${formatDateTR(tx.occurredAt)} · ${dash.categoryNameById(tx.categoryId)}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          MoneyText(
                            formatTransactionAmount(tx.amount, tx.type),
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  if (_selectedPaymentId != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: _singleAmountCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Tutar',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String?>(
                            initialValue: validSingleCat,
                            decoration: const InputDecoration(
                              labelText: 'Kategori',
                            ),
                            items: <DropdownMenuItem<String?>>[
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('Kategori seçme'),
                              ),
                              ...singleCategories.map(
                                (cat) => DropdownMenuItem<String?>(
                                  value: cat.id,
                                  child: Text(cat.name),
                                ),
                              ),
                            ],
                            onChanged: (v) =>
                                setState(() => _singleCategoryId = v),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _singleMerchantCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Satıcı veya kaynak',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _singleDescCtrl,
                      decoration: const InputDecoration(labelText: 'Not'),
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: _isSaving ? null : _saveSingle,
                      child: Text(
                        _isSaving
                            ? 'Kaydediliyor...'
                            : 'Seçili geçmiş kaydı güncelle',
                      ),
                    ),
                  ],
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  const _ModeTabButton({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? c.primary : c.muted.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? c.primary : c.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: selected ? c.primaryForeground : c.foreground,
              ),
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: 11,
                color: selected
                    ? c.primaryForeground.withValues(alpha: 0.8)
                    : c.mutedForeground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
