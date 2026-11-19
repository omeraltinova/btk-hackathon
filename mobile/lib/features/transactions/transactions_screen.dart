import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/format/category_groups.dart';
import '../../core/format/datetime_tr.dart';
import '../../core/format/money.dart';
import '../../core/format/recurring_analysis.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../state/app_state.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';
import '../../widgets/common/receipt_confirm_sheet.dart';
import '../../widgets/common/transaction_edit_sheet.dart';

enum _EntryMode { oneTime, recurring, receipt }

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final _picker = ImagePicker();

  _EntryMode _mode = _EntryMode.oneTime;
  List<AppTransaction> _transactions = const [];
  List<Category> _categories = const [];
  List<Subscription> _subscriptions = const [];
  bool _loading = true;
  String? _error;
  int _lastRevision = -1;

  // One-time form state
  String _txType = 'expense';
  final _amountCtrl = TextEditingController();
  final _merchantCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _txCategoryId = '';
  DateTime _txWallClock = istanbulNow();
  bool _savingTx = false;

  // Recurring form state
  String _subType = 'expense';
  final _subNameCtrl = TextEditingController();
  final _subMerchantCtrl = TextEditingController();
  final _subAmountCtrl = TextEditingController();
  String _subBillingCycle = 'monthly';
  final _subCustomIntervalCtrl = TextEditingController(text: '14');
  String _subCustomUnit = 'day';
  String _subCategoryId = '';
  DateTime _subNextBilling = istanbulNow().add(const Duration(days: 1));
  bool _savingSub = false;

  // Receipt upload state
  bool _uploadingReceipt = false;

  // Full list filter
  String _searchQuery = '';

  @override
  void dispose() {
    _amountCtrl.dispose();
    _merchantCtrl.dispose();
    _descCtrl.dispose();
    _subNameCtrl.dispose();
    _subMerchantCtrl.dispose();
    _subAmountCtrl.dispose();
    _subCustomIntervalCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = context.watch<AppState>();
    if (_lastRevision != appState.dataRevision) {
      _lastRevision = appState.dataRevision;
      unawaited(_loadData());
    }
  }

  Future<void> _loadData() async {
    final appState = context.read<AppState>();
    if (!appState.isAuthenticated) return;
    if (_transactions.isEmpty && mounted) setState(() => _loading = true);

    try {
      try {
        await appState.api.post<Object?>(
          '/api/recurring/materialize',
          (json) => json,
          body: <String, dynamic>{},
        );
      } catch (_) {}

      final results = await Future.wait<Object?>([
        appState.api.get<List<AppTransaction>>(
          '/api/transactions?limit=100',
          (json) => (json as List)
              .map((e) => AppTransaction.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList(),
        ),
        appState.api.get<List<Category>>(
          '/api/categories',
          (json) => (json as List)
              .map((e) => Category.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList(),
        ),
        appState.api.get<List<Subscription>>(
          '/api/subscriptions',
          (json) => (json as List)
              .map((e) => Subscription.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList(),
        ),
      ]);

      if (!mounted) return;
      final cats = results[1] as List<Category>;
      setState(() {
        _transactions = results[0] as List<AppTransaction>;
        _categories = cats;
        _subscriptions = results[2] as List<Subscription>;
        _txCategoryId = defaultCategoryForType(cats, _txType, currentId: _txCategoryId);
        _subCategoryId = defaultCategoryForType(cats, _subType, currentId: _subCategoryId);
        _loading = false;
        _error = null;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err is ApiError ? err.detail : 'İşlemler yüklenemedi.';
        _loading = false;
      });
    }
  }

  Future<void> _pickTxDateTime() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _txWallClock,
      firstDate: DateTime(2015),
      lastDate: istanbulNow().add(const Duration(days: 365)),
    );
    if (pickedDate == null || !mounted) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_txWallClock),
    );
    if (!mounted) return;
    setState(() {
      _txWallClock = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime?.hour ?? _txWallClock.hour,
        pickedTime?.minute ?? _txWallClock.minute,
      );
    });
  }

  Future<void> _pickSubNextDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _subNextBilling,
      firstDate: DateTime(2020),
      lastDate: istanbulNow().add(const Duration(days: 3650)),
    );
    if (picked != null && mounted) {
      setState(() => _subNextBilling = picked);
    }
  }

  Future<void> _submitOneTime() async {
    final merchant = _merchantCtrl.text.trim();
    if (merchant.isEmpty) {
      setState(() => _error = _txType == 'income' ? 'Gelir kaynağı veya başlık gerekli.' : 'İş yeri / başlık gerekli.');
      return;
    }
    final normalizedAmount = normalizeAmountInput(_amountCtrl.text);
    if (!isValidPositiveAmount(normalizedAmount)) {
      setState(() => _error = "Tutarı 1250,50 biçiminde ve 0'dan büyük girer misin?");
      return;
    }

    setState(() {
      _savingTx = true;
      _error = null;
    });

    final appState = context.read<AppState>();
    try {
      await appState.api.post<AppTransaction>(
        '/api/transactions',
        (json) => AppTransaction.fromJson(Map<String, dynamic>.from(json as Map)),
        body: <String, dynamic>{
          'amount': normalizedAmount,
          'type': _txType,
          if (_txCategoryId.isNotEmpty) 'category_id': _txCategoryId,
          'merchant': merchant,
          'description': _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
          'occurred_at': fromIstanbulWallClock(_txWallClock).toUtc().toIso8601String(),
          'source': 'manual',
        },
      );
      if (!mounted) return;
      _amountCtrl.clear();
      _merchantCtrl.clear();
      _descCtrl.clear();
      _txWallClock = istanbulNow();
      setState(() => _savingTx = false);
      appState.notifyDataChanged();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('İşlem deftere kaydedildi.')),
      );
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err is ApiError ? err.detail : 'İşlem kaydedilemedi.';
        _savingTx = false;
      });
    }
  }

  Future<void> _submitRecurring() async {
    final name = _subNameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Düzenli kayıt adı gerekli.');
      return;
    }
    final normalizedAmount = normalizeAmountInput(_subAmountCtrl.text);
    if (!isValidPositiveAmount(normalizedAmount)) {
      setState(() => _error = "Tutarı 1250,50 biçiminde ve 0'dan büyük girer misin?");
      return;
    }

    var interval = 1;
    var unit = 'month';
    if (_subBillingCycle == 'weekly') {
      unit = 'week';
    } else if (_subBillingCycle == 'yearly') {
      unit = 'year';
    } else if (_subBillingCycle == 'custom') {
      interval = int.tryParse(_subCustomIntervalCtrl.text.trim()) ?? 0;
      if (interval < 1) {
        setState(() => _error = 'Özel sıklık en az 1 olmalı.');
        return;
      }
      unit = _subCustomUnit;
    }

    setState(() {
      _savingSub = true;
      _error = null;
    });

    final appState = context.read<AppState>();
    try {
      await appState.api.post<Subscription>(
        '/api/subscriptions',
        (json) => Subscription.fromJson(Map<String, dynamic>.from(json as Map)),
        body: <String, dynamic>{
          'name': name,
          'merchant': _subMerchantCtrl.text.trim().isEmpty ? name : _subMerchantCtrl.text.trim(),
          'amount': normalizedAmount,
          'type': _subType,
          'billing_cycle': _subBillingCycle,
          'recurrence_interval': interval,
          'recurrence_unit': unit,
          'next_billing_date': formatIsoDateOnly(_subNextBilling),
          if (_subCategoryId.isNotEmpty) 'category_id': _subCategoryId,
        },
      );
      if (!mounted) return;
      _subNameCtrl.clear();
      _subMerchantCtrl.clear();
      _subAmountCtrl.clear();
      setState(() => _savingSub = false);
      appState.notifyDataChanged();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tekrarlayan kayıt eklendi.')),
      );
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err is ApiError ? err.detail : 'Tekrarlayan kayıt eklenemedi.';
        _savingSub = false;
      });
    }
  }

  Future<void> _pickAndUploadReceipt(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1800,
        imageQuality: 85,
      );
      if (file == null || !mounted) return;
      final appState = context.read<AppState>();
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.length > 5 * 1024 * 1024) {
        setState(() => _error = "Fiş görseli en fazla 5 MB olabilir.");
        return;
      }
      final ext = file.name.toLowerCase();
      final mime = ext.endsWith('.png')
          ? 'image/png'
          : (ext.endsWith('.webp') ? 'image/webp' : 'image/jpeg');

      setState(() {
        _uploadingReceipt = true;
        _error = null;
      });

      final candidate = await appState.api.uploadMultipart<ReceiptCandidate>(
        '/api/receipts/upload',
        (json) => ReceiptCandidate.fromJson(Map<String, dynamic>.from(json as Map)),
        fieldName: 'file',
        bytes: bytes,
        filename: file.name,
        contentType: mime,
      );

      if (!mounted) return;
      setState(() => _uploadingReceipt = false);

      final saved = await showReceiptConfirmSheet(
        context,
        api: appState.api,
        candidate: candidate,
        categories: _categories,
        localImageBytes: bytes,
      );
      if (saved != null && mounted) {
        appState.notifyDataChanged();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Fiş işlemi kaydedildi!')),
        );
      }
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err is ApiError ? err.detail : 'Fiş yüklenirken hata oluştu.';
        _uploadingReceipt = false;
      });
    }
  }

  Future<void> _toggleSubscriptionActive(Subscription sub) async {
    final appState = context.read<AppState>();
    try {
      await appState.api.patch<Subscription>(
        '/api/subscriptions/${sub.id}',
        (json) => Subscription.fromJson(Map<String, dynamic>.from(json as Map)),
        body: <String, dynamic>{'is_active': !sub.isActive},
      );
      appState.notifyDataChanged();
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err is ApiError ? err.detail : 'Durum güncellenemedi.')),
        );
      }
    }
  }

  Future<void> _deleteSubscription(Subscription sub) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tekrarlayan kaydı sil?'),
        content: Text('${sub.name} kalıcı olarak silinsin mi? Geçmişte işlenen kayıtlar defterde kalır.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Sil')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final appState = context.read<AppState>();
    try {
      await appState.api.delete('/api/subscriptions/${sub.id}');
      appState.notifyDataChanged();
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err is ApiError ? err.detail : 'Silinemedi.')),
        );
      }
    }
  }

  Future<void> _openRecurringManageSheet(Subscription sub) async {
    final appState = context.read<AppState>();
    final latestPast = subscriptionPaymentHistory(sub, _transactions).firstOrNull;
    final nameCtrl = TextEditingController(text: sub.name);
    final amountCtrl = TextEditingController(text: amountInput(sub.amount));
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: context.ledger.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) {
          final palette = context.ledger;
          return Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.of(context).viewInsets.bottom + 20),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Eyebrow('Tekrarlayan yönetim'),
                  const SizedBox(height: 4),
                  Text(sub.name, style: context.displayStyle(size: 20)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Plan adı'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: amountCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Gelecek tekrarlar için yeni tutar (₺)'),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: saving
                          ? null
                          : () async {
                              final normalized = normalizeAmountInput(amountCtrl.text);
                              if (nameCtrl.text.trim().isEmpty || !isValidPositiveAmount(normalized)) return;
                              setModalState(() => saving = true);
                              try {
                                await appState.api.patch<Subscription>(
                                  '/api/subscriptions/${sub.id}',
                                  (json) => Subscription.fromJson(Map<String, dynamic>.from(json as Map)),
                                  body: <String, dynamic>{
                                    'name': nameCtrl.text.trim(),
                                    'amount': normalized,
                                  },
                                );
                                appState.notifyDataChanged();
                                if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                              } catch (_) {
                                setModalState(() => saving = false);
                              }
                            },
                      child: const Text('Gelecek tekrarları güncelle'),
                    ),
                  ),
                  if (latestPast != null) ...[
                    const SizedBox(height: 14),
                    Divider(color: palette.border),
                    const SizedBox(height: 8),
                    Text(
                      'Son işlenen kayıt: ${formatDateTR(latestPast.occurredAt)} · ${formatKurus(amountToKurus(latestPast.amount))}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () async {
                          Navigator.of(sheetCtx).pop();
                          final updated = await showTransactionEditSheet(
                            context,
                            api: appState.api,
                            transaction: latestPast,
                            categories: _categories,
                          );
                          if (updated != null) appState.notifyDataChanged();
                        },
                        child: const Text('Sadece bu son geçmiş ödemeyi düzenle'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
    nameCtrl.dispose();
    amountCtrl.dispose();
  }

  Future<void> _deleteTransaction(AppTransaction tx) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('İşlemi sil?'),
        content: Text('${tx.merchant ?? tx.description ?? 'Kayıt'} silinsin mi?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Sil')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final appState = context.read<AppState>();
    try {
      await appState.api.delete('/api/transactions/${tx.id}');
      appState.notifyDataChanged();
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err is ApiError ? err.detail : 'Silinemedi.')),
        );
      }
    }
  }

  String _categoryName(String? id) {
    if (id == null) return 'Kategorisiz';
    for (final c in _categories) {
      if (c.id == id) return c.name;
    }
    return 'Kategori';
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final isKid = appState.isKidMode;
    final palette = context.ledger;

    if (isKid && _mode == _EntryMode.recurring) {
      _mode = _EntryMode.oneTime;
    }

    final merchantSuggestions = <String>{
      for (final tx in _transactions)
        if (tx.merchant != null && tx.merchant!.trim().isNotEmpty) tx.merchant!.trim(),
    }.take(6).toList();

    final filteredTransactions = _searchQuery.trim().isEmpty
        ? _transactions
        : _transactions.where((tx) {
            final q = _searchQuery.trim().toLowerCase();
            return (tx.merchant ?? '').toLowerCase().contains(q) ||
                (tx.description ?? '').toLowerCase().contains(q) ||
                _categoryName(tx.categoryId).toLowerCase().contains(q);
          }).toList();

    final receiptTransactions = _transactions
        .where((tx) => tx.source == 'receipt_ocr' || (tx.receiptImageUrl != null && tx.receiptImageUrl!.isNotEmpty))
        .toList();

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          if (_error != null) ...[
            ErrorBanner(message: _error!, onDismiss: () => setState(() => _error = null)),
            const SizedBox(height: 12),
          ],
          SegmentedButton<_EntryMode>(
            segments: [
              const ButtonSegment(value: _EntryMode.oneTime, label: Text('Tek seferlik')),
              if (!isKid) const ButtonSegment(value: _EntryMode.recurring, label: Text('Tekrarlayan')),
              const ButtonSegment(value: _EntryMode.receipt, label: Text('Fiş tara')),
            ],
            selected: {_mode},
            onSelectionChanged: (sel) => setState(() => _mode = sel.first),
          ),
          const SizedBox(height: 14),
          if (_mode == _EntryMode.oneTime)
            _buildOneTimeForm(context, palette, merchantSuggestions)
          else if (_mode == _EntryMode.recurring && !isKid)
            _buildRecurringSection(context, palette)
          else
            _buildReceiptSection(context, palette, receiptTransactions, appState),
          const SizedBox(height: 16),
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow('Defter kayıtları'),
                const SizedBox(height: 4),
                Text('Tüm işlemler (${filteredTransactions.length})', style: context.displayStyle(size: 20)),
                const SizedBox(height: 10),
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'İş yeri, kategori veya açıklama ara...',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                  onChanged: (v) => setState(() => _searchQuery = v),
                ),
                const SizedBox(height: 12),
                if (_loading && _transactions.isEmpty)
                  const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
                else if (filteredTransactions.isEmpty)
                  Text(
                    'Eşleşen işlem bulunamadı.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
                  )
                else
                  for (final tx in filteredTransactions) ...[
                    _TxRecordCard(
                      tx: tx,
                      categoryName: _categoryName(tx.categoryId),
                      onEdit: () async {
                        final updated = await showTransactionEditSheet(
                          context,
                          api: appState.api,
                          transaction: tx,
                          categories: _categories,
                        );
                        if (updated != null) appState.notifyDataChanged();
                      },
                      onDelete: () => _deleteTransaction(tx),
                    ),
                    const SizedBox(height: 8),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOneTimeForm(BuildContext context, LedgerPalette palette, List<String> suggestions) {
    final typeCats = sortCategories(categoriesForType(_categories, _txType));
    final dropdownVal = typeCats.any((c) => c.id == _txCategoryId)
        ? _txCategoryId
        : (typeCats.isNotEmpty ? typeCats.first.id : null);

    return LedgerSheet(
      showBinderHoles: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Hızlı kayıt'),
          const SizedBox(height: 4),
          Text('Tek seferlik gelir / gider', style: context.displayStyle(size: 20)),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'expense', label: Text('Gider')),
              ButtonSegment(value: 'income', label: Text('Gelir')),
            ],
            selected: {_txType},
            onSelectionChanged: (sel) {
              final nextType = sel.first;
              setState(() {
                _txType = nextType;
                _txCategoryId = defaultCategoryForType(_categories, nextType, currentId: _txCategoryId);
              });
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Tutar (₺) *', hintText: '125,50'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: _pickTxDateTime,
                  borderRadius: BorderRadius.circular(16),
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: 'Tarih / Saat'),
                    child: Text(
                      formatDateTimeTR(fromIstanbulWallClock(_txWallClock).toUtc().toIso8601String()),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (typeCats.isNotEmpty)
            DropdownButtonFormField<String>(
              key: ValueKey('one-$_txType-$dropdownVal'),
              initialValue: dropdownVal,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: typeCats.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))).toList(),
              onChanged: (v) {
                if (v != null) setState(() => _txCategoryId = v);
              },
            ),
          const SizedBox(height: 10),
          TextField(
            controller: _merchantCtrl,
            decoration: InputDecoration(
              labelText: _txType == 'income' ? 'Kaynak / Kurum *' : 'İş yeri / Başlık *',
              hintText: _txType == 'income' ? 'Örn. Harçlık, Maaş' : 'Örn. Migros, Kırtasiye',
            ),
          ),
          if (suggestions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final name in suggestions)
                  ActionChip(
                    label: Text(name),
                    onPressed: () => _merchantCtrl.text = name,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _descCtrl,
            decoration: const InputDecoration(labelText: 'Not (isteğe bağlı)'),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _savingTx ? null : _submitOneTime,
              icon: _savingTx
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.add_rounded, size: 18),
              label: Text(_savingTx ? 'Kaydediliyor...' : 'Kaydı deftere ekle'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecurringSection(BuildContext context, LedgerPalette palette) {
    final subCats = sortCategories(categoriesForType(_categories, _subType));
    final dropdownVal = subCats.any((c) => c.id == _subCategoryId)
        ? _subCategoryId
        : (subCats.isNotEmpty ? subCats.first.id : null);

    return Column(
      children: [
        LedgerSheet(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('Düzenli akış'),
              const SizedBox(height: 4),
              Text('Yeni tekrarlayan gelir / ödeme', style: context.displayStyle(size: 20)),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'expense', label: Text('Tekrarlayan gider')),
                  ButtonSegment(value: 'income', label: Text('Tekrarlayan gelir')),
                ],
                selected: {_subType},
                onSelectionChanged: (sel) {
                  final nextType = sel.first;
                  setState(() {
                    _subType = nextType;
                    _subCategoryId = defaultCategoryForType(_categories, nextType, currentId: _subCategoryId);
                  });
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _subNameCtrl,
                decoration: const InputDecoration(labelText: 'Kayıt adı *', hintText: 'Örn. Ev Kirası, Spotify'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _subAmountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Tutar (₺) *', hintText: '299,00'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: _pickSubNextDate,
                      borderRadius: BorderRadius.circular(16),
                      child: InputDecorator(
                        decoration: const InputDecoration(labelText: 'Sonraki tarih'),
                        child: Text(
                          formatDateFromDateTimeTR(_subNextBilling),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _subBillingCycle,
                decoration: const InputDecoration(labelText: 'Tekrar sıklığı'),
                items: const [
                  DropdownMenuItem(value: 'weekly', child: Text('Haftalık')),
                  DropdownMenuItem(value: 'monthly', child: Text('Aylık')),
                  DropdownMenuItem(value: 'yearly', child: Text('Yıllık')),
                  DropdownMenuItem(value: 'custom', child: Text('Özel aralık')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _subBillingCycle = v);
                },
              ),
              if (_subBillingCycle == 'custom') ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _subCustomIntervalCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Her kaçta bir'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _subCustomUnit,
                        decoration: const InputDecoration(labelText: 'Birim'),
                        items: const [
                          DropdownMenuItem(value: 'day', child: Text('Gün')),
                          DropdownMenuItem(value: 'week', child: Text('Hafta')),
                          DropdownMenuItem(value: 'month', child: Text('Ay')),
                          DropdownMenuItem(value: 'year', child: Text('Yıl')),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _subCustomUnit = v);
                        },
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              if (subCats.isNotEmpty)
                DropdownButtonFormField<String>(
                  key: ValueKey('sub-$_subType-$dropdownVal'),
                  initialValue: dropdownVal,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: subCats.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))).toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _subCategoryId = v);
                  },
                ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _savingSub ? null : _submitRecurring,
                  icon: _savingSub
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.repeat_rounded, size: 18),
                  label: Text(_savingSub ? 'Ekleniyor...' : 'Tekrarlayan plan oluştur'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        LedgerSheet(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('Kayıtlı planlar'),
              const SizedBox(height: 4),
              Text('Tekrarlayan liste (${_subscriptions.length})', style: context.displayStyle(size: 20)),
              const SizedBox(height: 10),
              if (_subscriptions.isEmpty)
                Text(
                  'Henüz tanımlı abonelik veya düzenli gelir yok.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
                )
              else
                for (final sub in _subscriptions) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: palette.background.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: palette.border.withValues(alpha: 0.65)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    sub.name,
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                  Text(
                                    '${sub.recurrenceLabel} · Sonraki: ${formatDateTR(sub.nextBillingDate)}',
                                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              formatKurus(amountToKurus(sub.amount)),
                              style: context.displayStyle(
                                size: 16,
                                color: sub.type == 'income' ? palette.primary : palette.foreground,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Switch.adaptive(
                              value: sub.isActive,
                              onChanged: (_) => _toggleSubscriptionActive(sub),
                            ),
                            Text(
                              sub.isActive ? 'Aktif' : 'Duraklatıldı',
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const Spacer(),
                            TextButton(
                              onPressed: () => _openRecurringManageSheet(sub),
                              child: const Text('Yönet'),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _deleteSubscription(sub),
                              icon: const Icon(Icons.delete_outline_rounded, size: 18),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildReceiptSection(
    BuildContext context,
    LedgerPalette palette,
    List<AppTransaction> receiptTxs,
    AppState appState,
  ) {
    return Column(
      children: [
        LedgerSheet(
          accentShadow: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('Fiş OCR'),
              const SizedBox(height: 4),
              Text('Fiş fotoğrafından otomatik doldur', style: context.displayStyle(size: 20)),
              const SizedBox(height: 6),
              Text(
                'Kamera ile fişi çek veya galeriden seç. Okunan tutar, tarih ve iş yerini kaydetmeden önce düzenleyebilirsin (en fazla 5 MB JPG/PNG/WEBP).',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
              ),
              const SizedBox(height: 14),
              if (_uploadingReceipt)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Column(
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 10),
                        Text('Fiş okunuyor ve kategorize ediliyor...'),
                      ],
                    ),
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _pickAndUploadReceipt(ImageSource.camera),
                        icon: const Icon(Icons.photo_camera_rounded, size: 18),
                        label: const Text('Kamerayla çek'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () => _pickAndUploadReceipt(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined, size: 18),
                        label: const Text('Galeriden seç'),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        if (receiptTxs.isNotEmpty) ...[
          const SizedBox(height: 14),
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow('Taranan fiş geçmişi'),
                const SizedBox(height: 4),
                Text('Son fişler (${receiptTxs.length})', style: context.displayStyle(size: 18)),
                const SizedBox(height: 10),
                for (final tx in receiptTxs.take(10)) ...[
                  _TxRecordCard(
                    tx: tx,
                    categoryName: _categoryName(tx.categoryId),
                    onEdit: () async {
                      final updated = await showTransactionEditSheet(
                        context,
                        api: appState.api,
                        transaction: tx,
                        categories: _categories,
                      );
                      if (updated != null) appState.notifyDataChanged();
                    },
                    onDelete: () => _deleteTransaction(tx),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _TxRecordCard extends StatelessWidget {
  const _TxRecordCard({
    required this.tx,
    required this.categoryName,
    required this.onEdit,
    required this.onDelete,
  });

  final AppTransaction tx;
  final String categoryName;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    final isIncome = tx.type == 'income';

    return InkWell(
      onTap: onEdit,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: palette.background.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border.withValues(alpha: 0.65)),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: (isIncome ? palette.primary : palette.accent).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                tx.source == 'receipt_ocr'
                    ? Icons.receipt_long_rounded
                    : (tx.source == 'recurring' ? Icons.repeat_rounded : Icons.edit_note_rounded),
                size: 19,
                color: isIncome ? palette.primary : palette.onAccent,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx.merchant ?? tx.description ?? categoryName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    '$categoryName · ${formatDateTR(tx.occurredAt)}${tx.description != null && tx.description!.isNotEmpty ? ' · ${tx.description}' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${isIncome ? '+' : '-'}${formatKurus(amountToKurus(tx.amount))}',
              style: context.displayStyle(
                size: 15,
                color: isIncome ? palette.primary : palette.foreground,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Sil',
              onPressed: onDelete,
              icon: Icon(Icons.delete_outline_rounded, size: 18, color: palette.mutedForeground),
            ),
          ],
        ),
      ),
    );
  }
}
