import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_client.dart';
import '../../core/format/tl_format.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/ledger_widgets.dart';
import '../../models/models.dart' hide Subscription;
import '../../models/models.dart' as models;
import '../../state/app_state.dart';

/// İşlemler — transaction list + entry sheet (manual / recurring / receipt
/// OCR) + subscription management. Mobile counterpart of `/transactions`.
class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  List<Transaction>? _transactions;
  List<models.Subscription>? _subscriptions;
  List<Category>? _categories;
  bool _loadingSubs = false;
  String? _error;
  String _filter = 'all'; // all | income | expense

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final api = context.read<AppState>().api;
      final txs = await api.requestJson(
        '/api/transactions?limit=100',
        fromJson: (j) => (j as List)
            .map((e) => Transaction.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
      final cats = await api.requestJson(
        '/api/categories',
        fromJson: (j) => (j as List)
            .map((e) => Category.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
      if (mounted) {
        setState(() {
          _transactions = txs;
          _categories = cats;
        });
      }
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.detail);
    }
  }

  Future<void> _loadSubscriptions() async {
    if (_loadingSubs) return;
    setState(() => _loadingSubs = true);
    try {
      final subs = await context.read<AppState>().api.requestJson(
            '/api/subscriptions',
            fromJson: (j) => (j as List)
                .map((e) => models.Subscription.fromJson(
                    Map<String, dynamic>.from(e)))
                .toList(),
          );
      if (mounted) setState(() => _subscriptions = subs);
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.detail);
    } finally {
      if (mounted) setState(() => _loadingSubs = false);
    }
  }

  List<Transaction> get _filtered {
    final txs = _transactions ?? const <Transaction>[];
    if (_filter == 'all') return txs;
    return txs.where((t) => t.type == _filter).toList();
  }

  Future<void> _delete(Transaction tx) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('İşlemi sil'),
        content: Text('"${tx.displayLabel}" silinsin mi?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await context.read<AppState>().api.requestJson<void>(
            '/api/transactions/${tx.id}',
            method: 'DELETE',
            fromJson: (_) {},
          );
      _load();
    } on ApiError catch (e) {
      _toast(e.detail);
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickReceipt() async {
    // Camera or gallery — mirrors the web's two receipt entry points.
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Fotoğraf çek'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Galeriden seç'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    final file = await ImagePicker()
        .pickImage(source: source, maxWidth: 2048);
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      const SnackBar(content: Text('Fiş okunuyor, biraz sürebilir…')),
    );
    try {
      final candidate = await context.read<AppState>().api.upload(
            '/api/receipts/upload',
            fileField: 'file',
            bytes: bytes,
            filename: file.name,
            contentType: 'image/jpeg',
            parse: (j) =>
                ReceiptCandidate.fromJson(Map<String, dynamic>.from(j)),
          );
      if (!mounted) return;
      final saved = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        builder: (_) => ReceiptConfirmSheet(
          candidate: candidate,
          categories: _categories ?? const [],
        ),
      );
      if (saved == true) _load();
    } on ApiError catch (e) {
      _toast(e.detail);
    }
  }

  Future<void> _openEntrySheet() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => TransactionEntrySheet(
        categories: _categories ?? const [],
      ),
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.small(
            heroTag: 'receipt',
            onPressed: _pickReceipt,
            tooltip: 'Fiş yükle',
            child: const Icon(Icons.document_scanner_outlined),
          ),
          const SizedBox(height: 10),
          FloatingActionButton(
            heroTag: 'add',
            onPressed: _openEntrySheet,
            tooltip: 'İşlem ekle',
            child: const Icon(Icons.add),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'all', label: Text('Tümü')),
                      ButtonSegment(value: 'expense', label: Text('Gider')),
                      ButtonSegment(value: 'income', label: Text('Gelir')),
                    ],
                    selected: {_filter},
                    onSelectionChanged: (s) =>
                        setState(() => _filter = s.first),
                  ),
                ),
                IconButton(
                  onPressed: _loadSubscriptions,
                  icon: const Icon(Icons.autorenew_rounded),
                  tooltip: 'Abonelikler & tekrarlar',
                ),
              ],
            ),
          ),
          if (_subscriptions != null)
            _SubscriptionStrip(
              subscriptions: _subscriptions!,
              onChanged: () {
                _loadSubscriptions();
              },
              onClose: () => setState(() => _subscriptions = null),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(_error!,
                  style: TextStyle(color: palette.destructive)),
            ),
          Expanded(
            child: _transactions == null
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: _filtered.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 80),
                              EmptyLedger(
                                icon: Icons.receipt_long_outlined,
                                title: 'İşlem yok',
                                message:
                                    'Sağ alttaki + ile ekle veya fiş fotoğrafı yükle.',
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding:
                                const EdgeInsets.fromLTRB(16, 0, 16, 120),
                            itemCount: _filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, i) {
                              final tx = _filtered[i];
                              return Dismissible(
                                key: ValueKey(tx.id),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 18),
                                  decoration: BoxDecoration(
                                    color: palette.destructive
                                        .withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Icon(Icons.delete_outline,
                                      color: palette.destructive),
                                ),
                                confirmDismiss: (_) async {
                                  _delete(tx);
                                  return false;
                                },
                                child: LedgerCard(
                                  ledgerLines: false,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 11),
                                  onTap: () => _edit(tx),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              tx.displayLabel,
                                              maxLines: 1,
                                              overflow:
                                                  TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 14,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Row(
                                              children: [
                                                Text(
                                                  formatDateTimeTR(
                                                      tx.occurredAt),
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    color: palette
                                                        .mutedForeground,
                                                  ),
                                                ),
                                                if (tx.source ==
                                                    'receipt_ocr') ...[
                                                  const SizedBox(width: 6),
                                                  const StampLabel(
                                                    'Fiş',
                                                    fontSize: 8.5,
                                                  ),
                                                ] else if (tx.source ==
                                                    'recurring') ...[
                                                  const SizedBox(width: 6),
                                                  const StampLabel(
                                                    'Tekrar',
                                                    fontSize: 8.5,
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      MoneyText(
                                        tx.amount,
                                        type: tx.type,
                                        signAware: true,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _edit(Transaction tx) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => TransactionEntrySheet(
        categories: _categories ?? const [],
        existing: tx,
      ),
    );
    if (saved == true) _load();
  }
}

// ---------------------------------------------------------------------------
// Entry sheet — create / edit transaction, manual or recurring
// ---------------------------------------------------------------------------

class TransactionEntrySheet extends StatefulWidget {
  const TransactionEntrySheet({
    super.key,
    required this.categories,
    this.existing,
  });

  final List<Category> categories;
  final Transaction? existing;

  @override
  State<TransactionEntrySheet> createState() => _TransactionEntrySheetState();
}

class _TransactionEntrySheetState extends State<TransactionEntrySheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount =
      TextEditingController(text: widget.existing?.amount ?? '');
  late final TextEditingController _description =
      TextEditingController(text: widget.existing?.description ?? '');
  late final TextEditingController _merchant =
      TextEditingController(text: widget.existing?.merchant ?? '');
  late String _type = widget.existing?.type ?? 'expense';
  String? _categoryId;
  bool _recurring = false;
  int _interval = 1;
  String _unit = 'month';
  DateTime _occurredAt = DateTime.now();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.existing?.categoryId;
    final raw = widget.existing?.occurredAt;
    if (raw != null) {
      _occurredAt = DateTime.tryParse(raw) ?? DateTime.now();
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    _merchant.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final body = <String, dynamic>{
      'amount': _amount.text.replaceAll(',', '.').trim(),
      'type': _type,
      'description': _description.text.trim().isEmpty
          ? null
          : _description.text.trim(),
      'merchant':
          _merchant.text.trim().isEmpty ? null : _merchant.text.trim(),
      'category_id': _categoryId,
      'occurred_at': _occurredAt.toIso8601String(),
    };
    try {
      final api = context.read<AppState>().api;
      if (widget.existing != null) {
        await api.requestJson<void>(
          '/api/transactions/${widget.existing!.id}',
          method: 'PATCH',
          body: body,
          fromJson: (_) {},
        );
      } else {
        await api.requestJson<void>(
          '/api/transactions',
          method: 'POST',
          body: body,
          fromJson: (_) {},
        );
        // Recurrence lives in /api/subscriptions — the materializer writes
        // future occurrences as transactions when they come due. The entry
        // just saved covers the first occurrence, so billing starts at the
        // next period (same flow as the web's recurring entry mode).
        if (_recurring) {
          await api.requestJson<void>(
            '/api/subscriptions',
            method: 'POST',
            body: _subscriptionBody(),
            fromJson: (_) {},
          );
        }
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiError catch (e) {
      setState(() => _error = e.detail);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// POST /api/subscriptions payload for a recurring entry.
  Map<String, dynamic> _subscriptionBody() {
    final merchant = _merchant.text.trim();
    final description = _description.text.trim();
    final cycle = switch ((_interval, _unit)) {
      (1, 'week') => 'weekly',
      (1, 'month') => 'monthly',
      (1, 'year') => 'yearly',
      _ => 'custom',
    };
    return {
      'name': merchant.isNotEmpty
          ? merchant
          : description.isNotEmpty
              ? description
              : 'Tekrarlayan işlem',
      'merchant': merchant.isEmpty ? null : merchant,
      'amount': _amount.text.replaceAll(',', '.').trim(),
      'type': _type,
      'billing_cycle': cycle,
      'recurrence_interval': cycle == 'custom' ? _interval : null,
      'recurrence_unit': cycle == 'custom' ? _unit : null,
      'next_billing_date': _dateKey(_nextBillingDate()),
      'category_id': _categoryId,
      'is_active': true,
    };
  }

  DateTime _nextBillingDate() {
    switch (_unit) {
      case 'day':
        return _occurredAt.add(Duration(days: _interval));
      case 'week':
        return _occurredAt.add(Duration(days: 7 * _interval));
      case 'year':
        return _addMonths(_occurredAt, 12 * _interval);
      default:
        return _addMonths(_occurredAt, _interval);
    }
  }

  /// Month arithmetic with day clamping, same rule as the backend's
  /// `add_months` (e.g. Jan 31 + 1 month → Feb 28/29).
  static DateTime _addMonths(DateTime from, int months) {
    final monthIndex = from.month - 1 + months;
    final year = from.year + monthIndex ~/ 12;
    final month = monthIndex % 12 + 1;
    final lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, from.day > lastDay ? lastDay : from.day);
  }

  static String _dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final cats = widget.categories;
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              StampLabel(
                widget.existing != null ? 'İşlemi Düzenle' : 'Yeni İşlem',
              ),
              const SizedBox(height: 14),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'expense',
                    label: Text('Gider'),
                    icon: Icon(Icons.south_west_rounded),
                  ),
                  ButtonSegment(
                    value: 'income',
                    label: Text('Gelir'),
                    icon: Icon(Icons.north_east_rounded),
                  ),
                ],
                selected: {_type},
                onSelectionChanged: (s) =>
                    setState(() => _type = s.first),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amount,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Tutar (₺)',
                  hintText: '125,50',
                ),
                validator: (v) {
                  final parsed =
                      double.tryParse((v ?? '').replaceAll(',', '.'));
                  if (parsed == null || parsed <= 0) {
                    return 'Geçerli bir tutar gir.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _description,
                decoration: const InputDecoration(labelText: 'Açıklama'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _merchant,
                decoration:
                    const InputDecoration(labelText: 'İşyeri (isteğe bağlı)'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: _categoryId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Kategori yok'),
                  ),
                  for (final c in cats)
                    DropdownMenuItem<String?>(
                      value: c.id,
                      child: Text(
                        '${c.icon ?? ''} ${c.name}'.trim(),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _categoryId = v),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Tarih'),
                subtitle: Text(
                    '${_occurredAt.day.toString().padLeft(2, '0')}.${_occurredAt.month.toString().padLeft(2, '0')}.${_occurredAt.year}'),
                trailing: const Icon(Icons.calendar_today_outlined),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _occurredAt,
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now()
                        .add(const Duration(days: 365)),
                    locale: const Locale('tr', 'TR'),
                  );
                  if (picked != null) {
                    setState(() => _occurredAt = DateTime(
                        picked.year,
                        picked.month,
                        picked.day,
                        _occurredAt.hour,
                        _occurredAt.minute));
                  }
                },
              ),
              if (widget.existing == null) ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tekrarlayan işlem'),
                  value: _recurring,
                  onChanged: (v) => setState(() => _recurring = v),
                ),
                if (_recurring)
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: _interval,
                          decoration:
                              const InputDecoration(labelText: 'Sıklık'),
                          items: const [
                            DropdownMenuItem(value: 1, child: Text('Her')),
                            DropdownMenuItem(
                                value: 2, child: Text('Her 2')),
                            DropdownMenuItem(
                                value: 3, child: Text('Her 3')),
                            DropdownMenuItem(
                                value: 6, child: Text('Her 6')),
                          ],
                          onChanged: (v) =>
                              setState(() => _interval = v ?? 1),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _unit,
                          decoration:
                              const InputDecoration(labelText: 'Birim'),
                          items: const [
                            DropdownMenuItem(
                                value: 'day', child: Text('gün')),
                            DropdownMenuItem(
                                value: 'week', child: Text('hafta')),
                            DropdownMenuItem(
                                value: 'month', child: Text('ay')),
                            DropdownMenuItem(
                                value: 'year', child: Text('yıl')),
                          ],
                          onChanged: (v) =>
                              setState(() => _unit = v ?? 'month'),
                        ),
                      ),
                    ],
                  ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!,
                    style: TextStyle(color: palette.destructive)),
              ],
              const SizedBox(height: 14),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child:
                            CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(widget.existing != null ? 'Güncelle' : 'Kaydet'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Receipt OCR confirmation — mirrors the web's ReceiptConfirm dialog
// ---------------------------------------------------------------------------

class ReceiptConfirmSheet extends StatefulWidget {
  const ReceiptConfirmSheet({
    super.key,
    required this.candidate,
    required this.categories,
  });

  final ReceiptCandidate candidate;
  final List<Category> categories;

  @override
  State<ReceiptConfirmSheet> createState() => _ReceiptConfirmSheetState();
}

class _ReceiptConfirmSheetState extends State<ReceiptConfirmSheet> {
  late final TextEditingController _amount =
      TextEditingController(text: widget.candidate.amount);
  late final TextEditingController _merchant =
      TextEditingController(text: widget.candidate.merchant ?? '');
  late final TextEditingController _description =
      TextEditingController(text: widget.candidate.description);
  String? _categoryId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.candidate.categoryId;
  }

  Future<void> _confirm() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<AppState>().api.requestJson<void>(
            '/api/transactions',
            method: 'POST',
            body: {
              'amount': _amount.text.replaceAll(',', '.'),
              'type': 'expense',
              'description': _description.text.trim(),
              'merchant': _merchant.text.trim().isEmpty
                  ? null
                  : _merchant.text.trim(),
              'category_id': _categoryId,
              'occurred_at': widget.candidate.occurredAt,
              'source': 'receipt_ocr',
              'receipt_image_url': widget.candidate.receiptImageUrl,
              'raw_ocr_data': widget.candidate.rawOcrData,
            },
            fromJson: (_) {},
          );
      if (mounted) Navigator.pop(context, true);
    } on ApiError catch (e) {
      setState(() => _error = e.detail);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final c = widget.candidate;
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const StampLabel('Fişi Kontrol Et'),
            const SizedBox(height: 12),
            if (c.items.isNotEmpty)
              LedgerCard(
                ledgerLines: false,
                color: palette.secondary.withValues(alpha: 0.3),
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Fiş kalemleri (güven: ${c.confidence})',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: palette.mutedForeground,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final item in c.items.take(8))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 1.5),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${item.name}'
                                '${item.quantity != null ? ' ×${item.quantity}' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                            if (item.amount != null)
                              Text(
                                formatAmount(item.amount!),
                                style: const TextStyle(fontSize: 12.5),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            TextField(
              controller: _merchant,
              decoration: const InputDecoration(labelText: 'İşyeri'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _amount,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Tutar (₺)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _description,
              decoration: const InputDecoration(labelText: 'Açıklama'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String?>(
              initialValue: _categoryId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: [
                const DropdownMenuItem<String?>(
                    value: null, child: Text('Kategori yok')),
                for (final cat in widget.categories)
                  DropdownMenuItem<String?>(
                    value: cat.id,
                    child: Text('${cat.icon ?? ''} ${cat.name}'.trim()),
                  ),
              ],
              onChanged: (v) => setState(() => _categoryId = v),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: palette.destructive)),
            ],
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _saving ? null : _confirm,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('İşlem olarak kaydet'),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Subscriptions / recurring strip
// ---------------------------------------------------------------------------

class _SubscriptionStrip extends StatelessWidget {
  const _SubscriptionStrip({
    required this.subscriptions,
    required this.onChanged,
    required this.onClose,
  });

  final List<models.Subscription> subscriptions;
  final VoidCallback onChanged;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final active = subscriptions.where((s) => s.isActive).toList();
    final monthlyTotal = active.fold<double>(
      0,
      (sum, s) =>
          sum +
          (s.isExpense
              ? (double.tryParse(s.monthlyEquivalent) ?? 0)
              : 0),
    );
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.secondary.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border.withValues(alpha: 0.8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Tekrarlar · ${active.length} aktif · '
                  '${formatAmount(monthlyTotal.toStringAsFixed(2))}/ay',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close, size: 18),
                onPressed: onClose,
              ),
            ],
          ),
          SizedBox(
            height: 92,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: active.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final sub = active[i];
                return Container(
                  width: 170,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: palette.card,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: palette.border.withValues(alpha: 0.8)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sub.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                      Text(
                        '${formatAmount(sub.amount)} · ${sub.recurrenceLabel}',
                        style: TextStyle(
                          fontSize: 11,
                          color: palette.mutedForeground,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              sub.isActive ? 'Aktif' : 'Duraklatıldı',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: sub.isActive
                                    ? palette.primary
                                    : palette.mutedForeground,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () async {
                              try {
                                await context
                                    .read<AppState>()
                                    .api
                                    .requestJson<void>(
                                      '/api/subscriptions/${sub.id}',
                                      method: 'PATCH',
                                      body: {'is_active': !sub.isActive},
                                      fromJson: (_) {},
                                    );
                                onChanged();
                              } on ApiError catch (e) {
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(e.detail)),
                                );
                              }
                            },
                            child: Icon(
                              sub.isActive
                                  ? Icons.pause_circle_outline
                                  : Icons.play_circle_outline,
                              size: 20,
                              color: palette.mutedForeground,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
