import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/api_client.dart';
import '../core/category_groups.dart';
import '../core/formatters.dart';
import '../core/recurring_analysis.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../widgets/ledger_widgets.dart';

// 1x1 valid PNG for simulator/demo fallback when camera/gallery is unavailable.
final Uint8List _sampleReceiptPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  String _mode = 'oneTime'; // "oneTime" | "recurring" | "receipt"
  bool _isSubmitting = false;
  String? _error;

  // One-time transaction form state
  TransactionType _txType = TransactionType.expense;
  final TextEditingController _txAmountCtrl = TextEditingController();
  final TextEditingController _txMerchantCtrl = TextEditingController();
  final TextEditingController _txDescCtrl = TextEditingController();
  final TextEditingController _newCategoryCtrl = TextEditingController();
  String? _selectedCategoryId;
  DateTime _txDate = DateTime.now();
  bool _showNewCategoryInput = false;

  // Recurring form state
  TransactionType _subType = TransactionType.expense;
  final TextEditingController _subNameCtrl = TextEditingController();
  final TextEditingController _subAmountCtrl = TextEditingController();
  final TextEditingController _subIntervalCtrl =
      TextEditingController(text: '1');
  BillingCycle _subCycle = BillingCycle.monthly;
  BillingUnit _subUnit = BillingUnit.month;
  DateTime _subNextDate = DateTime.now().add(const Duration(days: 7));
  String? _subCategoryId;

  // Receipt upload state
  bool _isUploadingReceipt = false;
  final ImagePicker _picker = ImagePicker();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = AppStateScope.of(context);
    if (appState.initialTransactionMode.isNotEmpty) {
      final requested = appState.initialTransactionMode;
      if (appState.isKid && requested == 'recurring') {
        _mode = 'oneTime';
      } else {
        _mode = requested;
      }
      appState.initialTransactionMode = '';
    }
  }

  @override
  void dispose() {
    _txAmountCtrl.dispose();
    _txMerchantCtrl.dispose();
    _txDescCtrl.dispose();
    _newCategoryCtrl.dispose();
    _subNameCtrl.dispose();
    _subAmountCtrl.dispose();
    _subIntervalCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitOneTimeTransaction() async {
    final appState = AppStateScope.of(context);
    final rawAmount = _txAmountCtrl.text;
    final merchant = _txMerchantCtrl.text.trim();
    if (!isValidPositiveMoneyInput(rawAmount)) {
      setState(() => _error = 'Geçerli bir tutar girer misin? (Örn. 245,50)');
      return;
    }
    if (merchant.isEmpty) {
      setState(() => _error = 'Satıcı veya kaynak alanı zorunludur.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      var categoryId = _selectedCategoryId;
      if (_showNewCategoryInput && _newCategoryCtrl.text.trim().isNotEmpty) {
        final createdCat = await appState.createCategory(
          name: _newCategoryCtrl.text.trim(),
        );
        categoryId = createdCat.id;
      }

      await appState.createTransaction(
        amount: normalizeMoneyInput(rawAmount),
        type: _txType,
        categoryId: categoryId,
        merchant: merchant,
        description: _txDescCtrl.text.trim().isEmpty
            ? null
            : _txDescCtrl.text.trim(),
        occurredAt: toUtcIsoFromDateAndTime(_txDate),
      );
      _txAmountCtrl.clear();
      _txMerchantCtrl.clear();
      _txDescCtrl.clear();
      _newCategoryCtrl.clear();
      setState(() => _showNewCategoryInput = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('İşlem deftere eklendi.')),
        );
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _error = err is ApiError ? err.detail : 'İşlem kaydedilemedi.';
        });
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _submitRecurringRecord() async {
    final appState = AppStateScope.of(context);
    final name = _subNameCtrl.text.trim();
    final rawAmount = _subAmountCtrl.text;
    if (name.length < 2) {
      setState(() => _error = 'Tekrarlayan kayıt adı en az 2 karakter olmalı.');
      return;
    }
    if (!isValidPositiveMoneyInput(rawAmount)) {
      setState(() => _error = 'Geçerli bir tutar girer misin?');
      return;
    }

    final interval =
        (int.tryParse(_subIntervalCtrl.text.trim()) ?? 1).clamp(1, 365);

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      await appState.createSubscription(
        name: name,
        type: _subType,
        amount: normalizeMoneyInput(rawAmount),
        billingCycle: _subCycle,
        billingInterval: _subCycle == BillingCycle.custom ? interval : 1,
        billingUnit:
            _subCycle == BillingCycle.custom ? _subUnit : BillingUnit.month,
        nextBillingDate: toDateInputString(_subNextDate),
        categoryId: _subCategoryId,
      );
      _subNameCtrl.clear();
      _subAmountCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tekrarlayan kayıt eklendi.')),
        );
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _error =
              err is ApiError ? err.detail : 'Tekrarlayan kayıt eklenemedi.';
        });
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _pickAndUploadReceipt(ImageSource? source) async {
    final appState = AppStateScope.of(context);
    setState(() {
      _isUploadingReceipt = true;
      _error = null;
    });

    try {
      Uint8List bytes;
      String filename;
      String mimeType = 'image/png';

      if (source != null) {
        final picked = await _picker.pickImage(
          source: source,
          maxWidth: 1800,
          imageQuality: 85,
        );
        if (picked == null) {
          setState(() => _isUploadingReceipt = false);
          return;
        }
        bytes = await picked.readAsBytes();
        filename = picked.name.isNotEmpty ? picked.name : 'fis.jpg';
        if (filename.toLowerCase().endsWith('.jpg') ||
            filename.toLowerCase().endsWith('.jpeg')) {
          mimeType = 'image/jpeg';
        } else if (filename.toLowerCase().endsWith('.webp')) {
          mimeType = 'image/webp';
        }
      } else {
        bytes = _sampleReceiptPngBytes;
        filename = 'migros-ornek-fis.png';
      }

      if (bytes.lengthInBytes > 5 * 1024 * 1024) {
        setState(() {
          _error = 'Fiş dosyası en fazla 5 MB olabilir.';
          _isUploadingReceipt = false;
        });
        return;
      }

      final uploaded = await appState.uploadReceipt(
        bytes: bytes,
        filename: filename,
        mimeType: mimeType,
      );
      if (!mounted) return;
      await _openReceiptConfirmDialog(uploaded);
    } catch (err) {
      if (mounted) {
        setState(() {
          _error = err is ApiError
              ? err.detail
              : 'Fiş yüklenemedi, tekrar dener misin?';
        });
      }
    } finally {
      if (mounted) setState(() => _isUploadingReceipt = false);
    }
  }

  Future<void> _openReceiptConfirmDialog(ReceiptItem receipt) async {
    final appState = AppStateScope.of(context);
    final expenseCategories = orderedCategoriesForSelect(
      appState.categories,
      TransactionType.expense,
      transactions: appState.transactions,
      subscriptions: appState.subscriptions,
      isKid: appState.isKid,
    );

    final merchantCtrl =
        TextEditingController(text: receipt.merchant ?? 'Market Fişi');
    final amountCtrl =
        TextEditingController(text: receipt.totalAmount ?? '150.00');
    var selectedCatId = receipt.suggestedCategoryId ??
        (expenseCategories.isNotEmpty ? expenseCategories.first.id : null);
    var selectedDate = receipt.occurredAt != null
        ? toIstanbulDateTime(receipt.occurredAt!)
        : DateTime.now();

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return AlertDialog(
              title: const Text('Fiş OCR Onayı'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: <Widget>[
                        StampLabel(
                          text:
                              'Güven: ${receipt.ocrConfidence != null ? '%${((double.tryParse(receipt.ocrConfidence!) ?? 0.9) * 100).round()}' : '%92'}',
                          icon: Icons.verified_outlined,
                        ),
                        if (receipt.suggestedCategoryName != null)
                          StampLabel(
                            text: 'Öneri: ${receipt.suggestedCategoryName}',
                            tilted: false,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: merchantCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Mağaza / Satıcı',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: amountCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Toplam Tutar (₺)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String?>(
                      initialValue: expenseCategories
                              .any((c) => c.id == selectedCatId)
                          ? selectedCatId
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Kategori / Zarf',
                      ),
                      items: expenseCategories
                          .map(
                            (cat) => DropdownMenuItem<String?>(
                              value: cat.id,
                              child: Text(cat.name),
                            ),
                          )
                          .toList(),
                      onChanged: (val) =>
                          setModalState(() => selectedCatId = val),
                    ),
                    const SizedBox(height: 10),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: selectedDate,
                          firstDate: DateTime(2020),
                          lastDate:
                              DateTime.now().add(const Duration(days: 30)),
                        );
                        if (picked != null) {
                          setModalState(() => selectedDate = picked);
                        }
                      },
                      child: InputDecorator(
                        decoration:
                            const InputDecoration(labelText: 'Fiş Tarihi'),
                        child: Text(
                          formatDateTR(toDateInputString(selectedDate)),
                        ),
                      ),
                    ),
                    if (receipt.items.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 12),
                      const SectionEyebrow('Okunan fiş kalemleri'),
                      const SizedBox(height: 6),
                      ...receipt.items.map(
                        (line) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  '${line.qty}x ${line.name}',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                              Text(
                                formatMoneyTR(line.price),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    appState.handoffToCoach(
                      message:
                          '${merchantCtrl.text.trim()} fişimde toplam ${formatMoneyTR(amountCtrl.text)} harcama var. Bu harcama bütçemi nasıl etkiler?',
                      source: 'receipt-confirm',
                      title: 'Fiş analizi',
                    );
                  },
                  child: const Text('Koça sor'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final amt = normalizeMoneyInput(amountCtrl.text);
                    if (!isValidPositiveMoneyInput(amt)) return;
                    final messenger = ScaffoldMessenger.of(context);
                    await appState.createTransaction(
                      amount: amt,
                      type: TransactionType.expense,
                      categoryId: selectedCatId,
                      merchant: merchantCtrl.text.trim().isEmpty
                          ? 'Fiş Harcaması'
                          : merchantCtrl.text.trim(),
                      description: 'Fiş OCR kaydı',
                      occurredAt: toUtcIsoFromDateAndTime(selectedDate),
                      source: TransactionSource.receipt,
                      receiptId: receipt.id,
                    );
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('Fiş onaylandı ve deftere işlendi.'),
                        ),
                      );
                    }
                  },
                  child: const Text('Onayla ve kaydet'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _openEditTransactionDialog(TransactionItem tx) async {
    final appState = AppStateScope.of(context);
    var type = tx.type;
    final amountCtrl = TextEditingController(text: tx.amount);
    final merchantCtrl = TextEditingController(text: tx.merchant ?? '');
    final descCtrl = TextEditingController(text: tx.description ?? '');
    var categoryId = tx.categoryId;
    var date = toIstanbulDateTime(tx.occurredAt);

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final cats = orderedCategoriesForSelect(
              appState.categories,
              type,
              transactions: appState.transactions,
              subscriptions: appState.subscriptions,
              isKid: appState.isKid,
            );
            return AlertDialog(
              title: const Text('İşlemi Düzenle'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: ChoiceChip(
                            label: const Text('Gider'),
                            selected: type == TransactionType.expense,
                            onSelected: (_) => setModalState(
                              () => type = TransactionType.expense,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ChoiceChip(
                            label: const Text('Gelir'),
                            selected: type == TransactionType.income,
                            onSelected: (_) => setModalState(
                              () => type = TransactionType.income,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: amountCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Tutar (₺)'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: merchantCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Satıcı / Kaynak',
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String?>(
                      initialValue:
                          cats.any((c) => c.id == categoryId) ? categoryId : null,
                      decoration: const InputDecoration(labelText: 'Kategori'),
                      items: cats
                          .map(
                            (c) => DropdownMenuItem<String?>(
                              value: c.id,
                              child: Text(c.name),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setModalState(() => categoryId = v),
                    ),
                    const SizedBox(height: 10),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: date,
                          firstDate: DateTime(2020),
                          lastDate:
                              DateTime.now().add(const Duration(days: 365)),
                        );
                        if (picked != null) {
                          setModalState(() => date = picked);
                        }
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(labelText: 'Tarih'),
                        child: Text(formatDateTR(toDateInputString(date))),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: descCtrl,
                      decoration: const InputDecoration(labelText: 'Not'),
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () async {
                    await appState.deleteTransaction(tx.id);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                  child: Text(
                    'Sil',
                    style: TextStyle(
                      color: LedgerPalette.of(context).destructive,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Vazgeç'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (!isValidPositiveMoneyInput(amountCtrl.text)) return;
                    await appState.updateTransaction(
                      tx.id,
                      amount: normalizeMoneyInput(amountCtrl.text),
                      type: type,
                      categoryId: categoryId,
                      merchant: merchantCtrl.text.trim(),
                      description: descCtrl.text.trim(),
                      occurredAt: toUtcIsoFromDateAndTime(date),
                    );
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                  child: const Text('Kaydet'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _openRecurringEditDialog(SubscriptionItem sub) async {
    final appState = AppStateScope.of(context);
    final nameCtrl = TextEditingController(text: sub.name);
    final amountCtrl = TextEditingController(text: sub.amount);
    var scopeMode = 'future'; // "future" | "single"

    final matchedHistory =
        matchRecurringTransactions(sub, appState.transactions);

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return AlertDialog(
              title: Text('${sub.name} Yönetimi'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const SectionEyebrow('Düzenleme kapsamı'),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: <Widget>[
                        ChoiceChip(
                          label: const Text('Gelecektekilerin tümü'),
                          selected: scopeMode == 'future',
                          onSelected: (_) =>
                              setModalState(() => scopeMode = 'future'),
                        ),
                        if (matchedHistory.isNotEmpty)
                          ChoiceChip(
                            label: const Text('Geçmiş tek kayıt'),
                            selected: scopeMode == 'single',
                            onSelected: (_) =>
                                setModalState(() => scopeMode = 'single'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: 'Kayıt adı'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: amountCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Tutar (₺)'),
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Vazgeç'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (!isValidPositiveMoneyInput(amountCtrl.text)) return;
                    final normalizedAmt = normalizeMoneyInput(amountCtrl.text);
                    if (scopeMode == 'single' && matchedHistory.isNotEmpty) {
                      final lastTx = matchedHistory.last;
                      await appState.updateTransaction(
                        lastTx.id,
                        amount: normalizedAmt,
                        merchant: nameCtrl.text.trim(),
                      );
                    } else {
                      await appState.updateSubscription(
                        sub.id,
                        <String, dynamic>{
                          'name': nameCtrl.text.trim(),
                          'amount': normalizedAmt,
                        },
                      );
                    }
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                  child: const Text('Güncelle'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final palette = LedgerPalette.of(context);
    final isKid = appState.isKid;

    final selectableCategories = orderedCategoriesForSelect(
      appState.categories,
      _txType,
      transactions: appState.transactions,
      subscriptions: appState.subscriptions,
      isKid: isKid,
    );
    if (_selectedCategoryId == null && selectableCategories.isNotEmpty) {
      _selectedCategoryId = selectableCategories.first.id;
    }

    final subCategories = orderedCategoriesForSelect(
      appState.categories,
      _subType,
      transactions: appState.transactions,
      subscriptions: appState.subscriptions,
      isKid: false,
    );
    if (_subCategoryId == null && subCategories.isNotEmpty) {
      _subCategoryId = subCategories.first.id;
    }

    return RefreshIndicator(
      onRefresh: appState.reloadAllData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: <Widget>[
          LedgerSheet(
            showBinderHoles: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                StampLabel(
                  text: isKid ? 'Kumbara hareketleri' : 'İşlem ve fiş defteri',
                  icon: Icons.edit_note_outlined,
                ),
                const SizedBox(height: 10),
                Text(
                  isKid
                      ? 'Harçlık ve harcamalarını deftere yaz'
                      : 'Tek seferlik işlem, tekrarlayan kayıt ve fiş OCR',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 12),
                // Mode selector
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _SegmentButton(
                        label: isKid ? 'Hareket' : 'Tek seferlik',
                        selected: _mode == 'oneTime',
                        onTap: () => setState(() => _mode = 'oneTime'),
                      ),
                    ),
                    if (!isKid) ...<Widget>[
                      const SizedBox(width: 6),
                      Expanded(
                        child: _SegmentButton(
                          label: 'Tekrarlayan',
                          selected: _mode == 'recurring',
                          onTap: () => setState(() => _mode = 'recurring'),
                        ),
                      ),
                    ],
                    const SizedBox(width: 6),
                    Expanded(
                      child: _SegmentButton(
                        label: 'Fiş tara',
                        selected: _mode == 'receipt',
                        onTap: () => setState(() => _mode = 'receipt'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (_error != null) ...<Widget>[
            const SizedBox(height: 12),
            ErrorBanner(
              message: _error!,
              onDismiss: () => setState(() => _error = null),
            ),
          ],

          const SizedBox(height: 14),
          if (_mode == 'oneTime')
            _buildOneTimeForm(context, appState, selectableCategories, isKid)
          else if (_mode == 'recurring' && !isKid)
            _buildRecurringForm(context, appState, subCategories)
          else
            _buildReceiptUploader(context, appState),

          // Recurring Subscriptions List (Adult Mode)
          if (!isKid && appState.subscriptions.isNotEmpty) ...<Widget>[
            const SizedBox(height: 18),
            _buildSubscriptionsSection(context, appState, palette),
          ],

          // Recent Transactions List
          const SizedBox(height: 18),
          _buildTransactionsListSection(context, appState, palette),
        ],
      ),
    );
  }

  Widget _buildOneTimeForm(
    BuildContext context,
    AppState appState,
    List<Category> selectableCategories,
    bool isKid,
  ) {
    final palette = LedgerPalette.of(context);
    return ReceiptTape(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SectionEyebrow('Yeni hareket kaydı'),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: ChoiceChip(
                  label: Text(isKid ? 'Harcama (Gider)' : 'Gider'),
                  selected: _txType == TransactionType.expense,
                  onSelected: (_) => setState(() {
                    _txType = TransactionType.expense;
                    _selectedCategoryId = null;
                  }),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  label: Text(isKid ? 'Harçlık / Gelir' : 'Gelir'),
                  selected: _txType == TransactionType.income,
                  onSelected: (_) => setState(() {
                    _txType = TransactionType.income;
                    _selectedCategoryId = null;
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _txAmountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Tutar (₺)',
              hintText: 'Örn. 185,50',
              prefixIcon: Icon(Icons.currency_lira, size: 18),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _txMerchantCtrl,
            decoration: InputDecoration(
              labelText: _txType == TransactionType.income
                  ? 'Gelir Kaynağı (Zorunlu)'
                  : 'Mağaza / Satıcı (Zorunlu)',
              hintText: _txType == TransactionType.income
                  ? 'Örn. Maaş, Harçlık, Burs'
                  : 'Örn. Migros, Kırtasiye, İETT',
              prefixIcon: const Icon(Icons.storefront_outlined, size: 18),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
            initialValue: selectableCategories
                    .any((c) => c.id == _selectedCategoryId)
                ? _selectedCategoryId
                : null,
            decoration: const InputDecoration(
              labelText: 'Kategori / Zarf',
              prefixIcon: Icon(Icons.folder_outlined, size: 18),
            ),
            items: selectableCategories
                .map(
                  (c) => DropdownMenuItem<String?>(
                    value: c.id,
                    child: Text(c.name),
                  ),
                )
                .toList(),
            onChanged: (val) => setState(() => _selectedCategoryId = val),
          ),
          if (!isKid) ...<Widget>[
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => setState(
                  () => _showNewCategoryInput = !_showNewCategoryInput,
                ),
                icon: Icon(
                  _showNewCategoryInput ? Icons.close : Icons.add,
                  size: 15,
                ),
                label: Text(
                  _showNewCategoryInput
                      ? 'Yeni kategoriden vazgeç'
                      : 'Yeni kategori oluştur',
                ),
              ),
            ),
            if (_showNewCategoryInput) ...<Widget>[
              TextField(
                controller: _newCategoryCtrl,
                decoration: const InputDecoration(
                  labelText: 'Yeni kategori adı',
                  hintText: 'Örn. Evcil Hayvan',
                ),
              ),
              const SizedBox(height: 10),
            ],
          ] else
            const SizedBox(height: 10),
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _txDate,
                firstDate: DateTime(2020),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (picked != null) {
                setState(() => _txDate = picked);
              }
            },
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'İşlem Tarihi',
                prefixIcon: Icon(Icons.calendar_today_outlined, size: 18),
              ),
              child: Text(
                formatDateTR(toDateInputString(_txDate)),
                style: TextStyle(
                  color: palette.foreground,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _txDescCtrl,
            decoration: const InputDecoration(
              labelText: 'Not (İsteğe bağlı)',
              hintText: 'Kısa açıklama',
              prefixIcon: Icon(Icons.notes_outlined, size: 18),
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: _isSubmitting ? null : _submitOneTimeTransaction,
            icon: const Icon(Icons.check_circle_outline, size: 18),
            label: Text(
              _isSubmitting ? 'Kaydediliyor...' : 'Deftere kaydet',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecurringForm(
    BuildContext context,
    AppState appState,
    List<Category> subCategories,
  ) {
    return ReceiptTape(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SectionEyebrow('Düzenli gelir / abonelik / fatura'),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: ChoiceChip(
                  label: const Text('Düzenli Gider'),
                  selected: _subType == TransactionType.expense,
                  onSelected: (_) => setState(() {
                    _subType = TransactionType.expense;
                    _subCategoryId = null;
                  }),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  label: const Text('Düzenli Gelir'),
                  selected: _subType == TransactionType.income,
                  onSelected: (_) => setState(() {
                    _subType = TransactionType.income;
                    _subCategoryId = null;
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _subNameCtrl,
            decoration: InputDecoration(
              labelText: _subType == TransactionType.income
                  ? 'Düzenli gelir adı'
                  : 'Abonelik veya fatura adı',
              hintText: _subType == TransactionType.income
                  ? 'Örn. Aylık Maaş, Kira Geliri'
                  : 'Örn. Netflix, Ev Kirası, İnternet',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _subAmountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Tutar (₺)',
              hintText: 'Örn. 229,90',
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<BillingCycle>(
            initialValue: _subCycle,
            decoration: const InputDecoration(labelText: 'Tekrar Sıklığı'),
            items: const <DropdownMenuItem<BillingCycle>>[
              DropdownMenuItem(
                value: BillingCycle.weekly,
                child: Text('Haftalık'),
              ),
              DropdownMenuItem(
                value: BillingCycle.monthly,
                child: Text('Aylık'),
              ),
              DropdownMenuItem(
                value: BillingCycle.yearly,
                child: Text('Yıllık'),
              ),
              DropdownMenuItem(
                value: BillingCycle.custom,
                child: Text('Özel aralık (Her X gün/hafta/ay/yıl)'),
              ),
            ],
            onChanged: (val) {
              if (val != null) setState(() => _subCycle = val);
            },
          ),
          if (_subCycle == BillingCycle.custom) ...<Widget>[
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _subIntervalCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Her kaç'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<BillingUnit>(
                    initialValue: _subUnit,
                    decoration: const InputDecoration(labelText: 'Birim'),
                    items: BillingUnit.values
                        .map(
                          (u) => DropdownMenuItem<BillingUnit>(
                            value: u,
                            child: Text(u.labelTR),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _subUnit = val);
                    },
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
            initialValue:
                subCategories.any((c) => c.id == _subCategoryId) ? _subCategoryId : null,
            decoration: const InputDecoration(labelText: 'Kategori'),
            items: subCategories
                .map(
                  (c) => DropdownMenuItem<String?>(
                    value: c.id,
                    child: Text(c.name),
                  ),
                )
                .toList(),
            onChanged: (val) => setState(() => _subCategoryId = val),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _subNextDate,
                firstDate: DateTime(2020),
                lastDate: DateTime.now().add(const Duration(days: 730)),
              );
              if (picked != null) setState(() => _subNextDate = picked);
            },
            child: InputDecorator(
              decoration:
                  const InputDecoration(labelText: 'Sonraki Ödeme / Tahsilat Tarihi'),
              child: Text(formatDateTR(toDateInputString(_subNextDate))),
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: _isSubmitting ? null : _submitRecurringRecord,
            icon: const Icon(Icons.autorenew, size: 18),
            label: Text(
              _isSubmitting
                  ? 'Ekleniyor...'
                  : 'Tekrarlayan kaydı başlat',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptUploader(BuildContext context, AppState appState) {
    final palette = LedgerPalette.of(context);
    return ReceiptTape(
      highlighted: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const StampLabel(
            text: 'Vision OCR Fiş Tarayıcı',
            icon: Icons.document_scanner_outlined,
          ),
          const SizedBox(height: 10),
          const Text(
            'Alışveriş fişini fotoğrafla, koç otomatik okusun',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(
            'JPG, PNG veya WEBP (en fazla 5 MB). Mağaza, tarih, kalemler ve kategori otomatik çıkarılır.',
            style: TextStyle(color: palette.mutedForeground, fontSize: 12.5),
          ),
          const SizedBox(height: 14),
          if (_isUploadingReceipt)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Column(
                  children: <Widget>[
                    CircularProgressIndicator(),
                    SizedBox(height: 10),
                    Text('Fiş okunuyor ve kategorize ediliyor...'),
                  ],
                ),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                ElevatedButton.icon(
                  onPressed: () => _pickAndUploadReceipt(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined, size: 18),
                  label: const Text('Kamera ile çek'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _pickAndUploadReceipt(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('Galeriden seç'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _pickAndUploadReceipt(null),
                  icon: const Icon(Icons.auto_awesome, size: 18),
                  label: const Text('Örnek fiş dene'),
                ),
              ],
            ),
          if (appState.receipts.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            const SectionEyebrow('Son taranan fişler'),
            const SizedBox(height: 8),
            ...appState.receipts.take(5).map((r) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _openReceiptConfirmDialog(r),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: palette.background.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: palette.border),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.receipt_outlined,
                          size: 18,
                          color: palette.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                r.merchant ?? 'Fiş Kaydı',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                '${formatDateTR(r.occurredAt ?? r.createdAt)} · ${r.suggestedCategoryName ?? 'Genel'}',
                                style: TextStyle(
                                  color: palette.mutedForeground,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          formatMoneyTR(r.totalAmount),
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildSubscriptionsSection(
    BuildContext context,
    AppState appState,
    LedgerPalette palette,
  ) {
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionEyebrow('Tekrarlayan kayıtlar ve abonelikler'),
          const SizedBox(height: 4),
          const Text(
            'Aylık düzenli gelir ve giderler',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 10),
          ...appState.subscriptions.map((sub) {
            final isIncome = sub.type == TransactionType.income;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: palette.background.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.border),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Flexible(
                                child: Text(
                                  sub.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              StampLabel(
                                text: sub.isActive ? 'Aktif' : 'Duraklatıldı',
                                color: sub.isActive
                                    ? palette.primary
                                    : palette.mutedForeground,
                                tilted: false,
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${cycleText(sub)} · Sonraki: ${formatDateTR(sub.nextBillingDate)}',
                            style: TextStyle(
                              color: palette.mutedForeground,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Text(
                          formatSignedAmount(
                            amount: sub.amount,
                            isExpense: !isIncome,
                          ),
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 13.5,
                            color: isIncome
                                ? palette.primary
                                : palette.foreground,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            IconButton(
                              tooltip: 'Düzenle',
                              onPressed: () => _openRecurringEditDialog(sub),
                              icon: const Icon(Icons.edit_outlined, size: 17),
                              visualDensity: VisualDensity.compact,
                            ),
                            IconButton(
                              tooltip: sub.isActive ? 'Duraklat' : 'Aktif et',
                              onPressed: () => appState.updateSubscription(
                                sub.id,
                                <String, dynamic>{'is_active': !sub.isActive},
                              ),
                              icon: Icon(
                                sub.isActive
                                    ? Icons.pause_circle_outline
                                    : Icons.play_circle_outline,
                                size: 18,
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                            IconButton(
                              tooltip: 'Sil',
                              onPressed: () =>
                                  appState.deleteSubscription(sub.id),
                              icon: Icon(
                                Icons.delete_outline,
                                size: 17,
                                color: palette.destructive,
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildTransactionsListSection(
    BuildContext context,
    AppState appState,
    LedgerPalette palette,
  ) {
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SectionEyebrow('Defter kayıtları'),
                  SizedBox(height: 3),
                  Text(
                    'Son işlemler',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                ],
              ),
              Text(
                '${appState.transactions.length} kayıt',
                style: TextStyle(
                  color: palette.mutedForeground,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (appState.transactions.isEmpty)
            Text(
              'Henüz kayıtlı bir işlem yok.',
              style: TextStyle(color: palette.mutedForeground, fontSize: 13),
            )
          else
            ...appState.transactions.take(30).map((tx) {
              final catName = tx.categoryId != null
                  ? (appState.categoryMap[tx.categoryId!]?.name ?? 'Genel')
                  : 'Genel';
              final isExpense = tx.type == TransactionType.expense;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _openEditTransactionDialog(tx),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: palette.background.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: palette.border),
                    ),
                    child: Row(
                      children: <Widget>[
                        CircleAvatar(
                          radius: 17,
                          backgroundColor: isExpense
                              ? palette.destructive.withValues(alpha: 0.12)
                              : palette.primary.withValues(alpha: 0.14),
                          child: Icon(
                            isExpense
                                ? Icons.south_east_rounded
                                : Icons.north_east_rounded,
                            size: 16,
                            color: isExpense
                                ? palette.destructive
                                : palette.primary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                tx.merchant ?? tx.description ?? catName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13.5,
                                ),
                              ),
                              Text(
                                '$catName · ${formatDateTR(tx.occurredAt)} · ${tx.source.labelTR}',
                                style: TextStyle(
                                  color: palette.mutedForeground,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          formatSignedAmount(
                            amount: tx.amount,
                            isExpense: isExpense,
                          ),
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 13.5,
                            color: isExpense
                                ? palette.foreground
                                : palette.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? palette.primary : palette.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? palette.primary : palette.border,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selected ? palette.primaryForeground : palette.foreground,
            fontWeight: FontWeight.w800,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }
}
