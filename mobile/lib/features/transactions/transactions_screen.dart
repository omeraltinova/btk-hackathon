import 'dart:math' as math;

import 'package:cuzdan_kocu/core/network/api_error.dart';
import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/category_groups.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/utils/money_input.dart';
import 'package:cuzdan_kocu/core/widgets/app_toast.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/features/dashboard/widgets/dashboard_subtabs.dart';
import 'package:cuzdan_kocu/features/transactions/widgets/receipt_scanner_panel.dart';
import 'package:cuzdan_kocu/features/transactions/widgets/recurring_manager_sheet.dart';
import 'package:cuzdan_kocu/features/transactions/widgets/transaction_edit_sheet.dart';
import 'package:cuzdan_kocu/models/finance_models.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:cuzdan_kocu/state/dashboard_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key, this.initialMode});

  final String? initialMode;

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  late String _entryMode; // 'one_time' | 'recurring' | 'receipt'

  @override
  void initState() {
    super.initState();
    _entryMode = _resolveMode(widget.initialMode);
  }

  @override
  void didUpdateWidget(covariant TransactionsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialMode != widget.initialMode &&
        widget.initialMode != null) {
      setState(() => _entryMode = _resolveMode(widget.initialMode));
    }
  }

  String _resolveMode(String? raw) {
    if (raw == 'receipt' || raw == 'fis') return 'receipt';
    if (raw == 'recurring' || raw == 'tekrarlayan') return 'recurring';
    return 'one_time';
  }

  // One-time form
  String _txType = 'expense';
  final _txAmountCtrl = TextEditingController();
  final _txCategoryCtrl = TextEditingController();
  final _txMerchantCtrl = TextEditingController();
  final _txDescCtrl = TextEditingController();
  DateTime _txOccurredAt = DateTime.now();

  // Recurring form
  String _subType = 'expense';
  final _subNameCtrl = TextEditingController();
  final _subAmountCtrl = TextEditingController();
  String _subCycle = 'monthly';
  final _subIntervalCtrl = TextEditingController(text: '1');
  String _subUnit = 'month';
  DateTime? _subNextDate;
  final _subCategoryCtrl = TextEditingController();
  final _subMerchantCtrl = TextEditingController();

  bool _isSaving = false;
  String? _updatingSubId;
  String? _formError;

  @override
  void dispose() {
    _txAmountCtrl.dispose();
    _txCategoryCtrl.dispose();
    _txMerchantCtrl.dispose();
    _txDescCtrl.dispose();
    _subNameCtrl.dispose();
    _subAmountCtrl.dispose();
    _subIntervalCtrl.dispose();
    _subCategoryCtrl.dispose();
    _subMerchantCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitOneTime() async {
    final normalized = normalizeAmountInput(_txAmountCtrl.text);
    if (!isValidAmount(normalized) || amountToKurus(normalized) <= 0) {
      setState(() => _formError = 'Tutarı 1250,50 biçiminde girer misin?');
      return;
    }
    if (_txMerchantCtrl.text.trim().isEmpty) {
      setState(() => _formError = 'Satıcı veya kaynak zorunlu.');
      return;
    }

    setState(() {
      _isSaving = true;
      _formError = null;
    });

    try {
      final notifier = ref.read(dashboardProvider.notifier);
      final categoryId = await notifier.resolveOrCreateCategory(
        rawInput: _txCategoryCtrl.text,
        type: _txType,
      );
      await notifier.createTransaction(
        amount: normalized,
        type: _txType,
        categoryId: categoryId,
        merchant: _txMerchantCtrl.text,
        description: _txDescCtrl.text,
        occurredAt: _txOccurredAt,
      );
      setState(() {
        _isSaving = false;
        _txAmountCtrl.clear();
        _txCategoryCtrl.clear();
        _txMerchantCtrl.clear();
        _txDescCtrl.clear();
        _txOccurredAt = DateTime.now();
      });
      if (mounted) showAppToast(context, 'İşlem kaydedildi.');
    } on ApiError catch (err) {
      setState(() {
        _isSaving = false;
        _formError = err.detail;
      });
    } catch (_) {
      setState(() {
        _isSaving = false;
        _formError = 'İşlem kaydedilemedi, tekrar dener misin?';
      });
    }
  }

  Future<void> _submitRecurring() async {
    if (_subNameCtrl.text.trim().length < 2) {
      setState(() => _formError = 'Kayıt adını en az 2 karakter yazar mısın?');
      return;
    }
    final normalized = normalizeAmountInput(_subAmountCtrl.text);
    if (!isValidAmount(normalized) || amountToKurus(normalized) <= 0) {
      setState(
        () => _formError =
            'Tekrarlayan kayıt tutarını 1250,50 biçiminde girer misin?',
      );
      return;
    }
    int? customInterval;
    if (_subCycle == 'custom') {
      customInterval = int.tryParse(_subIntervalCtrl.text.trim());
      if (customInterval == null || customInterval < 1) {
        setState(
          () => _formError = 'Özel tekrar aralığını 1 veya daha büyük bir sayı olarak girer misin?',
        );
        return;
      }
    }
    if (_subMerchantCtrl.text.trim().isEmpty) {
      setState(() => _formError = 'Kurum veya satıcı zorunlu.');
      return;
    }

    setState(() {
      _isSaving = true;
      _formError = null;
    });

    try {
      final notifier = ref.read(dashboardProvider.notifier);
      final categoryId = await notifier.resolveOrCreateCategory(
        rawInput: _subCategoryCtrl.text,
        type: _subType,
      );
      await notifier.createSubscription(
        name: _subNameCtrl.text,
        merchant: _subMerchantCtrl.text,
        amount: normalized,
        type: _subType,
        billingCycle: _subCycle,
        recurrenceInterval: customInterval,
        recurrenceUnit: _subCycle == 'custom' ? _subUnit : null,
        nextBillingDate: _subNextDate != null
            ? formatIsoDateOnly(_subNextDate!)
            : null,
        categoryId: categoryId,
      );
      setState(() {
        _isSaving = false;
        _subNameCtrl.clear();
        _subAmountCtrl.clear();
        _subCycle = 'monthly';
        _subIntervalCtrl.text = '1';
        _subUnit = 'month';
        _subNextDate = null;
        _subCategoryCtrl.clear();
        _subMerchantCtrl.clear();
      });
      if (mounted) showAppToast(context, 'Tekrarlayan kayıt eklendi.');
    } on ApiError catch (err) {
      setState(() {
        _isSaving = false;
        _formError = err.detail;
      });
    } catch (_) {
      setState(() {
        _isSaving = false;
        _formError = 'Tekrarlayan kayıt kaydedilemedi, tekrar dener misin?';
      });
    }
  }

  Future<void> _openFullTransactionsModal(DashboardState dash) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final c = ctx.colors;
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.88,
          ),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Tüm işlemler',
                            style: Theme.of(ctx).textTheme.headlineSmall,
                          ),
                          Text(
                            'Bu profilde görünen ${dash.transactions.length} işlem kaydı.',
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(LucideIcons.x),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: Consumer(
                  builder: (_, modalRef, _) {
                    final liveDash = modalRef.watch(dashboardProvider);
                    return ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: liveDash.transactions.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, index) {
                        final tx = liveDash.transactions[index];
                        return _TransactionItemTile(
                          tx: tx,
                          categoryName: liveDash.categoryNameById(
                            tx.categoryId,
                          ),
                          onEdit: () => _openEditTransaction(tx, liveDash),
                          onDelete: () => _deleteTransaction(tx.id),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openFullSubscriptionsModal(DashboardState dash) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final c = ctx.colors;
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.88,
          ),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Tüm tekrarlayan kayıtlar',
                            style: Theme.of(ctx).textTheme.headlineSmall,
                          ),
                          Text(
                            'Bu profilde görünen ${dash.subscriptions.length} tekrarlayan kayıt.',
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(LucideIcons.x),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: Consumer(
                  builder: (_, modalRef, _) {
                    final liveDash = modalRef.watch(dashboardProvider);
                    return ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: liveDash.subscriptions.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, index) {
                        final sub = liveDash.subscriptions[index];
                        return _SubscriptionItemTile(
                          sub: sub,
                          categoryName: liveDash.categoryNameById(
                            sub.categoryId,
                          ),
                          busy: _updatingSubId == sub.id,
                          onManage: () => _openManageSubscription(sub),
                          onToggleActive: () => _toggleSubscriptionActive(sub),
                          onDelete: () => _deleteSubscription(sub.id),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openEditTransaction(
    TransactionModel tx,
    DashboardState dash,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          TransactionEditSheet(transaction: tx, categories: dash.categories),
    );
  }

  Future<void> _deleteTransaction(String id) async {
    try {
      await ref.read(dashboardProvider.notifier).deleteTransaction(id);
      if (mounted) showAppToast(context, 'İşlem silindi.');
    } on ApiError catch (err) {
      if (mounted) showAppToast(context, err.detail, isError: true);
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          'İşlem silinemedi, tekrar dener misin?',
          isError: true,
        );
      }
    }
  }

  Future<void> _openManageSubscription(SubscriptionModel sub) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RecurringManagerSheet(subscription: sub),
    );
  }

  Future<void> _toggleSubscriptionActive(SubscriptionModel sub) async {
    setState(() => _updatingSubId = sub.id);
    try {
      await ref
          .read(dashboardProvider.notifier)
          .updateSubscription(
            id: sub.id,
            body: <String, dynamic>{'is_active': !sub.isActive},
          );
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          'Durum güncellenemedi, tekrar dener misin?',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _updatingSubId = null);
    }
  }

  Future<void> _deleteSubscription(String id) async {
    setState(() => _updatingSubId = id);
    try {
      await ref.read(dashboardProvider.notifier).deleteSubscription(id);
      if (mounted) showAppToast(context, 'Tekrarlayan kayıt silindi.');
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          'Tekrarlayan kayıt silinemedi, tekrar dener misin?',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _updatingSubId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dash = ref.watch(dashboardProvider);
    final isKid = ref.watch(isKidModeProvider);
    final c = context.colors;

    // In Kid mode, never stay on 'recurring'.
    final effectiveMode = (isKid && _entryMode == 'recurring')
        ? 'one_time'
        : _entryMode;

    final txPreview = dash.transactions.take(5).toList();
    final txHidden = math.max(0, dash.transactions.length - txPreview.length);
    final subPreview = dash.subscriptions.take(4).toList();
    final subHidden = math.max(
      0,
      dash.subscriptions.length - subPreview.length,
    );
    final activeSubs = dash.subscriptions.where((s) => s.isActive).toList();

    return RefreshIndicator(
      onRefresh: () => ref.read(dashboardProvider.notifier).load(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: <Widget>[
          const DashboardSubtabs(activeRoute: '/transactions'),
          const SizedBox(height: 14),
          if (dash.error != null) ...<Widget>[
            ErrorCallout(message: dash.error!),
            const SizedBox(height: 12),
          ],
          // Entry Ledger Sheet
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  isKid ? 'YENİ HAREKET' : 'KAYIT GİRİŞİ',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  isKid ? 'Bir şey ekleyelim mi?' : 'Yeni kayıt ekle',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  isKid
                      ? 'Aldığın harçlığı, yaptığın alışverişi veya fişini bu sayfadan ekleyebilirsin.'
                      : 'Tek seferlik gelir/gider, tekrarlayan kayıt ve fiş tarama aynı ekrandan eklenir.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                // Mode switcher (Kid gets 2-tab Hareket | Fiş tara; Adult gets 3-tab)
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: c.card.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    children: <Widget>[
                      _EntryModePill(
                        icon: LucideIcons.receiptText,
                        label: isKid ? 'Hareket' : 'Tek seferlik',
                        active: effectiveMode == 'one_time',
                        onTap: () => setState(() {
                          _entryMode = 'one_time';
                          _formError = null;
                        }),
                      ),
                      if (!isKid)
                        _EntryModePill(
                          icon: LucideIcons.repeat2,
                          label: 'Tekrarlayan',
                          active: effectiveMode == 'recurring',
                          onTap: () => setState(() {
                            _entryMode = 'recurring';
                            _formError = null;
                          }),
                        ),
                      _EntryModePill(
                        icon: LucideIcons.imagePlus,
                        label: 'Fiş tara',
                        active: effectiveMode == 'receipt',
                        onTap: () => setState(() {
                          _entryMode = 'receipt';
                          _formError = null;
                        }),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (_formError != null) ...<Widget>[
                  ErrorCallout(message: _formError!),
                  const SizedBox(height: 12),
                ],
                if (effectiveMode == 'one_time')
                  _buildOneTimeForm(dash, isKid)
                else if (effectiveMode == 'recurring')
                  _buildRecurringForm(dash)
                else
                  const ReceiptScannerPanel(),
              ],
            ),
          ),
          if (!isKid) ...<Widget>[
            const SizedBox(height: 16),
            _RecurringMonthlyNetCard(
              dash: dash,
              activeSubs: activeSubs,
              onShowAll: () => _openFullSubscriptionsModal(dash),
            ),
          ],
          const SizedBox(height: 16),
          // Recent Transactions
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'VERİTABANI KAYITLARI',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    Text(
                      isKid ? 'Son hareketlerim' : 'Son işlemler',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ],
                ),
              ),
              if (txHidden > 0)
                OutlinedButton(
                  onPressed: () => _openFullTransactionsModal(dash),
                  child: Text('Tümünü gör (+$txHidden)'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (dash.isLoading && dash.transactions.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (dash.transactions.isEmpty)
            LedgerCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        LucideIcons.calendarDays,
                        size: 18,
                        color: c.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Henüz işlem yok',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'İlk gerçek gelir veya giderini eklediğinde bu bölüm veritabanından dolacak.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            )
          else ...<Widget>[
            for (final tx in txPreview) ...<Widget>[
              _TransactionItemTile(
                tx: tx,
                categoryName: dash.categoryNameById(tx.categoryId),
                onEdit: () => _openEditTransaction(tx, dash),
                onDelete: () => _deleteTransaction(tx.id),
              ),
              const SizedBox(height: 8),
            ],
            if (txHidden > 0)
              OutlinedButton(
                onPressed: () => _openFullTransactionsModal(dash),
                child: Text('Tüm işlemleri menüde gör (+$txHidden)'),
              ),
          ],
          if (!isKid) ...<Widget>[
            const SizedBox(height: 18),
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'YENİLENEN KAYITLAR',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      Text(
                        'Tekrarlayan kayıtlar',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ],
                  ),
                ),
                if (subHidden > 0)
                  OutlinedButton(
                    onPressed: () => _openFullSubscriptionsModal(dash),
                    child: Text('Tümünü gör (+$subHidden)'),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (dash.subscriptions.isEmpty)
              LedgerCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(LucideIcons.repeat2, size: 18, color: c.primary),
                        const SizedBox(width: 8),
                        Text(
                          'Tekrarlayan kayıt yok',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Maaş, kira geliri, abonelik veya fatura eklediğinde tekil tutarlar ve aylık toplam burada görünür.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              )
            else ...<Widget>[
              for (final sub in subPreview) ...<Widget>[
                _SubscriptionItemTile(
                  sub: sub,
                  categoryName: dash.categoryNameById(sub.categoryId),
                  busy: _updatingSubId == sub.id,
                  onManage: () => _openManageSubscription(sub),
                  onToggleActive: () => _toggleSubscriptionActive(sub),
                  onDelete: () => _deleteSubscription(sub.id),
                ),
                const SizedBox(height: 8),
              ],
              if (subHidden > 0)
                OutlinedButton(
                  onPressed: () => _openFullSubscriptionsModal(dash),
                  child: Text('Tüm tekrarlayanları menüde gör (+$subHidden)'),
                ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildOneTimeForm(DashboardState dash, bool isKid) {
    final matchingCats = categoriesForType(dash.categories, _txType);
    final isExpense = _txType == 'expense';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _txType,
                decoration: const InputDecoration(labelText: 'Tür'),
                items: <DropdownMenuItem<String>>[
                  DropdownMenuItem(
                    value: 'expense',
                    child: Text(isKid ? 'Harcadım' : 'Gider'),
                  ),
                  DropdownMenuItem(
                    value: 'income',
                    child: Text(isKid ? 'Aldım' : 'Gelir'),
                  ),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    _txType = v;
                    final currentName = turkishLower(
                      _txCategoryCtrl.text.trim(),
                    );
                    if (currentName.isNotEmpty &&
                        !categoriesForType(
                          dash.categories,
                          v,
                        ).any((cat) => turkishLower(cat.name) == currentName)) {
                      _txCategoryCtrl.clear();
                    }
                  });
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _txAmountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Tutar',
                  hintText: 'Tutar gir',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _AutocompleteField(
          controller: _txCategoryCtrl,
          options: matchingCats.map((e) => e.name).toList(),
          labelText: isExpense ? 'Gider kategorisi / zarf' : 'Gelir kategorisi',
          hintText: isExpense
              ? 'Zarf kategorisi seç veya yeni yaz'
              : 'Gelir kategorisi seç veya yeni yaz',
          helperText: isExpense
              ? 'Aynı kategoride açık zarf varsa bu gider otomatik o zarfın harcanan tutarına eklenir.'
              : 'Gelir zarfa eklenmez; zarflar sadece gider limitlerini takip eder.',
        ),
        const SizedBox(height: 10),
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            final d = await showDatePicker(
              context: context,
              initialDate: _txOccurredAt,
              firstDate: DateTime(2015),
              lastDate: DateTime(2035),
              locale: const Locale('tr', 'TR'),
            );
            if (d == null || !mounted) return;
            final t = await showTimePicker(
              context: context,
              initialTime: TimeOfDay.fromDateTime(_txOccurredAt),
            );
            setState(() {
              _txOccurredAt = DateTime(
                d.year,
                d.month,
                d.day,
                t?.hour ?? _txOccurredAt.hour,
                t?.minute ?? _txOccurredAt.minute,
              );
            });
          },
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Tarih ve saat',
              suffixIcon: Icon(LucideIcons.calendar, size: 18),
            ),
            child: Text(formatLocalDateTimeTR(_txOccurredAt)),
          ),
        ),
        const SizedBox(height: 10),
        _AutocompleteField(
          controller: _txMerchantCtrl,
          options: dash.merchantSuggestions,
          labelText: 'Satıcı veya kaynak',
          hintText: 'Örn. Migros, maaş, kira',
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _txDescCtrl,
          decoration: const InputDecoration(
            labelText: 'Not',
            hintText: 'Kısa açıklama',
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _isSaving ? null : _submitOneTime,
          icon: const Icon(LucideIcons.plus, size: 17),
          label: Text(
            _isSaving ? 'Kaydediliyor...' : 'Tek seferlik kaydı ekle',
          ),
        ),
      ],
    );
  }

  Widget _buildRecurringForm(DashboardState dash) {
    final matchingCats = categoriesForType(dash.categories, _subType);
    final isExpense = _subType == 'expense';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _subType,
                decoration: const InputDecoration(labelText: 'Tür'),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem(value: 'expense', child: Text('Gider')),
                  DropdownMenuItem(value: 'income', child: Text('Gelir')),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    _subType = v;
                    _subCategoryCtrl.clear();
                  });
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _subAmountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Tutar',
                  hintText: 'Tutar gir',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _subNameCtrl,
          decoration: InputDecoration(
            labelText: 'Ad',
            hintText: isExpense ? 'Ödeme adı' : 'Maaş, kira geliri',
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _subCycle,
                decoration: const InputDecoration(labelText: 'Yenilenme'),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem(value: 'weekly', child: Text('Haftalık')),
                  DropdownMenuItem(value: 'monthly', child: Text('Aylık')),
                  DropdownMenuItem(value: 'yearly', child: Text('Yıllık')),
                  DropdownMenuItem(value: 'custom', child: Text('Özel')),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    _subCycle = v;
                    if (v == 'weekly') {
                      _subIntervalCtrl.text = '1';
                      _subUnit = 'week';
                    } else if (v == 'monthly') {
                      _subIntervalCtrl.text = '1';
                      _subUnit = 'month';
                    } else if (v == 'yearly') {
                      _subIntervalCtrl.text = '1';
                      _subUnit = 'year';
                    }
                  });
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _subNextDate ?? DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                    locale: const Locale('tr', 'TR'),
                  );
                  if (picked != null) setState(() => _subNextDate = picked);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Sonraki tarih',
                    suffixIcon: Icon(LucideIcons.calendar, size: 17),
                  ),
                  child: Text(
                    _subNextDate != null
                        ? formatDateKeyTR(formatIsoDateOnly(_subNextDate!))
                        : 'Seç (ops.)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (_subCycle == 'custom') ...<Widget>[
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _subIntervalCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Tekrar aralığı',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _subUnit,
                  decoration: const InputDecoration(labelText: 'Aralık birimi'),
                  items: const <DropdownMenuItem<String>>[
                    DropdownMenuItem(value: 'day', child: Text('Gün')),
                    DropdownMenuItem(value: 'week', child: Text('Hafta')),
                    DropdownMenuItem(value: 'month', child: Text('Ay')),
                    DropdownMenuItem(value: 'year', child: Text('Yıl')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _subUnit = v);
                  },
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        _AutocompleteField(
          controller: _subCategoryCtrl,
          options: matchingCats.map((e) => e.name).toList(),
          labelText: isExpense ? 'Gider kategorisi / zarf' : 'Gelir kategorisi',
          hintText: isExpense
              ? 'Zarf kategorisi seç veya yeni yaz'
              : 'Gelir kategorisi seç veya yeni yaz',
          helperText: isExpense
              ? 'Aynı kategoride açık zarf varsa gerçekleşen gider otomatik o zarfı doldurur.'
              : 'Gelir zarfa eklenmez; zarflar sadece gerçekleşen giderleri takip eder.',
        ),
        const SizedBox(height: 10),
        _AutocompleteField(
          controller: _subMerchantCtrl,
          options: dash.merchantSuggestions,
          labelText: 'Kurum veya satıcı',
          hintText: 'Örn. Netflix, maaş kurumu',
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _isSaving ? null : _submitRecurring,
          icon: const Icon(LucideIcons.plus, size: 17),
          label: Text(_isSaving ? 'Kaydediliyor...' : 'Tekrarlayan kaydı ekle'),
        ),
      ],
    );
  }
}

class _EntryModePill extends StatelessWidget {
  const _EntryModePill({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          decoration: BoxDecoration(
            color: active ? c.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                icon,
                size: 14,
                color: active ? c.primaryForeground : c.mutedForeground,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontSize: 12,
                    color: active ? c.primaryForeground : c.foreground,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AutocompleteField extends StatelessWidget {
  const _AutocompleteField({
    required this.controller,
    required this.options,
    required this.labelText,
    required this.hintText,
    this.helperText,
  });

  final TextEditingController controller;
  final List<String> options;
  final String labelText;
  final String hintText;
  final String? helperText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        TextField(
          controller: controller,
          decoration: InputDecoration(
            labelText: labelText,
            hintText: hintText,
            helperText: helperText,
            helperMaxLines: 2,
          ),
        ),
        if (options.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          SizedBox(
            height: 32,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: math.min(options.length, 10),
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (ctx, i) {
                final opt = options[i];
                return ActionChip(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  label: Text(opt, style: const TextStyle(fontSize: 12)),
                  onPressed: () => controller.text = opt,
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _RecurringMonthlyNetCard extends StatelessWidget {
  const _RecurringMonthlyNetCard({
    required this.dash,
    required this.activeSubs,
    required this.onShowAll,
  });

  final DashboardState dash;
  final List<SubscriptionModel> activeSubs;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final preview = activeSubs.take(4).toList();
    final hidden = math.max(0, activeSubs.length - preview.length);
    final maxMonthly = activeSubs.fold<int>(
      1,
      (m, s) => math.max(m, amountToKurus(s.monthlyEquivalent)),
    );

    return ReceiptTapeCard(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'TEKRARLAYAN AYLIK NET',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const SizedBox(height: 4),
                    MoneyText(
                      formatKurus(dash.recurringMonthlyNetTotal),
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w900),
                    ),
                    Text(
                      'Gelir ${formatKurus(dash.recurringMonthlyIncomeTotal)} / gider ${formatKurus(dash.recurringMonthlyExpenseTotal)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const StampLabel(text: 'Toplam', rotate: false),
            ],
          ),
          const SizedBox(height: 14),
          if (preview.isEmpty)
            Text(
              'Aktif düzenli gelir veya ödeme eklediğinde aylık etkileri çubuk grafik olarak görünecek.',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else ...<Widget>[
            for (final sub in preview) ...<Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '${sub.name} · ${sub.type == 'income' ? 'Gelir' : 'Gider'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: c.foreground,
                      ),
                    ),
                  ),
                  MoneyText(
                    formatTransactionAmount(sub.monthlyEquivalent, sub.type),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: c.foreground,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: (amountToKurus(sub.monthlyEquivalent) / maxMonthly)
                      .clamp(0.05, 1.0),
                  minHeight: 7,
                  backgroundColor: c.muted,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    sub.type == 'income' ? c.primary : c.accent,
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            if (hidden > 0)
              OutlinedButton(
                onPressed: onShowAll,
                child: Text('Tüm etkileri menüde gör (+$hidden)'),
              ),
          ],
        ],
      ),
    );
  }
}

class _TransactionItemTile extends StatelessWidget {
  const _TransactionItemTile({
    required this.tx,
    required this.categoryName,
    required this.onEdit,
    required this.onDelete,
  });

  final TransactionModel tx;
  final String categoryName;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final title = (tx.merchant?.trim().isNotEmpty ?? false)
        ? tx.merchant!.trim()
        : (tx.description?.trim().isNotEmpty ?? false)
        ? tx.description!.trim()
        : 'İsimsiz işlem';
    final hasExtraDesc =
        tx.description != null &&
        tx.description!.trim().isNotEmpty &&
        tx.description!.trim() != tx.merchant?.trim();

    return ReceiptTapeCard(
      serrated: false,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  '${tx.type == 'income' ? 'Gelir' : 'Gider'} / $categoryName / ${formatDateTR(tx.occurredAt)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (hasExtraDesc)
                  Text(
                    tx.description!.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(fontSize: 11.5),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              MoneyText(
                formatTransactionAmount(tx.amount, tx.type),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: tx.type == 'income' ? c.primary : c.foreground,
                ),
              ),
              Text(
                tx.source == 'manual' ? 'MANUEL' : 'OTOMATİK',
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(fontSize: 9.5),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  IconButton(
                    tooltip: 'İşlemi düzenle',
                    visualDensity: VisualDensity.compact,
                    onPressed: onEdit,
                    icon: const Icon(LucideIcons.pencil, size: 16),
                  ),
                  IconButton(
                    tooltip: 'İşlemi sil',
                    visualDensity: VisualDensity.compact,
                    onPressed: onDelete,
                    icon: Icon(
                      LucideIcons.trash2,
                      size: 16,
                      color: c.destructive,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SubscriptionItemTile extends StatelessWidget {
  const _SubscriptionItemTile({
    required this.sub,
    required this.categoryName,
    required this.busy,
    required this.onManage,
    required this.onToggleActive,
    required this.onDelete,
  });

  final SubscriptionModel sub;
  final String categoryName;
  final bool busy;
  final VoidCallback onManage;
  final VoidCallback onToggleActive;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ReceiptTapeCard(
      serrated: false,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      sub.name,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${sub.type == 'income' ? 'Gelir' : 'Gider'} / ${sub.recurrenceLabel} / $categoryName${sub.nextBillingDate != null ? ' / ${formatDateTR(sub.nextBillingDate!)}' : ''}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (sub.merchant != null && sub.merchant!.isNotEmpty)
                      Text(
                        sub.merchant!,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(fontSize: 11.5),
                      ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  MoneyText(
                    formatTransactionAmount(sub.amount, sub.type),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: sub.type == 'income' ? c.primary : c.foreground,
                    ),
                  ),
                  Text(
                    'Aylık etki ${formatTransactionAmount(sub.monthlyEquivalent, sub.type)}',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: busy ? null : onManage,
                icon: const Icon(LucideIcons.pencil, size: 13),
                label: const Text('Yönet'),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: busy ? null : onToggleActive,
                child: Text(sub.isActive ? 'Pasifleştir' : 'Aktifleştir'),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: c.destructive,
                  minimumSize: const Size(0, 34),
                ),
                onPressed: busy ? null : onDelete,
                icon: const Icon(LucideIcons.trash2, size: 14),
                label: const Text('Sil'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
