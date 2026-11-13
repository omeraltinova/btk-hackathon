import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/auth_store.dart';
import '../core/category_groups.dart';
import '../core/formatters.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import '../widgets/receipt_uploader.dart';
import 'shell.dart';

/// One-time, recurring and receipt transactions in one place.
/// Web parity: `DashboardClient view="transactions"`.
/// Kids see Hareket (entry) + Fiş tara tabs only, no recurring.
class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  bool _loading = true;
  String? _error;
  List<Transaction> _transactions = [];
  List<Category> _categories = [];
  List<Subscription> _subscriptions = [];
  int _revision = -1;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.watch<AuthStore>();
    final kid = auth.isKid;
    final want = kid ? 2 : 3;
    if (_tabs.length != want) {
      _tabs.dispose();
      _tabs = TabController(length: want, vsync: this);
    }
    if (auth.profileRevision != _revision) {
      _revision = auth.profileRevision;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final auth = context.read<AuthStore>();
    try {
      try {
        await auth.api.materializeRecurring();
      } catch (_) {}
      final results = await Future.wait<dynamic>([
        auth.guard(() => auth.api.transactions(limit: 50)),
        auth.guard(() => auth.api.categories()),
        auth.guard(() => auth.api.subscriptions()),
      ]);
      if (!mounted) return;
      setState(() {
        _transactions = results[0] as List<Transaction>;
        _categories = results[1] as List<Category>;
        _subscriptions = results[2] as List<Subscription>;
        _loading = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final kid = context.watch<AuthStore>().isKid;
    final tabLabels = kid
        ? const ['Hareket', 'Fiş tara']
        : const ['Tek seferlik', 'Tekrarlayan', 'Fiş tara'];
    return Scaffold(
      appBar: CkAppBar(
        title: kid ? 'Hareketler' : 'İşlemler',
        automaticallyImplyLeading: false,
      ),
      body: Column(
        children: [
          TabBar(
            controller: _tabs,
            tabs: [for (final label in tabLabels) Tab(text: label)],
          ),
          Expanded(
            child: _loading
                ? const LoadingView(label: 'İşlemler yükleniyor…')
                : _error != null
                    ? ErrorView(message: _error!, onRetry: _load)
                    : TabBarView(
                        controller: _tabs,
                        children: kid
                            ? [
                                _OneTimePane(
                                  transactions: _transactions,
                                  categories: _categories,
                                  onChanged: _load,
                                  kid: true,
                                ),
                                _ReceiptPane(
                                  categories: _categories,
                                  onChanged: _load,
                                ),
                              ]
                            : [
                                _OneTimePane(
                                  transactions: _transactions,
                                  categories: _categories,
                                  onChanged: _load,
                                  kid: false,
                                ),
                                _RecurringPane(
                                  subscriptions: _subscriptions,
                                  categories: _categories,
                                  transactions: _transactions,
                                  onChanged: _load,
                                ),
                                _ReceiptPane(
                                  categories: _categories,
                                  onChanged: _load,
                                ),
                              ],
                      ),
          ),
        ],
      ),
    );
  }
}

// --- One-time pane ----------------------------------------------------------

class _OneTimePane extends StatelessWidget {
  const _OneTimePane({
    required this.transactions,
    required this.categories,
    required this.onChanged,
    required this.kid,
  });

  final List<Transaction> transactions;
  final List<Category> categories;
  final Future<void> Function() onChanged;
  final bool kid;

  String _categoryName(String? id) {
    if (id == null) return 'Kategorisiz';
    for (final category in categories) {
      if (category.id == id) return category.name;
    }
    return 'Kategorisiz';
  }

  Future<void> _delete(BuildContext context, Transaction tx) async {
    final confirmed = await confirmDelete(
      context,
      title: 'İşlem silinsin mi?',
      body:
          '${tx.merchant ?? tx.description ?? 'İşlem'} — ${formatTransactionAmount(tx.amount, tx.type)}',
    );
    if (!confirmed) return;
    try {
      // ignore: use_build_context_synchronously
      await context.read<AuthStore>().api.deleteTransaction(tx.id);
      await onChanged();
    } on ApiError catch (e) {
      // ignore: use_build_context_synchronously
      showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onChanged,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _OneTimeForm(
            categories: categories,
            transactions: transactions,
            onSaved: onChanged,
            kid: kid,
          ),
          const SizedBox(height: 16),
          SectionTitle(
            eyebrow: kid ? 'Hareketlerin' : 'Son işlemler',
            title: '${transactions.length} kayıt',
          ),
          const SizedBox(height: 8),
          if (transactions.isEmpty)
            const EmptyView(
              icon: Icons.receipt_long_outlined,
              title: 'Henüz işlem yok',
              body: 'Yukarıdaki formla ilk işlemini ekle.',
            )
          else
            for (final tx in transactions)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: tx.type == 'income'
                        ? Theme.of(context)
                            .colorScheme
                            .primary
                            .withValues(alpha: 0.15)
                        : Theme.of(context)
                            .colorScheme
                            .error
                            .withValues(alpha: 0.12),
                    child: Icon(
                      tx.type == 'income'
                          ? Icons.arrow_downward
                          : Icons.arrow_upward,
                      size: 18,
                      color: tx.type == 'income'
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.error,
                    ),
                  ),
                  title: Text(
                    tx.merchant ??
                        tx.description ??
                        (tx.type == 'income' ? 'Gelir' : 'Gider'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${_categoryName(tx.categoryId)} · ${formatDateTR(tx.occurredAt)}${tx.source == 'receipt_ocr' ? ' · Fiş' : ''}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MoneyText(
                        tx.amount,
                        type: tx.type,
                        signed: true,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (value) async {
                          if (value == 'edit') {
                            await showDialog<void>(
                              context: context,
                              builder: (_) => _EditTransactionDialog(
                                transaction: tx,
                                categories: categories,
                                onSaved: onChanged,
                              ),
                            );
                          } else if (value == 'delete') {
                            // ignore: use_build_context_synchronously
                            await _delete(context, tx);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                              value: 'edit',
                              child: Text('Düzenle')),
                          PopupMenuItem(
                              value: 'delete',
                              child: Text('Sil')),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _OneTimeForm extends StatefulWidget {
  const _OneTimeForm({
    required this.categories,
    required this.transactions,
    required this.onSaved,
    required this.kid,
  });

  final List<Category> categories;
  final List<Transaction> transactions;
  final Future<void> Function() onSaved;
  final bool kid;

  @override
  State<_OneTimeForm> createState() => _OneTimeFormState();
}

class _OneTimeFormState extends State<_OneTimeForm> {
  String _type = 'expense';
  final _amount = TextEditingController();
  final _merchant = TextEditingController();
  final _description = TextEditingController();
  final _categoryQuery = TextEditingController();
  String? _categoryId;
  DateTime _date = DateTime.now();
  bool _busy = false;
  bool _expanded = false;

  @override
  void dispose() {
    _amount.dispose();
    _merchant.dispose();
    _description.dispose();
    _categoryQuery.dispose();
    super.dispose();
  }

  List<String> get _merchantSuggestions {
    final seen = <String>{};
    for (final tx in widget.transactions) {
      final merchant = tx.merchant;
      if (merchant != null && merchant.trim().isNotEmpty) {
        seen.add(merchant.trim());
      }
      if (seen.length >= 8) break;
    }
    return seen.toList();
  }

  Future<void> _submit() async {
    final normalized = parseMoneyInput(_amount.text);
    if (normalized == null) {
      showSnack(context, 'Tutarı kontrol eder misin? (örn. 1.250,50)',
          error: true);
      return;
    }
    if (_merchant.text.trim().isEmpty) {
      showSnack(context, 'Nereden/nereden aldığını yaz.', error: true);
      return;
    }
    // Inline category creation (web behavior): typed name ≥2 chars.
    String? categoryId = _categoryId;
    final typed = _categoryQuery.text.trim();
    if (categoryId == null && typed.length >= 2) {
      setState(() => _busy = true);
      try {
        final created = await context
            .read<AuthStore>()
            .api
            .createCategory(typed);
        categoryId = created.id;
      } on ApiError catch (e) {
        if (mounted) showSnack(context, e.message, error: true);
        setState(() => _busy = false);
        return;
      }
    }
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await context.read<AuthStore>().api.createTransaction({
        'amount': normalized,
        'type': _type,
        'category_id': categoryId,
        'merchant': _merchant.text.trim(),
        'description': _description.text.trim().isEmpty
            ? null
            : _description.text.trim(),
        'occurred_at': _date.toUtc().toIso8601String(),
      });
      if (mounted) {
        showSnack(context, 'İşlem kaydedildi.');
        _amount.clear();
        _merchant.clear();
        _description.clear();
        _categoryQuery.clear();
        setState(() => _categoryId = null);
      }
      await widget.onSaved();
    } on ApiError catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final options = categoriesForType(widget.categories, _type);
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: SectionTitle(
                  eyebrow: widget.kid ? 'Yeni hareket' : 'Yeni işlem',
                  title: _type == 'expense' ? 'Gider ekle' : 'Gelir ekle',
                ),
              ),
              IconButton(
                icon: Icon(
                    _expanded ? Icons.expand_less : Icons.expand_more),
                onPressed: () =>
                    setState(() => _expanded = !_expanded),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                  value: 'expense',
                  label: Text('Gider'),
                  icon: Icon(Icons.arrow_upward, size: 16)),
              ButtonSegment(
                  value: 'income',
                  label: Text('Gelir'),
                  icon: Icon(Icons.arrow_downward, size: 16)),
            ],
            selected: {_type},
            onSelectionChanged: (values) => setState(() {
              _type = values.first;
              _categoryId = null;
              _categoryQuery.clear();
            }),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _amount,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Tutar (₺) — örn. 1.250,50',
              prefixIcon: Icon(Icons.payments_outlined),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _merchant,
            decoration: const InputDecoration(
              labelText: 'Nereden? (market, kişi…)',
              prefixIcon: Icon(Icons.store_outlined),
            ),
          ),
          if (_merchantSuggestions.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                for (final suggestion in _merchantSuggestions)
                  ActionChip(
                    label: Text(suggestion,
                        style: const TextStyle(fontSize: 12)),
                    onPressed: () =>
                        setState(() => _merchant.text = suggestion),
                  ),
              ],
            ),
          ],
          if (_expanded) ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _categoryId,
              decoration: const InputDecoration(
                labelText: 'Kategori',
                prefixIcon: Icon(Icons.category_outlined),
              ),
              items: [
                const DropdownMenuItem(child: Text('Kategori yok')),
                for (final category in options)
                  DropdownMenuItem(
                    value: category.id,
                    child: Text(category.name),
                  ),
              ],
              onChanged: (value) =>
                  setState(() => _categoryId = value),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _categoryQuery,
              decoration: const InputDecoration(
                labelText: 'veya yeni kategori adı yaz (2+ harf)',
                prefixIcon: Icon(Icons.add_box_outlined),
              ),
              onChanged: (_) {
                if (_categoryId != null) {
                  setState(() => _categoryId = null);
                }
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _description,
              decoration: const InputDecoration(
                labelText: 'Açıklama (isteğe bağlı)',
                prefixIcon: Icon(Icons.notes_outlined),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now().add(
                    const Duration(days: 1),
                  ),
                  helpText: 'İşlem tarihi',
                );
                if (picked != null) setState(() => _date = picked);
              },
              icon: const Icon(Icons.calendar_today_outlined),
              label: Text('Tarih: ${formatPickedDate(_date)}'),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Kaydet'),
          ),
        ],
      ),
    );
  }
}

class _EditTransactionDialog extends StatefulWidget {
  const _EditTransactionDialog({
    required this.transaction,
    required this.categories,
    required this.onSaved,
  });

  final Transaction transaction;
  final List<Category> categories;
  final Future<void> Function() onSaved;

  @override
  State<_EditTransactionDialog> createState() =>
      _EditTransactionDialogState();
}

class _EditTransactionDialogState extends State<_EditTransactionDialog> {
  late final TextEditingController _amount;
  late final TextEditingController _merchant;
  late final TextEditingController _description;
  String? _categoryId;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(
        text: widget.transaction.amount.replaceAll('.', ','));
    _merchant =
        TextEditingController(text: widget.transaction.merchant ?? '');
    _description =
        TextEditingController(text: widget.transaction.description ?? '');
    _categoryId = widget.transaction.categoryId;
  }

  @override
  void dispose() {
    _amount.dispose();
    _merchant.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final normalized = parseMoneyInput(_amount.text);
    if (normalized == null) {
      showSnack(context, 'Tutarı kontrol eder misin?', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await context.read<AuthStore>().api.updateTransaction(
        widget.transaction.id,
        {
          'amount': normalized,
          'merchant': _merchant.text.trim().isEmpty
              ? null
              : _merchant.text.trim(),
          'description': _description.text.trim().isEmpty
              ? null
              : _description.text.trim(),
          'category_id': _categoryId,
        },
      );
      await widget.onSaved();
      if (mounted) Navigator.of(context).pop();
    } on ApiError catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('İşlemi düzenle'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _amount,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration:
                  const InputDecoration(labelText: 'Tutar (₺)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _merchant,
              decoration: const InputDecoration(labelText: 'Nereden?'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _categoryId,
              decoration:
                  const InputDecoration(labelText: 'Kategori'),
              items: [
                const DropdownMenuItem(child: Text('Kategori yok')),
                for (final category in widget.categories)
                  DropdownMenuItem(
                    value: category.id,
                    child: Text(category.name),
                  ),
              ],
              onChanged: (value) =>
                  setState(() => _categoryId = value),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _description,
              decoration:
                  const InputDecoration(labelText: 'Açıklama'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: const Text('Kaydet'),
        ),
      ],
    );
  }
}

// --- Receipt pane -----------------------------------------------------------

class _ReceiptPane extends StatelessWidget {
  const _ReceiptPane({required this.categories, required this.onChanged});

  final List<Category> categories;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ReceiptUploader(categories: categories, onSaved: onChanged),
      ],
    );
  }
}

// --- Recurring pane ----------------------------------------------------------

class _RecurringPane extends StatelessWidget {
  const _RecurringPane({
    required this.subscriptions,
    required this.categories,
    required this.transactions,
    required this.onChanged,
  });

  final List<Subscription> subscriptions;
  final List<Category> categories;
  final List<Transaction> transactions;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    var monthlyNet = 0;
    for (final sub in subscriptions) {
      if (!sub.isActive) continue;
      final monthly = amountToKurus(sub.monthlyEquivalent);
      monthlyNet += sub.type == 'income' ? monthly : -monthly;
    }
    return RefreshIndicator(
      onRefresh: onChanged,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _RecurringForm(categories: categories, onSaved: onChanged),
          const SizedBox(height: 16),
          LedgerCard(
            child: Row(
              children: [
                const Icon(Icons.autorenew),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('Aylık tekrarlayan net',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
                Text(
                  formatKurus(monthlyNet),
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 16),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionTitle(
            eyebrow: 'Abonelikler',
            title: '${subscriptions.length} kayıt',
          ),
          const SizedBox(height: 8),
          if (subscriptions.isEmpty)
            const EmptyView(
              icon: Icons.subscriptions_outlined,
              title: 'Tekrarlayan ödemen yok',
              body: 'Yukarıdaki formla ilk aboneliğini ekle.',
            )
          else
            for (final sub in subscriptions)
              _SubscriptionTile(
                subscription: sub,
                categories: categories,
                transactions: transactions,
                onChanged: onChanged,
              ),
        ],
      ),
    );
  }
}

class _RecurringForm extends StatefulWidget {
  const _RecurringForm({required this.categories, required this.onSaved});

  final List<Category> categories;
  final Future<void> Function() onSaved;

  @override
  State<_RecurringForm> createState() => _RecurringFormState();
}

class _RecurringFormState extends State<_RecurringForm> {
  final _name = TextEditingController();
  final _merchant = TextEditingController();
  final _amount = TextEditingController();
  String _type = 'expense';
  String _cycle = 'monthly';
  final _interval = TextEditingController(text: '1');
  String _unit = 'month';
  String? _categoryId;
  DateTime? _nextDate;
  bool _busy = false;
  bool _expanded = false;

  static const _cycles = {
    'weekly': 'Haftalık',
    'monthly': 'Aylık',
    'yearly': 'Yıllık',
    'custom': 'Özel',
  };
  static const _units = {
    'day': 'Gün',
    'week': 'Hafta',
    'month': 'Ay',
    'year': 'Yıl',
  };

  @override
  void dispose() {
    _name.dispose();
    _merchant.dispose();
    _amount.dispose();
    _interval.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_name.text.trim().length < 2) {
      showSnack(context, 'Abonelik adını yaz (en az 2 harf).',
          error: true);
      return;
    }
    final normalized = parseMoneyInput(_amount.text);
    if (normalized == null) {
      showSnack(context, 'Tutarı kontrol eder misin?', error: true);
      return;
    }
    if (_merchant.text.trim().isEmpty) {
      showSnack(context, 'Ödeme yapılan yeri yaz.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await context.read<AuthStore>().api.createSubscription({
        'name': _name.text.trim(),
        'merchant': _merchant.text.trim(),
        'amount': normalized,
        'type': _type,
        'billing_cycle': _cycle,
        if (_cycle == 'custom')
          'recurrence_interval': int.tryParse(_interval.text) ?? 1,
        if (_cycle == 'custom') 'recurrence_unit': _unit,
        'category_id': _categoryId,
        if (_nextDate != null)
          'next_billing_date':
              '${_nextDate!.year}-${_nextDate!.month.toString().padLeft(2, '0')}-${_nextDate!.day.toString().padLeft(2, '0')}',
        'is_active': true,
      });
      if (mounted) {
        showSnack(context, 'Tekrarlayan ödeme kaydedildi.');
        _name.clear();
        _merchant.clear();
        _amount.clear();
      }
      await widget.onSaved();
    } on ApiError catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: SectionTitle(
                    eyebrow: 'Yeni abonelik',
                    title: 'Tekrarlayan ödeme ekle'),
              ),
              IconButton(
                icon: Icon(
                    _expanded ? Icons.expand_less : Icons.expand_more),
                onPressed: () =>
                    setState(() => _expanded = !_expanded),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'expense', label: Text('Gider')),
              ButtonSegment(value: 'income', label: Text('Gelir')),
            ],
            selected: {_type},
            onSelectionChanged: (values) =>
                setState(() => _type = values.first),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'Ad (örn. Netflix)',
              prefixIcon: Icon(Icons.subscriptions_outlined),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _amount,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Tutar (₺)',
              prefixIcon: Icon(Icons.payments_outlined),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _merchant,
            decoration: const InputDecoration(
              labelText: 'Ödeme yapılan yer',
              prefixIcon: Icon(Icons.store_outlined),
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _cycle,
            decoration: const InputDecoration(
              labelText: 'Tekrar sıklığı',
              prefixIcon: Icon(Icons.repeat),
            ),
            items: [
              for (final entry in _cycles.entries)
                DropdownMenuItem(
                  value: entry.key,
                  child: Text(entry.value),
                ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _cycle = value);
            },
          ),
          if (_cycle == 'custom') ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _interval,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Her kaç?'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _unit,
                    decoration: const InputDecoration(
                        labelText: 'Birim'),
                    items: [
                      for (final entry in _units.entries)
                        DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _unit = value);
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
          if (_expanded) ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _categoryId,
              decoration: const InputDecoration(
                labelText: 'Kategori',
                prefixIcon: Icon(Icons.category_outlined),
              ),
              items: [
                const DropdownMenuItem(child: Text('Kategori yok')),
                for (final category in widget.categories)
                  DropdownMenuItem(
                    value: category.id,
                    child: Text(category.name),
                  ),
              ],
              onChanged: (value) =>
                  setState(() => _categoryId = value),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _nextDate ??
                      DateTime.now().add(const Duration(days: 30)),
                  firstDate: DateTime.now(),
                  lastDate:
                      DateTime.now().add(const Duration(days: 3650)),
                  helpText: 'Sonraki ödeme tarihi',
                );
                if (picked != null) {
                  setState(() => _nextDate = picked);
                }
              },
              icon: const Icon(Icons.event_outlined),
              label: Text(_nextDate == null
                  ? 'Sonraki ödeme (isteğe bağlı)'
                  : 'Sonraki: ${formatPickedDate(_nextDate!)}'),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Kaydet'),
          ),
        ],
      ),
    );
  }
}

class _SubscriptionTile extends StatelessWidget {
  const _SubscriptionTile({
    required this.subscription,
    required this.categories,
    required this.transactions,
    required this.onChanged,
  });

  final Subscription subscription;
  final List<Category> categories;
  final List<Transaction> transactions;
  final Future<void> Function() onChanged;

  String _categoryName(String? id) {
    if (id == null) return '';
    for (final category in categories) {
      if (category.id == id) return category.name;
    }
    return '';
  }

  /// Payment history linking (port of `recurring-analysis.ts`):
  /// exact subscription_id FK match preferred, else fuzzy.
  List<Transaction> _history() {
    final exact = transactions
        .where((t) => t.subscriptionId == subscription.id)
        .toList();
    if (exact.isNotEmpty) {
      exact.sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
      return exact;
    }
    final name = subscription.name.toLowerCase();
    final merchant = (subscription.merchant ?? '').toLowerCase();
    final fuzzy = transactions.where((t) {
      if (t.type != subscription.type) return false;
      final txMerchant = (t.merchant ?? '').toLowerCase();
      final txDesc = (t.description ?? '').toLowerCase();
      if (t.source == 'recurring') {
        if (name.isNotEmpty &&
            (txMerchant.contains(name) ||
                txDesc.contains(name))) {
          return true;
        }
      }
      if (merchant.isNotEmpty && txMerchant.contains(merchant)) {
        return true;
      }
      return amountToKurus(t.amount) ==
          amountToKurus(subscription.amount);
    }).toList();
    fuzzy.sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    return fuzzy;
  }

  Future<void> _toggle(BuildContext context, bool value) async {
    try {
      await context
          .read<AuthStore>()
          .api
          .updateSubscription(subscription.id, {'is_active': value});
      await onChanged();
    } on ApiError catch (e) {
      // ignore: use_build_context_synchronously
      showSnack(context, e.message, error: true);
    }
  }

  Future<void> _delete(BuildContext context) async {
    final confirmed = await confirmDelete(
      context,
      title: 'Abonelik silinsin mi?',
      body: '${subscription.name} — ${formatAmount(subscription.amount)}',
    );
    if (!confirmed) return;
    try {
      // ignore: use_build_context_synchronously
      await context
          .read<AuthStore>()
          .api
          .deleteSubscription(subscription.id);
      await onChanged();
    } on ApiError catch (e) {
      // ignore: use_build_context_synchronously
      showSnack(context, e.message, error: true);
    }
  }

  void _openManage(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.92,
        builder: (context, controller) => _ManageSubscriptionSheet(
          subscription: subscription,
          categories: categories,
          history: _history(),
          onChanged: onChanged,
          scrollController: controller,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sub = subscription;
    final usage = sub.usageScore == null
        ? null
        : double.tryParse(sub.usageScore!.replaceAll(',', '.'));
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor:
              scheme.secondary.withValues(alpha: 0.6),
          child: Icon(
            sub.isActive ? Icons.autorenew : Icons.pause_outlined,
            size: 18,
            color: scheme.onSecondary,
          ),
        ),
        title: Text(sub.name,
            style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(
          [
            sub.recurrenceLabel,
            if (_categoryName(sub.categoryId).isNotEmpty)
              _categoryName(sub.categoryId),
            if (usage != null) 'Kullanım: %${usage.round()}',
            if (sub.detectedFromTransactions) 'Otomatik bulundu',
          ].join(' · '),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                MoneyText(sub.amount,
                    type: sub.type,
                    signed: true,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800)),
                Text(
                  sub.nextBillingDate == null
                      ? ''
                      : formatDateTR(sub.nextBillingDate!),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            Switch(
              value: sub.isActive,
              onChanged: (value) => _toggle(context, value),
            ),
          ],
        ),
        onTap: () => _openManage(context),
        onLongPress: () => _delete(context),
      ),
    );
  }
}

class _ManageSubscriptionSheet extends StatefulWidget {
  const _ManageSubscriptionSheet({
    required this.subscription,
    required this.categories,
    required this.history,
    required this.onChanged,
    required this.scrollController,
  });

  final Subscription subscription;
  final List<Category> categories;
  final List<Transaction> history;
  final Future<void> Function() onChanged;
  final ScrollController scrollController;

  @override
  State<_ManageSubscriptionSheet> createState() =>
      _ManageSubscriptionSheetState();
}

class _ManageSubscriptionSheetState
    extends State<_ManageSubscriptionSheet> {
  late final TextEditingController _name;
  late final TextEditingController _amount;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.subscription.name);
    _amount = TextEditingController(
        text: widget.subscription.amount.replaceAll('.', ','));
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final normalized = parseMoneyInput(_amount.text);
    if (normalized == null || _name.text.trim().length < 2) {
      showSnack(context, 'Adı ve tutarı kontrol eder misin?',
          error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await context.read<AuthStore>().api.updateSubscription(
        widget.subscription.id,
        {'name': _name.text.trim(), 'amount': normalized},
      );
      await widget.onChanged();
      if (mounted) Navigator.of(context).pop();
    } on ApiError catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await confirmDelete(
      context,
      title: 'Abonelik silinsin mi?',
      body: widget.subscription.name,
    );
    if (!confirmed) return;
    try {
      // ignore: use_build_context_synchronously
      await context
          .read<AuthStore>()
          .api
          .deleteSubscription(widget.subscription.id);
      await widget.onChanged();
      // ignore: use_build_context_synchronously
      Navigator.of(context).pop();
    } on ApiError catch (e) {
      // ignore: use_build_context_synchronously
      showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    var paidTotal = 0;
    for (final tx in widget.history) {
      paidTotal += amountToKurus(tx.amount);
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: ListView(
        controller: widget.scrollController,
        children: [
          Text(widget.subscription.name,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800)),
          Text(
            '${widget.subscription.recurrenceLabel} · Aylık karşılığı: ${formatAmount(widget.subscription.monthlyEquivalent)}',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Ad'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _amount,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Tutar (₺)'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: _busy ? null : _save,
                  child: const Text('Kaydet'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _delete,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Sil'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Ödeme geçmişi (${widget.history.length})',
              style: const TextStyle(fontWeight: FontWeight.w800)),
          Text('Toplam ödenen: ${formatKurus(paidTotal)}'),
          const SizedBox(height: 8),
          if (widget.history.isEmpty)
            const Text('Henüz eşleşen ödeme bulunamadı.')
          else
            for (final tx in widget.history.take(12))
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(tx.merchant ?? tx.description ?? 'Ödeme'),
                subtitle: Text(formatDateTR(tx.occurredAt)),
                trailing: MoneyText(tx.amount,
                    type: tx.type,
                    signed: true,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700)),
              ),
        ],
      ),
    );
  }
}
