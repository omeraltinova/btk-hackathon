import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/money_input.dart';
import '../../data/api_client.dart';
import '../../data/category_groups.dart';
import '../../data/models.dart';
import '../../data/services.dart';
import '../../data/session.dart';
import '../../shared/widgets.dart';
import '../receipts/receipt_uploader.dart';
import 'full_list_dialog.dart';
import 'recurring_manager_dialog.dart';
import 'transaction_edit_dialog.dart';

enum _EntryMode { oneTime, recurring, receipt }

/// İşlemler screen (mobile port of dashboard-client.tsx view="transactions").
class TransactionsPage extends ConsumerStatefulWidget {
  const TransactionsPage({super.key});

  @override
  ConsumerState<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends ConsumerState<TransactionsPage> {
  List<Transaction> _transactions = [];
  List<Category> _categories = [];
  List<Subscription> _subscriptions = [];
  bool _loading = true;
  String? _error;
  int _profileGeneration = 0;
  int _loadGeneration = 0;

  _EntryMode _mode = _EntryMode.oneTime;

  // One-time form state.
  String _txType = 'expense';
  final _amountCtrl = TextEditingController();
  final _categoryCtrl = TextEditingController();
  DateTime _occurredAt = istanbulNow();
  final _merchantCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  String? _formError;
  bool _savingTx = false;

  // Recurring form state.
  String _subType = 'expense';
  final _subNameCtrl = TextEditingController();
  final _subAmountCtrl = TextEditingController();
  String _billingCycle = 'monthly'; // weekly | monthly | yearly | custom
  DateTime? _nextBilling;
  final _intervalCtrl = TextEditingController();
  String _recurrenceUnit = 'month';
  final _subCategoryCtrl = TextEditingController();
  final _subMerchantCtrl = TextEditingController();
  String? _subError;
  bool _savingSub = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      sessionProvider.select((s) => s.activeProfileUser?.id ?? s.user?.id),
      (oldId, newId) {
        if (oldId == newId) return;
        _profileGeneration++;
        setState(() {
          _transactions = [];
          _categories = [];
          _subscriptions = [];
          _mode = _EntryMode.oneTime;
          _txType = 'expense';
          _subType = 'expense';
          _amountCtrl.clear();
          _categoryCtrl.clear();
          _merchantCtrl.clear();
          _noteCtrl.clear();
          _subNameCtrl.clear();
          _subAmountCtrl.clear();
          _intervalCtrl.clear();
          _subCategoryCtrl.clear();
          _subMerchantCtrl.clear();
          _occurredAt = istanbulNow();
          _nextBilling = null;
          _billingCycle = 'monthly';
          _recurrenceUnit = 'month';
          _formError = null;
          _subError = null;
          _savingTx = false;
          _savingSub = false;
          _loading = true;
        });
        _loadAll();
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAll());
  }

  bool _sameProfile(String userId, int generation) {
    if (!mounted || generation != _profileGeneration) return false;
    final session = ref.read(sessionProvider);
    return session.isLoggedIn && session.effectiveUser.id == userId;
  }

  Future<void> _loadAll() async {
    if (!mounted) return;
    final session = ref.read(sessionProvider);
    if (!session.isLoggedIn) return;
    final userId = session.effectiveUser.id;
    final profile = _profileGeneration;
    final load = ++_loadGeneration;
    setState(() {
      _loading = true;
      _error = null;
    });
    await ref.read(recurringServiceProvider).materialize();
    if (!_sameProfile(userId, profile) || load != _loadGeneration) return;
    try {
      final results = await Future.wait([
        ref.read(transactionServiceProvider).list(),
        ref.read(categoryServiceProvider).list(),
        ref.read(subscriptionServiceProvider).list(),
      ]);
      if (!_sameProfile(userId, profile) || load != _loadGeneration) return;
      setState(() {
        _transactions = results[0] as List<Transaction>;
        _categories = results[1] as List<Category>;
        _subscriptions = results[2] as List<Subscription>;
        _loading = false;
      });
    } catch (e) {
      if (!_sameProfile(userId, profile) || load != _loadGeneration) return;
      setState(() {
        _error = e is ApiException
            ? e.detail
            : 'Bütçe verileri yüklenemedi, biraz sonra tekrar dener misin?';
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _categoryCtrl.dispose();
    _merchantCtrl.dispose();
    _noteCtrl.dispose();
    _subNameCtrl.dispose();
    _subAmountCtrl.dispose();
    _intervalCtrl.dispose();
    _subCategoryCtrl.dispose();
    _subMerchantCtrl.dispose();
    super.dispose();
  }

  List<String> get _merchantSuggestions {
    final names = <String>{
      ..._transactions.map((t) => t.merchant ?? ''),
      ..._subscriptions.map((s) => s.merchant ?? s.name),
    }.where((n) => n.isNotEmpty);
    return names.take(12).toList();
  }

  Future<void> _pickDateTime(Function(DateTime) onPicked) async {
    final date = await showDatePicker(
      context: context,
      locale: const Locale('tr', 'TR'),
      initialDate: _occurredAt,
      firstDate: DateTime.utc(2000),
      lastDate: istanbulNow().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_occurredAt),
    );
    if (time == null || !mounted) return;
    onPicked(
      DateTime.utc(date.year, date.month, date.day, time.hour, time.minute),
    );
  }

  Future<String?> _resolveCategory(String typedName, String type) async {
    final typed = typedName.trim();
    if (typed.isEmpty) return null;
    final allowed = categoriesForType(_categories, type);
    final match = allowed
        .where((c) => trLower(c.name) == trLower(typed))
        .firstOrNull;
    if (match != null) return match.id;
    final unavailable = _categories.any(
      (c) => trLower(c.name) == trLower(typed),
    );
    if (unavailable || isReservedForOtherType(typed, type)) {
      throw ApiException(
        422,
        type == 'income'
            ? 'Bu kategori gider/zarf için ayrılmış; gelir için ayrı bir kategori seç.'
            : 'Bu kategori gelir için ayrılmış; gider için ayrı bir kategori seç.',
      );
    }
    if (typed.length < 2) {
      throw ApiException(422, 'Yeni kategori adı en az iki karakter olmalı.');
    }
    final userId = ref.read(sessionProvider).effectiveUser.id;
    final profile = _profileGeneration;
    try {
      final created = await ref.read(categoryServiceProvider).create(typed);
      if (_sameProfile(userId, profile)) {
        setState(() => _categories = [..._categories, created]);
      }
      return created.id;
    } catch (e) {
      throw ApiException(
        0,
        e is ApiException
            ? e.detail
            : 'Kategori eklenemedi, tekrar dener misin?',
      );
    }
  }

  Future<void> _submitOneTime() async {
    if (_savingTx) return;
    final amountRaw = _amountCtrl.text.trim();
    final merchant = _merchantCtrl.text.trim();
    if (!isValidAmount(amountRaw) ||
        amountToKurus(normalizeAmountInput(amountRaw)) <= 0) {
      setState(() => _formError = 'Tutarı 1250,50 biçiminde girer misin?');
      return;
    }
    if (merchant.isEmpty) {
      setState(() => _formError = 'Satıcı veya kaynak zorunlu.');
      return;
    }
    setState(() {
      _formError = null;
      _savingTx = true;
    });
    final userId = ref.read(sessionProvider).effectiveUser.id;
    final profile = _profileGeneration;
    try {
      final categoryId = await _resolveCategory(_categoryCtrl.text, _txType);
      if (!_sameProfile(userId, profile)) {
        return;
      }
      final tx = await ref.read(transactionServiceProvider).create({
        'amount': normalizeAmountInput(amountRaw),
        'type': _txType,
        'category_id': categoryId,
        'description': _noteCtrl.text.trim().isEmpty
            ? null
            : _noteCtrl.text.trim(),
        'merchant': merchant,
        'occurred_at': istanbulWallToUtc(_occurredAt).toIso8601String(),
      });
      if (_sameProfile(userId, profile)) {
        setState(() {
          _transactions = [tx, ..._transactions];
          _amountCtrl.clear();
          _categoryCtrl.clear();
          _merchantCtrl.clear();
          _noteCtrl.clear();
          _occurredAt = istanbulNow();
        });
        await _refreshBackground();
      }
    } catch (e) {
      if (_sameProfile(userId, profile)) {
        setState(
          () => _formError = e is ApiException
              ? e.detail
              : 'İşlem kaydedilemedi, tekrar dener misin?',
        );
      }
    } finally {
      if (_sameProfile(userId, profile)) setState(() => _savingTx = false);
    }
  }

  Future<void> _refreshBackground() async {
    try {
      // Summary + insight refresh run in the background; screens re-read
      // them on their next load (web parity: optimistic list + refresh).
      await ref.read(insightServiceProvider).refresh();
    } catch (_) {
      // Background refresh is best-effort.
    }
  }

  Future<void> _submitRecurring() async {
    if (_savingSub) return;
    final name = _subNameCtrl.text.trim();
    final amountRaw = _subAmountCtrl.text.trim();
    final merchant = _subMerchantCtrl.text.trim();
    if (!isValidAmount(amountRaw) ||
        amountToKurus(normalizeAmountInput(amountRaw)) <= 0) {
      setState(
        () => _subError =
            'Tekrarlayan kayıt tutarını 1250,50 biçiminde girer misin?',
      );
      return;
    }
    if (name.length < 2) {
      setState(() => _subError = 'Ödeme adı en az iki karakter olmalı.');
      return;
    }
    if (merchant.isEmpty) {
      setState(() => _subError = 'Kurum veya satıcı zorunlu.');
      return;
    }
    if (_billingCycle == 'custom') {
      final interval = int.tryParse(_intervalCtrl.text.trim());
      if (interval == null || interval < 1 || interval > 3650) {
        setState(
          () => _subError =
              'Özel tekrar aralığını 1 veya daha büyük bir sayı olarak girer misin?',
        );
        return;
      }
    }
    setState(() {
      _subError = null;
      _savingSub = true;
    });
    final userId = ref.read(sessionProvider).effectiveUser.id;
    final profile = _profileGeneration;
    try {
      final categoryId = await _resolveCategory(
        _subCategoryCtrl.text,
        _subType,
      );
      if (!_sameProfile(userId, profile)) {
        return;
      }
      await ref.read(subscriptionServiceProvider).create({
        'name': name,
        'merchant': merchant,
        'amount': normalizeAmountInput(amountRaw),
        'type': _subType,
        'billing_cycle': _billingCycle,
        if (_billingCycle == 'custom') ...{
          'recurrence_interval': int.parse(_intervalCtrl.text.trim()),
          'recurrence_unit': _recurrenceUnit,
        },
        'next_billing_date': _nextBilling != null
            ? '${_nextBilling!.year.toString().padLeft(4, '0')}-${_nextBilling!.month.toString().padLeft(2, '0')}-${_nextBilling!.day.toString().padLeft(2, '0')}'
            : null,
        'category_id': categoryId,
        'is_active': true,
      });
      if (_sameProfile(userId, profile)) {
        final subs = await ref.read(subscriptionServiceProvider).list();
        if (!_sameProfile(userId, profile)) {
          return;
        }
        setState(() {
          _subscriptions = subs;
          _subNameCtrl.clear();
          _subAmountCtrl.clear();
          _intervalCtrl.clear();
          _subCategoryCtrl.clear();
          _subMerchantCtrl.clear();
          _nextBilling = null;
        });
      }
    } catch (e) {
      if (_sameProfile(userId, profile)) {
        setState(
          () => _subError = e is ApiException
              ? e.detail
              : 'Tekrarlayan kayıt kaydedilemedi, tekrar dener misin?',
        );
      }
    } finally {
      if (_sameProfile(userId, profile)) setState(() => _savingSub = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final session = ref.watch(sessionProvider);
    if (!session.isLoggedIn) return const SizedBox.shrink();
    final kid = session.isKid;

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (_error != null) ...[
          ErrorBanner(message: _error!, onRetry: _loadAll),
          const SizedBox(height: 12),
        ],
        _entryCard(context, kid),
        const SizedBox(height: 16),
        if (!kid) ...[_recurringNetCard(scheme), const SizedBox(height: 16)],
        _recentTransactionsCard(context, scheme),
        const SizedBox(height: 16),
        if (!kid) ...[
          _subscriptionsCard(context, scheme),
          const SizedBox(height: 16),
        ],
      ],
    );
  }

  Widget _entryCard(BuildContext context, bool kid) {
    final scheme = Theme.of(context).colorScheme;
    final typeCategories = categoriesForType(_categories, _txType);
    final subTypeCategories = categoriesForType(_categories, _subType);
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(kid ? 'Yeni hareket' : 'Kayıt girişi'),
          const SizedBox(height: 6),
          Text(
            kid ? 'Bir şey ekleyelim mi?' : 'Yeni kayıt ekle',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            kid
                ? 'Aldığın harçlığı, yaptığın alışverişi veya fişini bu sayfadan ekleyebilirsin.'
                : 'Tek seferlik gelir/gider, tekrarlayan kayıt ve fiş tarama aynı ekrandan eklenir.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: scheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 14),
          SegmentedButton<_EntryMode>(
            segments: [
              ButtonSegment(
                value: _EntryMode.oneTime,
                label: Text(kid ? 'Hareket' : 'Tek seferlik'),
                icon: const Icon(Icons.receipt_outlined, size: 18),
              ),
              if (!kid)
                const ButtonSegment(
                  value: _EntryMode.recurring,
                  label: Text('Tekrarlayan'),
                  icon: Icon(Icons.repeat_rounded, size: 18),
                ),
              const ButtonSegment(
                value: _EntryMode.receipt,
                label: Text('Fiş tara'),
                icon: Icon(Icons.add_photo_alternate_outlined, size: 18),
              ),
            ],
            selected: {_mode},
            onSelectionChanged: (set) => setState(() => _mode = set.first),
          ),
          const SizedBox(height: 14),
          if (_mode == _EntryMode.oneTime) ...[
            DropdownButtonFormField<String>(
              initialValue: _txType,
              decoration: const InputDecoration(labelText: 'Tür'),
              items: [
                DropdownMenuItem(
                  value: 'expense',
                  child: Text(kid ? 'Harcadım' : 'Gider'),
                ),
                DropdownMenuItem(
                  value: 'income',
                  child: Text(kid ? 'Aldım' : 'Gelir'),
                ),
              ],
              onChanged: (v) => setState(() {
                _txType = v ?? 'expense';
                _categoryCtrl.clear();
              }),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Tutar',
                hintText: 'Tutar gir',
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _categoryCtrl,
              decoration: InputDecoration(
                labelText: _txType == 'expense'
                    ? 'Gider kategorisi / zarf'
                    : 'Gelir kategorisi',
                hintText: _txType == 'expense'
                    ? 'Zarf kategorisi seç veya yeni yaz'
                    : 'Gelir kategorisi seç veya yeni yaz',
                helperText: _txType == 'expense'
                    ? 'Aynı kategoride açık zarf varsa bu gider otomatik o zarfın harcanan tutarına eklenir.'
                    : 'Gelir zarfa eklenmez; zarflar sadece gider limitlerini takip eder.',
                helperMaxLines: 3,
              ),
            ),
            if (typeCategories.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: typeCategories
                      .take(8)
                      .map(
                        (c) => ActionChip(
                          label: Text(
                            c.name,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          onPressed: () {
                            setState(() {
                              _categoryCtrl.text = c.name;
                            });
                          },
                        ),
                      )
                      .toList(),
                ),
              ),
            const SizedBox(height: 10),
            InkWell(
              onTap: () =>
                  _pickDateTime((d) => setState(() => _occurredAt = d)),
              borderRadius: BorderRadius.circular(12),
              child: InputDecorator(
                decoration: const InputDecoration(labelText: 'Tarih ve saat'),
                child: Text(
                  '${_occurredAt.day.toString().padLeft(2, '0')}.${_occurredAt.month.toString().padLeft(2, '0')}.${_occurredAt.year} ${_occurredAt.hour.toString().padLeft(2, '0')}:${_occurredAt.minute.toString().padLeft(2, '0')}',
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _merchantCtrl,
              decoration: const InputDecoration(
                labelText: 'Satıcı veya kaynak',
                hintText: 'Örn. Migros, maaş, kira',
              ),
            ),
            if (_merchantSuggestions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _merchantSuggestions
                      .take(6)
                      .map(
                        (m) => ActionChip(
                          label: Text(
                            m,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          onPressed: () =>
                              setState(() => _merchantCtrl.text = m),
                        ),
                      )
                      .toList(),
                ),
              ),
            const SizedBox(height: 10),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Not',
                hintText: 'Kısa açıklama',
              ),
              maxLines: 2,
            ),
            if (_formError != null) ...[
              const SizedBox(height: 10),
              ErrorBanner(message: _formError!),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _savingTx ? null : _submitOneTime,
                child: Text(
                  _savingTx ? 'Kaydediliyor...' : 'Tek seferlik kaydı ekle',
                ),
              ),
            ),
          ] else if (_mode == _EntryMode.recurring) ...[
            DropdownButtonFormField<String>(
              initialValue: _subType,
              decoration: const InputDecoration(labelText: 'Tür'),
              items: const [
                DropdownMenuItem(value: 'expense', child: Text('Gider')),
                DropdownMenuItem(value: 'income', child: Text('Gelir')),
              ],
              onChanged: (v) => setState(() {
                _subType = v ?? 'expense';
                _subCategoryCtrl.clear();
              }),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _subNameCtrl,
              decoration: InputDecoration(
                labelText: 'Ad',
                hintText: _subType == 'income'
                    ? 'Maaş, kira geliri'
                    : 'Ödeme adı',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _subAmountCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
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
                  initialDate: istanbulNow().add(const Duration(days: 7)),
                  firstDate: istanbulNow(),
                  lastDate: istanbulNow().add(const Duration(days: 3650)),
                );
                if (date != null) setState(() => _nextBilling = date);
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
                controller: _intervalCtrl,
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
                onChanged: (v) =>
                    setState(() => _recurrenceUnit = v ?? 'month'),
              ),
            ],
            const SizedBox(height: 10),
            TextFormField(
              controller: _subCategoryCtrl,
              decoration: InputDecoration(
                labelText: 'Kategori',
                hintText: 'Kategori seç veya yeni yaz',
                helperText: _subType == 'income'
                    ? 'Gelir zarfa eklenmez; zarflar sadece gerçekleşen giderleri takip eder.'
                    : 'Aynı kategoride açık zarf varsa gerçekleşen gider otomatik o zarfı doldurur.',
                helperMaxLines: 3,
              ),
            ),
            if (subTypeCategories.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: subTypeCategories
                      .take(8)
                      .map(
                        (c) => ActionChip(
                          label: Text(
                            c.name,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          onPressed: () => setState(() {
                            _subCategoryCtrl.text = c.name;
                          }),
                        ),
                      )
                      .toList(),
                ),
              ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _subMerchantCtrl,
              decoration: const InputDecoration(
                labelText: 'Kurum veya satıcı',
                hintText: 'Örn. Netflix, maaş kurumu',
              ),
            ),
            if (_subError != null) ...[
              const SizedBox(height: 10),
              ErrorBanner(message: _subError!),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _savingSub ? null : _submitRecurring,
                child: const Text('Tekrarlayan kaydı ekle'),
              ),
            ),
          ] else
            ReceiptUploader(
              compact: true,
              showHistory: false,
              onConfirmed: (tx) {
                setState(() => _transactions = [tx, ..._transactions]);
                _refreshBackground();
              },
            ),
        ],
      ),
    );
  }

  Widget _recurringNetCard(ColorScheme scheme) {
    final active = _subscriptions.where((s) => s.isActive).toList();
    final incomeKurus = active
        .where((s) => s.type == 'income')
        .fold<int>(0, (sum, s) => sum + amountToKurus(s.monthlyEquivalent));
    final expenseKurus = active
        .where((s) => s.type == 'expense')
        .fold<int>(0, (sum, s) => sum + amountToKurus(s.monthlyEquivalent));
    final net = incomeKurus - expenseKurus;
    final preview = active.take(4).toList();

    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Tekrarlayan aylık net'),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  formatKurus(net),
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              StampChip('Toplam', color: scheme.primary),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Gelir ${formatKurus(incomeKurus)} / gider ${formatKurus(expenseKurus)}',
            style: TextStyle(
              fontSize: 12.5,
              color: scheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 12),
          if (active.isEmpty)
            const EmptyState(
              title: 'Tekrarlayan kayıt grafiği boş',
              description:
                  'Aktif düzenli gelir veya ödeme eklediğinde aylık etkileri çubuk grafik olarak görünecek.',
            )
          else ...[
            ...preview.map((s) {
              final value = amountToKurus(s.monthlyEquivalent).abs();
              final max = active
                  .map((x) => amountToKurus(x.monthlyEquivalent).abs())
                  .fold<int>(0, (a, b) => a > b ? a : b);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        StampChip(
                          s.type == 'income' ? 'Gelir' : 'Gider',
                          color: s.type == 'income'
                              ? scheme.primary
                              : scheme.tertiary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          formatKurus(value),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    UsageBar(
                      percent: max == 0 ? 0 : value / max,
                      color: s.type == 'income'
                          ? scheme.primary
                          : scheme.tertiary,
                    ),
                  ],
                ),
              );
            }),
            if (active.length > preview.length)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => FullListDialog(
                      title: 'Tüm aylık tekrar etkileri',
                      description:
                          'Aktif tekrarlayan kayıtların aylık bütçeye etkisi.',
                      children: [
                        for (final s in active)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            title: Text(s.name),
                            subtitle: Text(
                              s.type == 'income' ? 'Gelir' : 'Gider',
                            ),
                            trailing: Text(
                              formatKurus(
                                amountToKurus(s.monthlyEquivalent).abs(),
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  child: Text(
                    'Tüm etkileri menüde gör +${active.length - preview.length}',
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _recentTransactionsCard(BuildContext context, ColorScheme scheme) {
    final preview = _transactions.take(5).toList();
    String categoryName(String? id) =>
        _categories.where((c) => c.id == id).firstOrNull?.name ?? 'Kategorisiz';

    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Veritabanı kayıtları'),
          const SizedBox(height: 6),
          Text(
            'Son işlemler',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          if (preview.isEmpty)
            const EmptyState(
              title: 'Henüz işlem yok',
              description:
                  'İlk gerçek gelir veya giderini eklediğinde bu bölüm veritabanından dolacak.',
            )
          else ...[
            ...preview.map(
              (tx) => _transactionRow(tx, categoryName(tx.categoryId), scheme),
            ),
            if (_transactions.length > preview.length)
              TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => FullListDialog(
                    title: 'Tüm işlemler',
                    description:
                        'Bu profilde görünen ${_transactions.length} işlem kaydı.',
                    children: [
                      for (final tx in _transactions)
                        _transactionRow(
                          tx,
                          categoryName(tx.categoryId),
                          scheme,
                          dense: true,
                        ),
                    ],
                  ),
                ),
                child: Text(
                  'Tüm işlemleri menüde gör +${_transactions.length - preview.length}',
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _transactionRow(
    Transaction tx,
    String category,
    ColorScheme scheme, {
    bool dense = false,
  }) {
    final title = tx.merchant ?? tx.description ?? 'İsimsiz işlem';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: dense,
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w700),
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${tx.type == 'income' ? 'Gelir' : 'Gider'} / $category / ${formatDateTr(tx.occurredAt)}',
        style: const TextStyle(fontSize: 12),
      ),
      isThreeLine: false,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                formatTransactionAmount(tx.amount, tx.type),
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: tx.type == 'income' ? scheme.primary : scheme.error,
                ),
              ),
              Text(
                tx.source == 'manual' ? 'Manuel' : 'Otomatik',
                style: TextStyle(
                  fontSize: 10,
                  color: scheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
          PopupMenuButton<String>(
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'edit',
                child: ListTile(
                  leading: Icon(Icons.edit_outlined),
                  title: Text('İşlemi düzenle'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: ListTile(
                  leading: Icon(Icons.delete_outline),
                  title: Text('İşlemi sil'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
            onSelected: (action) {
              if (action == 'edit') {
                showDialog<void>(
                  context: context,
                  builder: (_) => TransactionEditDialog(
                    transaction: tx,
                    categories: _categories,
                    onSave: (payload) async {
                      try {
                        await ref
                            .read(transactionServiceProvider)
                            .update(tx.id, payload);
                        await _loadAll();
                      } catch (e) {
                        if (!mounted) rethrow;
                        showAppToast(
                          context,
                          e is ApiException
                              ? e.detail
                              : 'İşlem güncellenemedi, tekrar dener misin?',
                        );
                        rethrow;
                      }
                    },
                  ),
                );
              } else if (action == 'delete') {
                _confirmDeleteTransaction(tx);
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteTransaction(Transaction tx) async {
    final userId = ref.read(sessionProvider).effectiveUser.id;
    final profile = _profileGeneration;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('İşlemi sil'),
        content: Text(
          '"${tx.merchant ?? tx.description ?? 'İşlem'}" kaydı kalıcı olarak silinsin mi?',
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
    if (confirmed != true || !_sameProfile(userId, profile)) return;
    try {
      await ref.read(transactionServiceProvider).delete(tx.id);
      if (_sameProfile(userId, profile)) {
        setState(() => _transactions.removeWhere((t) => t.id == tx.id));
        _refreshBackground();
      }
    } catch (e) {
      if (mounted && _sameProfile(userId, profile)) {
        showAppToast(
          context,
          e is ApiException
              ? e.detail
              : 'İşlem silinemedi, tekrar dener misin?',
        );
      }
    }
  }

  Widget _subscriptionsCard(BuildContext context, ColorScheme scheme) {
    final preview = _subscriptions.take(4).toList();
    String categoryName(String? id) =>
        _categories.where((c) => c.id == id).firstOrNull?.name ?? 'Kategorisiz';

    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Yenilenen kayıtlar'),
          const SizedBox(height: 6),
          Text(
            'Tekrarlayan kayıtlar',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          if (_subscriptions.isEmpty)
            const EmptyState(
              title: 'Tekrarlayan kayıt yok',
              description:
                  'Maaş, kira geliri, abonelik veya fatura eklediğinde tekil tutarlar ve aylık toplam burada görünür.',
            )
          else ...[
            ...preview.map(
              (sub) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  sub.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${sub.type == 'income' ? 'Gelir' : 'Gider'} / ${sub.recurrenceLabel.isNotEmpty ? sub.recurrenceLabel : 'Aylık'} / ${categoryName(sub.categoryId)} / ${formatDateTr(sub.nextBillingDate)}',
                  style: const TextStyle(fontSize: 12),
                ),
                isThreeLine: false,
                trailing: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      formatKurus(amountToKurus(sub.amount)),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      'Aylık etki ${formatKurus(amountToKurus(sub.monthlyEquivalent))}',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: scheme.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ),
                onTap: () => _openManager(sub),
              ),
            ),
            if (_subscriptions.length > preview.length)
              TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => FullListDialog(
                    title: 'Tüm tekrarlayan kayıtlar',
                    description:
                        'Bu profilde görünen ${_subscriptions.length} tekrarlayan kayıt.',
                    children: [
                      for (final sub in _subscriptions)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(sub.name),
                          subtitle: Text(sub.merchant ?? ''),
                          trailing: Text(
                            formatKurus(amountToKurus(sub.amount)),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          onTap: () {
                            Navigator.pop(context);
                            _openManager(sub);
                          },
                        ),
                    ],
                  ),
                ),
                child: Text(
                  'Tüm tekrarlayanları menüde gör +${_subscriptions.length - preview.length}',
                ),
              ),
          ],
        ],
      ),
    );
  }

  void _openManager(Subscription sub) {
    showDialog<void>(
      context: context,
      builder: (_) => RecurringManagerDialog(
        subscription: sub,
        categories: _categories,
        transactions: _transactions,
        onChanged: _loadAll,
      ),
    );
  }
}
