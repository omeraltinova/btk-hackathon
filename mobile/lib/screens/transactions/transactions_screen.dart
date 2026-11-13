// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/format/tl_format.dart';
import '../../core/theme/app_palette.dart';
import '../../models/category.dart';
import '../../models/subscription.dart';
import '../../models/transaction.dart';
import '../../state/app_state.dart';
import '../../widgets/forms.dart';
import '../../widgets/ledger.dart';
import '../../widgets/receipt_uploader.dart';
import '../../widgets/transaction_edit_sheet.dart';
import '../shell/shell_controller.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({
    super.key,
    required this.controller,
    required this.onOpenChat,
  });

  final ShellController controller;
  final VoidCallback onOpenChat;

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  bool _loading = true;
  String? _error;
  List<Transaction> _transactions = const [];
  List<Category> _categories = const [];
  List<Subscription> _subscriptions = const [];
  TransactionSummary? _summary;
  String _mode = 'one_time';
  int _seenBusVersion = -1;
  int _seenRequest = -1;
  String? _seenUser;
  bool _showAllTransactions = false;

  final _oneTimeFormKey = GlobalKey<FormState>();
  final _recurringFormKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _merchant = TextEditingController();
  final _description = TextEditingController();
  final _categoryName = TextEditingController();
  String _oneTimeType = 'expense';
  DateTime _occurredAt = TlFormat.nowIstanbul();
  bool _savingOneTime = false;
  String? _oneTimeError;

  final _recurringName = TextEditingController();
  final _recurringAmount = TextEditingController();
  final _recurringMerchant = TextEditingController();
  final _recurringCategory = TextEditingController();
  final _recurringInterval = TextEditingController(text: '1');
  String _recurringType = 'expense';
  String _recurringCycle = 'monthly';
  String _recurringUnit = 'month';
  DateTime? _nextBillingDate;
  bool _savingRecurring = false;
  String? _recurringError;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onShellRequest);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onShellRequest);
    _amount.dispose();
    _merchant.dispose();
    _description.dispose();
    _categoryName.dispose();
    _recurringName.dispose();
    _recurringAmount.dispose();
    _recurringMerchant.dispose();
    _recurringCategory.dispose();
    _recurringInterval.dispose();
    super.dispose();
  }

  void _onShellRequest() {
    if (widget.controller.transactionsRequest == _seenRequest) return;
    _seenRequest = widget.controller.transactionsRequest;
    final mode = widget.controller.transactionsMode;
    if (mode != null && mounted) {
      setState(() => _mode = mode);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bus = context.watch<RefreshBus>();
    final state = context.watch<AppState>();
    if (bus.version != _seenBusVersion ||
        state.effectiveUser?.id != _seenUser) {
      _seenBusVersion = bus.version;
      _seenUser = state.effectiveUser?.id;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    final state = context.read<AppState>();
    setState(() {
      if (_summary == null) _loading = true;
      _error = null;
    });
    try {
      try {
        await state.api.materializeRecurring();
      } catch (_) {
        // Non-fatal.
      }
      final txFuture = state.api.transactions();
      final categoriesFuture = state.api.categories();
      final subscriptionsFuture = state.api.subscriptions();
      final summaryFuture = state.api.summary();
      final transactions = await txFuture;
      final categories = await categoriesFuture;
      final subscriptions = await subscriptionsFuture;
      final summary = await summaryFuture;
      if (!mounted) return;
      setState(() {
        _transactions = transactions;
        _categories = categories;
        _subscriptions = subscriptions;
        _summary = summary;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'İşlemler yüklenemedi, tekrar dener misin?';
        _loading = false;
      });
    }
  }

  List<String> get _merchantSuggestions => [
    ..._transactions.map((t) => t.merchant ?? ''),
    ..._subscriptions.map((s) => s.merchant ?? s.name),
  ];

  List<Category> _categoriesForType(String type) {
    if (type == 'income') {
      return _categories.where((c) => c.budgetMonthly == null).toList();
    }
    return _categories
        .where(
          (c) =>
              c.budgetMonthly == null ||
              (double.tryParse(c.budgetMonthly!) ?? 0) > 0,
        )
        .toList();
  }

  Future<String?> _resolveCategory(String rawName, String type) async {
    final name = rawName.trim();
    if (name.isEmpty) return null;
    final visible = _categoriesForType(type);
    for (final category in visible) {
      if (TlFormat.trLower(category.name) == TlFormat.trLower(name)) {
        return category.id;
      }
    }
    // Reject a name that belongs to the other type (e.g. an open zarf for
    // income) instead of silently creating a duplicate.
    for (final category in _categories) {
      if (TlFormat.trLower(category.name) == TlFormat.trLower(name)) {
        throw ApiException(
          422,
          type == 'income'
              ? 'Bu kategori gider/zarf için ayrılmış; gelir için ayrı bir kategori seç.'
              : 'Bu kategori gelir için ayrılmış; gider için ayrı bir kategori seç.',
        );
      }
    }
    if (name.length < 2) {
      throw ApiException(422, 'Yeni kategori adı en az iki karakter olmalı.');
    }
    final created = await context.read<AppState>().api.createCategory(
      name: name,
    );
    return created.id;
  }

  Future<void> _submitOneTime() async {
    if (!(_oneTimeFormKey.currentState?.validate() ?? false)) return;
    final kurus = TlFormat.tryParseKurus(_amount.text);
    if (kurus == null || kurus <= 0) {
      setState(() => _oneTimeError = 'Tutarı 1250,50 biçiminde girer misin?');
      return;
    }
    setState(() {
      _savingOneTime = true;
      _oneTimeError = null;
    });
    try {
      final categoryId = await _resolveCategory(
        _categoryName.text,
        _oneTimeType,
      );
      await context.read<AppState>().api.createTransaction(
        TransactionCreateInput(
          amount: TlFormat.toApiAmount(kurus),
          type: _oneTimeType,
          categoryId: categoryId,
          merchant: _merchant.text.trim(),
          description: _description.text.trim().isEmpty
              ? null
              : _description.text.trim(),
          occurredAt: TlFormat.toApiTimestamp(_occurredAt),
        ),
      );
      if (!mounted) return;
      setState(() {
        _amount.clear();
        _merchant.clear();
        _description.clear();
        _categoryName.clear();
        _occurredAt = TlFormat.nowIstanbul();
        _savingOneTime = false;
      });
      showAppSnack(context, 'İşlem eklendi.');
      context.read<RefreshBus>().bump();
      await _load();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _oneTimeError = error.message;
        _savingOneTime = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _oneTimeError = 'İşlem eklenemedi, tekrar dener misin?';
        _savingOneTime = false;
      });
    }
  }

  Future<void> _submitRecurring() async {
    if (!(_recurringFormKey.currentState?.validate() ?? false)) return;
    final kurus = TlFormat.tryParseKurus(_recurringAmount.text);
    if (kurus == null || kurus <= 0) {
      setState(() => _recurringError = 'Tutarı 1250,50 biçiminde girer misin?');
      return;
    }
    setState(() {
      _savingRecurring = true;
      _recurringError = null;
    });
    try {
      final categoryId = await _resolveCategory(
        _recurringCategory.text,
        _recurringType,
      );
      await context.read<AppState>().api.createSubscription(
        SubscriptionCreateInput(
          name: _recurringName.text.trim(),
          merchant: _recurringMerchant.text.trim(),
          amount: TlFormat.toApiAmount(kurus),
          type: _recurringType,
          billingCycle: _recurringCycle,
          recurrenceInterval: _recurringCycle == 'custom'
              ? int.tryParse(_recurringInterval.text)
              : null,
          recurrenceUnit: _recurringCycle == 'custom' ? _recurringUnit : null,
          nextBillingDate: _nextBillingDate == null
              ? null
              : TlFormat.toApiDate(_nextBillingDate!),
          categoryId: categoryId,
        ),
      );
      if (!mounted) return;
      setState(() {
        _recurringName.clear();
        _recurringAmount.clear();
        _recurringMerchant.clear();
        _recurringCategory.clear();
        _nextBillingDate = null;
        _savingRecurring = false;
      });
      showAppSnack(context, 'Tekrarlayan kayıt eklendi.');
      context.read<RefreshBus>().bump();
      await _load();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _recurringError = error.message;
        _savingRecurring = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _recurringError = 'Tekrarlayan kayıt eklenemedi, tekrar dener misin?';
        _savingRecurring = false;
      });
    }
  }

  Future<void> _deleteTransaction(Transaction transaction) async {
    final confirmed = await confirmDialog(
      context,
      title: 'İşlemi sil',
      message:
          '${transaction.displayMerchant} kaydını silmek istediğine emin misin?',
      confirmLabel: 'Sil',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await context.read<AppState>().api.deleteTransaction(transaction.id);
      if (!mounted) return;
      showAppSnack(context, 'İşlem silindi.');
      context.read<RefreshBus>().bump();
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message);
    }
  }

  Future<void> _editTransaction(Transaction transaction) async {
    final updated = await showTransactionEditSheet(
      context,
      transaction: transaction,
      categories: _categories,
    );
    if (updated == null || !mounted) return;
    showAppSnack(context, 'İşlem güncellendi.');
    context.read<RefreshBus>().bump();
    await _load();
  }

  Future<void> _toggleSubscription(Subscription subscription) async {
    try {
      await context.read<AppState>().api.updateSubscription(subscription.id, {
        'is_active': !subscription.isActive,
      });
      if (!mounted) return;
      showAppSnack(
        context,
        subscription.isActive
            ? 'Tekrarlayan kayıt pasifleştirildi.'
            : 'Tekrarlayan kayıt aktifleştirildi.',
      );
      context.read<RefreshBus>().bump();
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message);
    }
  }

  Future<void> _deleteSubscription(Subscription subscription) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Tekrarlayan kaydı sil',
      message: '${subscription.name} kaydını silmek istediğine emin misin?',
      confirmLabel: 'Sil',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await context.read<AppState>().api.deleteSubscription(subscription.id);
      if (!mounted) return;
      showAppSnack(context, 'Tekrarlayan kayıt silindi.');
      context.read<RefreshBus>().bump();
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message);
    }
  }

  Future<void> _openManageSheet(Subscription subscription) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: _ManageSubscriptionSheet(
          subscription: subscription,
          categories: _categories,
          transactions: _transactions,
        ),
      ),
    );
    if (changed == true && mounted) {
      context.read<RefreshBus>().bump();
      await _load();
    }
  }

  void _askCoach(Transaction transaction) {
    final state = context.read<AppState>();
    state.setPendingChat(
      PendingChat(
        message: '${transaction.displayMerchant} için bu ay ne kadar harcadım?',
        source: 'receipt',
        title: 'Fiş sonrası koç',
        createdAt: DateTime.now(),
      ),
    );
    widget.onOpenChat();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final palette = AppPalette.of(context);
    final isKid = state.isKid;
    if (_loading) {
      return const Center(
        child: LoadingBlock(label: 'İşlem defteri açılıyor...'),
      );
    }
    if (_error != null && _transactions.isEmpty && _summary == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ErrorNote(_error!, onRetry: _load),
        ),
      );
    }
    final effectiveMode = isKid && _mode == 'recurring' ? 'one_time' : _mode;
    return RefreshIndicator(
      onRefresh: _load,
      color: palette.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const StampLabel(
                      'İşlem defteri',
                      icon: Icons.credit_card_outlined,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isKid ? 'Hareketlerim' : 'Gelir, gider ve tekrarlayanlar',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ],
                ),
              ),
              if (_summary != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Bu ay net',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    MoneyText(
                      TlFormat.money(_summary!.balance),
                      size: 17,
                      color: TlFormat.parseKurus(_summary!.balance) < 0
                          ? palette.destructive
                          : palette.primary,
                    ),
                  ],
                ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            ErrorNote(_error!, onRetry: _load),
          ],
          const SizedBox(height: 12),
          if (!isKid) ...[
            SegmentedToggle(
              options: const ['Tek seferlik', 'Tekrarlayan', 'Fiş tara'],
              value: effectiveMode == 'recurring'
                  ? 'Tekrarlayan'
                  : effectiveMode == 'receipt'
                  ? 'Fiş tara'
                  : 'Tek seferlik',
              onChanged: (value) => setState(() {
                _mode = value == 'Tekrarlayan'
                    ? 'recurring'
                    : value == 'Fiş tara'
                    ? 'receipt'
                    : 'one_time';
              }),
            ),
            const SizedBox(height: 12),
          ],
          if (effectiveMode == 'one_time') _buildOneTimeForm(isKid),
          if (effectiveMode == 'recurring') _buildRecurringForm(),
          if (effectiveMode == 'receipt')
            ReceiptUploader(
              categories: _categories,
              onConfirmed: (_) async {
                context.read<RefreshBus>().bump();
                await _load();
              },
              onAskCoach: _askCoach,
              receiptHistory: _transactions
                  .where((t) => t.isReceipt)
                  .toList(growable: false),
            ),
          const SizedBox(height: 16),
          if (effectiveMode != 'receipt') _buildTransactionList(isKid),
          if (!isKid && effectiveMode != 'receipt') ...[
            const SizedBox(height: 16),
            _buildRecurringList(),
          ],
          if (isKid && effectiveMode == 'one_time') ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => setState(() => _mode = 'receipt'),
              icon: const Icon(Icons.document_scanner_outlined, size: 17),
              label: const Text('Fişimi tara'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOneTimeForm(bool isKid) {
    final palette = AppPalette.of(context);
    return FormCard(
      title: isKid ? 'Yeni hareket' : 'Tek seferlik kayıt',
      subtitle: isKid ? 'Harçlığını veya harcamanı yaz.' : 'Manuel gelir/gider ekle; kategori yazarak yeni zarf da açabilirsin.',
      icon: Icons.edit_note,
      children: [
        Form(
          key: _oneTimeFormKey,
          child: Column(
            children: [
              SegmentedToggle(
                options: isKid
                    ? const ['Harcadım', 'Aldım']
                    : const ['Gider', 'Gelir'],
                value: _oneTimeType == 'income'
                    ? (isKid ? 'Aldım' : 'Gelir')
                    : (isKid ? 'Harcadım' : 'Gider'),
                onChanged: (value) => setState(() {
                  _oneTimeType = (value == 'Gelir' || value == 'Aldım')
                      ? 'income'
                      : 'expense';
                  _categoryName.clear();
                }),
              ),
              const FieldGap(),
              AmountField(controller: _amount),
              const FieldGap(),
              CategoryNameField(
                controller: _categoryName,
                categories: _categoriesForType(_oneTimeType),
                label: _oneTimeType == 'income'
                    ? 'Gelir kategorisi'
                    : 'Kategori / zarf',
                hint: _oneTimeType == 'income'
                    ? 'Gelir kategorisi seç veya yeni yaz'
                    : 'Zarf kategorisi seç veya yeni yaz',
                helper: _oneTimeType == 'income'
                    ? 'Gelir zarfa eklenmez; gelir kategorisi seç.'
                    : 'Aynı kategorideki giderler açık zarfı otomatik doldurur.',
              ),
              const FieldGap(),
              DateTimeField(
                value: _occurredAt,
                onChanged: (value) => setState(() => _occurredAt = value),
              ),
              const FieldGap(),
              MerchantField(
                controller: _merchant,
                suggestions: _merchantSuggestions,
                hint: 'Migros, maaş, kira geliri...',
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? 'Satıcı veya kaynak zorunlu.'
                    : null,
              ),
              const FieldGap(),
              AppTextField(controller: _description, label: 'Not', maxLines: 2),
              if (_oneTimeError != null) ...[
                const SizedBox(height: 10),
                ErrorNote(_oneTimeError!),
              ],
              const SizedBox(height: 14),
              PrimaryButton(
                label: _savingOneTime
                    ? 'Kaydediliyor...'
                    : 'Tek seferlik kaydı ekle',
                loading: _savingOneTime,
                icon: Icons.add,
                onPressed: _submitOneTime,
              ),
              const SizedBox(height: 6),
              Text(
                'Tutarlar kuruş hassasiyetinde saklanır; ${TlFormat.money('1250.50')} gibi görünür.',
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: palette.mutedForeground),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRecurringForm() {
    return FormCard(
      title: 'Tekrarlayan kayıt',
      subtitle:
          'Maaş, kira, abonelik veya fatura; günü gelince otomatik işlenir.',
      icon: Icons.repeat,
      children: [
        Form(
          key: _recurringFormKey,
          child: Column(
            children: [
              SegmentedToggle(
                options: const ['Gider', 'Gelir'],
                value: _recurringType == 'income' ? 'Gelir' : 'Gider',
                onChanged: (value) => setState(() {
                  _recurringType = value == 'Gelir' ? 'income' : 'expense';
                  _recurringCategory.clear();
                }),
              ),
              const FieldGap(),
              AppTextField(
                controller: _recurringName,
                label: 'Ad',
                hint: _recurringType == 'income'
                    ? 'Maaş, kira geliri'
                    : 'Netflix, kira',
                prefixIcon: Icons.label_outline,
                validator: (value) => (value == null || value.trim().length < 2)
                    ? 'Kayda bir ad ver.'
                    : null,
              ),
              const FieldGap(),
              AmountField(controller: _recurringAmount),
              const FieldGap(),
              DropdownButtonFormField<String>(
                initialValue: _recurringCycle,
                decoration: const InputDecoration(labelText: 'Yenilenme'),
                items: const [
                  DropdownMenuItem(value: 'weekly', child: Text('Haftalık')),
                  DropdownMenuItem(value: 'monthly', child: Text('Aylık')),
                  DropdownMenuItem(value: 'yearly', child: Text('Yıllık')),
                  DropdownMenuItem(value: 'custom', child: Text('Özel')),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    _recurringCycle = value;
                    _recurringInterval.text = '1';
                    _recurringUnit = value == 'weekly'
                        ? 'week'
                        : value == 'yearly'
                        ? 'year'
                        : 'month';
                  });
                },
              ),
              if (_recurringCycle == 'custom') ...[
                const FieldGap(),
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        controller: _recurringInterval,
                        label: 'Tekrar aralığı',
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          final parsed = int.tryParse(value ?? '');
                          if (parsed == null || parsed < 1) {
                            return 'En az 1 olmalı.';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _recurringUnit,
                        decoration: const InputDecoration(labelText: 'Birim'),
                        items: const [
                          DropdownMenuItem(value: 'day', child: Text('Gün')),
                          DropdownMenuItem(value: 'week', child: Text('Hafta')),
                          DropdownMenuItem(value: 'month', child: Text('Ay')),
                          DropdownMenuItem(value: 'year', child: Text('Yıl')),
                        ],
                        onChanged: (value) =>
                            setState(() => _recurringUnit = value ?? 'month'),
                      ),
                    ),
                  ],
                ),
              ],
              const FieldGap(),
              DateField(
                value: _nextBillingDate,
                label: 'Sonraki tarih (opsiyonel)',
                onChanged: (value) => setState(() => _nextBillingDate = value),
              ),
              if (_nextBillingDate != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => setState(() => _nextBillingDate = null),
                    child: const Text('Tarihi temizle'),
                  ),
                ),
              const FieldGap(),
              CategoryNameField(
                controller: _recurringCategory,
                categories: _categoriesForType(_recurringType),
                label: _recurringType == 'income'
                    ? 'Gelir kategorisi'
                    : 'Kategori',
                hint: 'Kategori seç veya yeni yaz',
              ),
              const FieldGap(),
              MerchantField(
                controller: _recurringMerchant,
                suggestions: _merchantSuggestions,
                label: 'Kurum veya satıcı',
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? 'Kurum veya satıcı zorunlu.'
                    : null,
              ),
              if (_recurringError != null) ...[
                const SizedBox(height: 10),
                ErrorNote(_recurringError!),
              ],
              const SizedBox(height: 14),
              PrimaryButton(
                label: _savingRecurring
                    ? 'Kaydediliyor...'
                    : 'Tekrarlayan kaydı ekle',
                loading: _savingRecurring,
                icon: Icons.repeat,
                onPressed: _submitRecurring,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTransactionList(bool isKid) {
    final palette = AppPalette.of(context);
    final visible = _showAllTransactions
        ? _transactions
        : _transactions.take(8).toList();
    return LedgerSheet(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            eyebrow: 'Defter',
            title: isKid ? 'Hareketlerim' : 'Son işlemler',
            trailing: _transactions.length > 8
                ? TextButton(
                    onPressed: () => setState(
                      () => _showAllTransactions = !_showAllTransactions,
                    ),
                    child: Text(
                      _showAllTransactions
                          ? 'Kısalt'
                          : 'Tümü +${_transactions.length - 8}',
                    ),
                  )
                : null,
          ),
          const SizedBox(height: 6),
          if (visible.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'Henüz işlem yok.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            )
          else
            ...visible.map((transaction) {
              final color = transaction.isIncome
                  ? palette.savings
                  : palette.accent;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        transaction.isIncome
                            ? Icons.south_west
                            : Icons.north_east,
                        size: 16,
                        color: color,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            transaction.displayMerchant,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          Text(
                            '${transaction.isIncome ? 'Gelir' : 'Gider'} · '
                            '${transaction.sourceLabel} · '
                            '${TlFormat.date(transaction.occurredAt)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      TlFormat.transactionAmount(
                        transaction.amount,
                        transaction.type,
                      ),
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontSize: 12,
                        color: transaction.isIncome
                            ? palette.savings
                            : palette.foreground,
                      ),
                    ),
                    IconButton(
                      tooltip: 'İşlemi düzenle',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _editTransaction(transaction),
                      icon: const Icon(Icons.edit_outlined, size: 17),
                    ),
                    IconButton(
                      tooltip: 'İşlemi sil',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _deleteTransaction(transaction),
                      icon: Icon(
                        Icons.delete_outline,
                        size: 17,
                        color: palette.destructive,
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildRecurringList() {
    final palette = AppPalette.of(context);
    final active = _subscriptions.where((s) => s.isActive).toList();
    final monthlyIncome = active
        .where((s) => s.isIncome)
        .fold<double>(
          0,
          (sum, s) => sum + (double.tryParse(s.monthlyEquivalent) ?? 0),
        );
    final monthlyExpense = active
        .where((s) => s.isExpense)
        .fold<double>(
          0,
          (sum, s) => sum + (double.tryParse(s.monthlyEquivalent) ?? 0),
        );
    return LedgerSheet(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            eyebrow: 'Tekrarlayan kayıtlar',
            title: 'Düzenli gelir ve giderler',
            trailing: StatusPill(
              label: '${active.length} aktif',
              color: palette.primary,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Aylık gelir ${TlFormat.moneyFromKurus(monthlyIncome.round())}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
              Text(
                'Aylık gider ${TlFormat.moneyFromKurus(monthlyExpense.round())}',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_subscriptions.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Tekrarlayan kayıt yok.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            )
          else
            ..._subscriptions.map((subscription) {
              final color = subscription.isIncome
                  ? palette.savings
                  : subscription.isActive
                  ? palette.accent
                  : palette.mutedForeground;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        subscription.isIncome ? Icons.south_west : Icons.repeat,
                        size: 16,
                        color: color,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            subscription.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          Text(
                            '${subscription.recurrenceLabel} · '
                            '${subscription.isActive ? 'Aktif' : 'Pasif'}'
                            '${subscription.nextBillingDate == null ? '' : ' · ${TlFormat.date(subscription.nextBillingDate)}'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      TlFormat.money(subscription.amount),
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(fontSize: 12),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Tekrarlayan kaydı yönet',
                      onSelected: (value) {
                        if (value == 'manage') {
                          _openManageSheet(subscription);
                        }
                        if (value == 'toggle') {
                          _toggleSubscription(subscription);
                        }
                        if (value == 'delete') {
                          _deleteSubscription(subscription);
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'manage',
                          child: Text('Yönet'),
                        ),
                        PopupMenuItem(
                          value: 'toggle',
                          child: Text(
                            subscription.isActive
                                ? 'Pasifleştir'
                                : 'Aktifleştir',
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Sil'),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _ManageSubscriptionSheet extends StatefulWidget {
  const _ManageSubscriptionSheet({
    required this.subscription,
    required this.categories,
    required this.transactions,
  });

  final Subscription subscription;
  final List<Category> categories;
  final List<Transaction> transactions;

  @override
  State<_ManageSubscriptionSheet> createState() =>
      _ManageSubscriptionSheetState();
}

class _ManageSubscriptionSheetState extends State<_ManageSubscriptionSheet> {
  String _mode = 'future';
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _amount;
  late final TextEditingController _merchant;
  late String _type;
  late String _cycle;
  late String _unit;
  late final TextEditingController _interval;
  DateTime? _nextDate;
  String? _categoryId;
  late bool _active;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final subscription = widget.subscription;
    _name = TextEditingController(text: subscription.name);
    _amount = TextEditingController(
      text: TlFormat.inputFromApi(subscription.amount),
    );
    _merchant = TextEditingController(text: subscription.merchant ?? '');
    _type = subscription.type;
    _cycle = subscription.billingCycle;
    _unit = subscription.recurrenceUnit;
    _interval = TextEditingController(
      text: subscription.recurrenceInterval.toString(),
    );
    _nextDate = TlFormat.parseDateTime(subscription.nextBillingDate);
    _categoryId = subscription.categoryId;
    _active = subscription.isActive;
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _merchant.dispose();
    _interval.dispose();
    super.dispose();
  }

  Future<void> _saveFuture() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final kurus = TlFormat.tryParseKurus(_amount.text);
    if (kurus == null || kurus <= 0) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<AppState>().api.updateSubscription(
        widget.subscription.id,
        {
          'name': _name.text.trim(),
          'merchant': _merchant.text.trim(),
          'amount': TlFormat.toApiAmount(kurus),
          'type': _type,
          'billing_cycle': _cycle,
          'recurrence_interval': _cycle == 'custom'
              ? int.tryParse(_interval.text)
              : null,
          'recurrence_unit': _cycle == 'custom' ? _unit : null,
          'next_billing_date': _nextDate == null
              ? null
              : TlFormat.toApiDate(_nextDate!),
          'category_id': _categoryId,
          'is_active': _active,
        },
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _saving = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Kayıt güncellenemedi, tekrar dener misin?';
        _saving = false;
      });
    }
  }

  List<Category> get _visibleCategories => _type == 'income'
      ? widget.categories.where((c) => c.budgetMonthly == null).toList()
      : widget.categories
            .where(
              (c) =>
                  c.budgetMonthly == null ||
                  (double.tryParse(c.budgetMonthly!) ?? 0) > 0,
            )
            .toList();

  List<Transaction> get _candidates {
    final subscription = widget.subscription;
    final now = DateTime.now();
    final matches = widget.transactions.where((transaction) {
      if (transaction.type != subscription.type) return false;
      final occurred = TlFormat.parseDateTime(transaction.occurredAt);
      if (occurred == null || occurred.isAfter(now)) return false;
      if (transaction.subscriptionId == subscription.id) return true;
      final merchant = TlFormat.trLower(transaction.merchant ?? '');
      final name = TlFormat.trLower(subscription.merchant ?? subscription.name);
      final amountMatch =
          TlFormat.parseKurus(transaction.amount) ==
          TlFormat.parseKurus(subscription.amount);
      return (merchant.isNotEmpty &&
              name.isNotEmpty &&
              merchant.contains(name)) ||
          amountMatch;
    }).toList()..sort((a, b) => (b.occurredAt).compareTo(a.occurredAt));
    return matches.take(8).toList();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final subscription = widget.subscription;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 22),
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
                        'Tekrarlayan kaydı yönet',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      Text(
                        '${subscription.name} · ${subscription.recurrenceLabel}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                StatusPill(
                  label: subscription.isActive ? 'Aktif' : 'Pasif',
                  color: subscription.isActive
                      ? palette.savings
                      : palette.mutedForeground,
                ),
              ],
            ),
            const SizedBox(height: 12),
            SegmentedToggle(
              options: const ['Gelecektekilerin tümü', 'Geçmiş tek kayıt'],
              value: _mode == 'future'
                  ? 'Gelecektekilerin tümü'
                  : 'Geçmiş tek kayıt',
              onChanged: (value) => setState(
                () => _mode = value == 'Gelecektekilerin tümü'
                    ? 'future'
                    : 'past',
              ),
            ),
            const SizedBox(height: 12),
            if (_mode == 'future') _buildFutureForm() else _buildPastList(),
          ],
        ),
      ),
    );
  }

  Widget _buildFutureForm() {
    return Form(
      key: _formKey,
      child: Column(
        children: [
          Text(
            'Düzenli kayıt kuralını değiştir; gelecekteki tüm dönemler bu kuralı kullanır.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          SegmentedToggle(
            options: const ['Gider', 'Gelir'],
            value: _type == 'income' ? 'Gelir' : 'Gider',
            onChanged: (value) => setState(() {
              _type = value == 'Gelir' ? 'income' : 'expense';
              _categoryId = null;
            }),
          ),
          const FieldGap(),
          AppTextField(
            controller: _name,
            label: 'Ad',
            validator: (value) => (value == null || value.trim().length < 2)
                ? 'Kayda bir ad ver.'
                : null,
          ),
          const FieldGap(),
          AmountField(controller: _amount),
          const FieldGap(),
          DropdownButtonFormField<String>(
            initialValue: _cycle,
            decoration: const InputDecoration(labelText: 'Yenilenme'),
            items: const [
              DropdownMenuItem(value: 'weekly', child: Text('Haftalık')),
              DropdownMenuItem(value: 'monthly', child: Text('Aylık')),
              DropdownMenuItem(value: 'yearly', child: Text('Yıllık')),
              DropdownMenuItem(value: 'custom', child: Text('Özel')),
            ],
            onChanged: (value) => setState(() => _cycle = value ?? 'monthly'),
          ),
          if (_cycle == 'custom') ...[
            const FieldGap(),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _interval,
                    label: 'Tekrar aralığı',
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _unit,
                    decoration: const InputDecoration(labelText: 'Birim'),
                    items: const [
                      DropdownMenuItem(value: 'day', child: Text('Gün')),
                      DropdownMenuItem(value: 'week', child: Text('Hafta')),
                      DropdownMenuItem(value: 'month', child: Text('Ay')),
                      DropdownMenuItem(value: 'year', child: Text('Yıl')),
                    ],
                    onChanged: (value) =>
                        setState(() => _unit = value ?? 'month'),
                  ),
                ),
              ],
            ),
          ],
          const FieldGap(),
          DateField(
            value: _nextDate,
            label: 'Sonraki tarih',
            onChanged: (value) => setState(() => _nextDate = value),
          ),
          const FieldGap(),
          CategoryPicker(
            categories: _visibleCategories,
            value: _categoryId,
            onChanged: (value) => setState(() => _categoryId = value),
            label: 'Kategori',
          ),
          const FieldGap(),
          AppTextField(
            controller: _merchant,
            label: 'Kurum veya satıcı',
            validator: (value) => (value == null || value.trim().isEmpty)
                ? 'Kurum veya satıcı zorunlu.'
                : null,
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Aktif'),
            subtitle: const Text('Pasif kayıtlar otomatik işlenmez.'),
            value: _active,
            onChanged: (value) => setState(() => _active = value),
          ),
          if (_error != null) ...[
            const SizedBox(height: 6),
            ErrorNote(_error!),
          ],
          const SizedBox(height: 10),
          PrimaryButton(
            label: _saving
                ? 'Güncelleniyor...'
                : 'Gelecekteki tüm kayıtları güncelle',
            loading: _saving,
            icon: Icons.save_outlined,
            onPressed: _saveFuture,
          ),
        ],
      ),
    );
  }

  Widget _buildPastList() {
    final palette = AppPalette.of(context);
    final candidates = _candidates;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Tek bir geçmiş ödemeyi düzelt; düzenli kayıt kuralı değişmez.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        if (candidates.isEmpty)
          Text(
            'Geçmiş kayıt bulunamadı.',
            style: Theme.of(context).textTheme.bodySmall,
          )
        else
          ...candidates.map(
            (transaction) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () async {
                  final updated = await showTransactionEditSheet(
                    context,
                    transaction: transaction,
                    categories: widget.categories,
                  );
                  if (updated != null && mounted) {
                    Navigator.of(context).pop(true);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: palette.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: palette.border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        transaction.isIncome
                            ? Icons.south_west
                            : Icons.north_east,
                        size: 17,
                        color: transaction.isIncome
                            ? palette.savings
                            : palette.accent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              transaction.displayMerchant,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            Text(
                              TlFormat.dateTime(transaction.occurredAt),
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                      Text(
                        TlFormat.transactionAmount(
                          transaction.amount,
                          transaction.type,
                        ),
                        style: Theme.of(context).textTheme.labelLarge
                            ?.copyWith(fontSize: 12),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.edit_outlined, size: 16),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
