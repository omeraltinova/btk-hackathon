import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/core/widgets/stamp_label.dart';
import 'package:cuzdan_kocu/features/transactions/application/transaction_rules.dart';
import 'package:cuzdan_kocu/features/transactions/application/transactions_controller.dart';
import 'package:cuzdan_kocu/features/transactions/data/transactions_repository.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/recurring_payment_form.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_form_parts.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_format.dart';

/// Manage sheet for one recurring rule (`Yönet` on the web). Resolves true when
/// the rule itself or one past payment was saved.
Future<bool?> showRecurringManageSheet(BuildContext context, {required Subscription subscription}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: true,
    builder: (_) => _RecurringManageSheet(subscription: subscription),
  );
}

enum _ManageMode { future, single }

class _RecurringManageSheet extends StatefulWidget {
  const _RecurringManageSheet({required this.subscription});

  final Subscription subscription;

  @override
  State<_RecurringManageSheet> createState() => _RecurringManageSheetState();
}

class _RecurringManageSheetState extends State<_RecurringManageSheet> {
  _ManageMode _mode = _ManageMode.future;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final subscription = widget.subscription;
    final cycle = subscription.recurrenceLabel.isNotEmpty
        ? subscription.recurrenceLabel
        : billingCycleLabels[subscription.billingCycle] ?? subscription.billingCycle;
    final amount = Money.fromApi(subscription.amount);

    return TransactionSheetFrame(
      title: 'Tekrarlayan kaydı yönet',
      description: 'Tek bir geçmiş gelir/gider kaydını düzeltebilir veya gelecekteki tüm yenilemeleri değiştirebilirsin.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ReceiptTape(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(subscription.name, style: textTheme.headlineSmall),
                      const SizedBox(height: 4),
                      Text(
                        '$cycle / ${Money.formatKurus(subscription.isIncome ? amount : -amount)}',
                        style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                StampLabel(subscription.isActive ? 'AKTİF' : 'PASİF', tilt: false),
              ],
            ),
          ),
          const SizedBox(height: 14),
          DecoratedBox(
            decoration: BoxDecoration(
              color: palette.background.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(palette.radius + 6),
              border: Border.all(color: palette.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: _ModeButton(
                      title: 'Gelecektekilerin tümü',
                      helper: 'Düzenli kayıt kuralını değiştir',
                      selected: _mode == _ManageMode.future,
                      onTap: () => setState(() => _mode = _ManageMode.future),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _ModeButton(
                      title: 'Geçmiş tek kayıt',
                      helper: 'Seçili işlem kaydını düzelt',
                      selected: _mode == _ManageMode.single,
                      onTap: () => setState(() => _mode = _ManageMode.single),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (_mode == _ManageMode.future)
            _RecurringFutureForm(subscription: subscription)
          else
            RecurringPaymentForm(subscription: subscription),
        ],
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.title,
    required this.helper,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String helper;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final foreground = selected ? palette.primaryForeground : palette.mutedForeground;
    return Material(
      color: selected ? palette.primary : Colors.transparent,
      borderRadius: BorderRadius.circular(palette.radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(palette.radius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: textTheme.titleSmall?.copyWith(
                  color: selected ? palette.primaryForeground : palette.foreground,
                ),
              ),
              const SizedBox(height: 2),
              Text(helper, style: textTheme.bodySmall?.copyWith(color: foreground)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Changes the rule for future renewals. Past transactions stay as they are.
class _RecurringFutureForm extends ConsumerStatefulWidget {
  const _RecurringFutureForm({required this.subscription});

  final Subscription subscription;

  @override
  ConsumerState<_RecurringFutureForm> createState() => _RecurringFutureFormState();
}

class _RecurringFutureFormState extends ConsumerState<_RecurringFutureForm> {
  late String _type;
  late String _cycle;
  late String _unit;
  late bool _isActive;
  late String? _categoryId;
  late DateTime? _nextBillingDate;
  late final TextEditingController _name;
  late final TextEditingController _amount;
  late final TextEditingController _interval;
  late final TextEditingController _merchant;
  String? _error;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final subscription = widget.subscription;
    _type = subscription.type;
    _cycle = subscription.billingCycle;
    _unit = subscription.recurrenceUnit;
    _isActive = subscription.isActive;
    _categoryId = subscription.categoryId;
    _nextBillingDate = wallDateFromApi(subscription.nextBillingDate);
    _name = TextEditingController(text: subscription.name);
    _amount = TextEditingController(text: amountInputText(subscription.amount));
    _interval = TextEditingController(text: subscription.recurrenceInterval.toString());
    _merchant = TextEditingController(text: subscription.merchant ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _interval.dispose();
    _merchant.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final categories =
        visibleSnapshot(ref.watch(transactionsControllerProvider))?.categories ??
        const <Category>[];
    final menu = categoryMenuItems(categories: categories, type: _type, selectedId: _categoryId);
    final isCustom = _cycle == 'custom';
    final nextDate = _nextBillingDate;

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
              'Bu değişiklik gelecek yenileme planını etkiler; geçmiş işlem kayıtları aynı kalır.',
              style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
            ),
          ),
        ),
        const SizedBox(height: 14),
        LabeledField(
          label: 'Tür',
          child: TransactionTypeToggle(value: _type, onChanged: _changeType),
        ),
        const SizedBox(height: 14),
        LabeledField(
          label: 'Ad',
          child: TextField(controller: _name),
        ),
        const SizedBox(height: 14),
        LabeledField(
          label: 'Tutar',
          child: TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
            child: TextField(controller: _interval, keyboardType: TextInputType.number),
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
          label: 'Kategori',
          child: SelectField<String?>(
            value: menu.value,
            items: menu.items,
            onChanged: (value) => setState(() => _categoryId = value),
          ),
        ),
        const SizedBox(height: 14),
        LabeledField(
          label: 'Durum',
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: palette.primary,
                selectedForegroundColor: palette.primaryForeground,
                minimumSize: const Size(0, 46),
              ),
              segments: const <ButtonSegment<bool>>[
                ButtonSegment<bool>(value: true, label: Text('Aktif')),
                ButtonSegment<bool>(value: false, label: Text('Pasif')),
              ],
              selected: <bool>{_isActive},
              onSelectionChanged: (selection) => setState(() => _isActive = selection.first),
            ),
          ),
        ),
        const SizedBox(height: 14),
        LabeledField(
          label: 'Kurum veya satıcı',
          child: TextField(
            controller: _merchant,
            decoration: const InputDecoration(hintText: 'Örn. Netflix, maaş kurumu'),
          ),
        ),
        if (_error case final message?) ...<Widget>[
          const SizedBox(height: 14),
          FormErrorNote(message: message),
        ],
        const SizedBox(height: 18),
        FilledButton(
          onPressed: _isSaving ? null : _save,
          child: Text(_isSaving ? 'Kaydediliyor...' : 'Gelecekteki tüm kayıtları güncelle'),
        ),
      ],
    );
  }

  void _fail(String message) => setState(() => _error = message);

  List<Category> _currentCategories() =>
      ref.read(transactionsControllerProvider.notifier).visibleCategories;

  void _changeType(String nextType) {
    setState(() {
      _type = nextType;
      if (!hasCategoryForType(_currentCategories(), _categoryId, nextType)) _categoryId = null;
    });
  }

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

  Future<void> _save() async {
    final name = _name.text.trim();
    final kurus = parseAmountKurus(_amount.text);
    final isCustom = _cycle == 'custom';
    final interval = int.tryParse(_interval.text.trim());
    final merchant = _merchant.text.trim();
    final nextDate = _nextBillingDate;
    if (name.length < 2) {
      _fail('Tekrarlayan kayıt adı en az iki karakter olmalı.');
      return;
    }
    if (kurus == null) {
      _fail('Gelecek kayıt tutarını 1250,50 biçiminde girer misin?');
      return;
    }
    if (isCustom && (interval == null || interval < 1)) {
      _fail('Gelecek kayıtlar için tekrar aralığı 1 veya daha büyük olmalı.');
      return;
    }
    if (merchant.isEmpty) {
      _fail('Kurum veya satıcı zorunlu.');
      return;
    }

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
          .updateSubscription(
            widget.subscription.id,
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
              isActive: _isActive,
            ),
          );
      if (mounted) Navigator.of(context).pop(true);
    } on Exception catch (error) {
      if (mounted) {
        _fail(transactionErrorText(error, 'Gelecek kayıtlar güncellenemedi, tekrar dener misin?'));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
