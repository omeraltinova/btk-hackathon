// ignore_for_file: use_build_context_synchronously

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/format/tl_format.dart';
import '../../core/theme/app_palette.dart';
import '../../models/category.dart';
import '../../models/goal.dart';
import '../../models/transaction.dart';
import '../../state/app_state.dart';
import '../../widgets/charts.dart';
import '../../widgets/forms.dart';
import '../../widgets/ledger.dart';
import '../shell/shell_controller.dart';

class GoalsScreen extends StatefulWidget {
  const GoalsScreen({
    super.key,
    required this.controller,
    required this.onOpenChat,
  });

  final ShellController controller;
  final VoidCallback onOpenChat;

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {
  bool _loading = true;
  String? _error;
  String _surface = 'hedefler';
  List<Category> _categories = const [];
  List<SavingGoal> _goals = const [];
  List<Transaction> _transactions = const [];
  TransactionSummary? _summary;
  Map<String, SavingGoalProgress> _progress = const {};
  String? _selectedGoalId;
  String? _pendingGoalId;
  String? _selectedEnvelopeSlug;
  int _seenBusVersion = -1;
  int _seenRequest = -1;
  String? _seenUser;

  String _createMode = 'accumulation';
  final _goalFormKey = GlobalKey<FormState>();
  final _goalTitle = TextEditingController(text: 'Tatil birikimi');
  final _goalTarget = TextEditingController(text: '20000');
  final _goalCurrent = TextEditingController(text: '0');
  final _goalMonthly = TextEditingController();
  final _reductionPercent = TextEditingController(text: '15');
  DateTime _targetDate = DateTime.now().add(const Duration(days: 365));
  String? _reductionCategoryId;
  bool _savingGoal = false;
  String? _goalError;

  final _envelopeFormKey = GlobalKey<FormState>();
  final _envelopeName = TextEditingController();
  final _envelopeLimit = TextEditingController();
  final _envelopeEditLimit = TextEditingController();
  bool _savingEnvelope = false;
  String? _envelopeError;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onShellRequest);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onShellRequest);
    _goalTitle.dispose();
    _goalTarget.dispose();
    _goalCurrent.dispose();
    _goalMonthly.dispose();
    _reductionPercent.dispose();
    _envelopeName.dispose();
    _envelopeLimit.dispose();
    _envelopeEditLimit.dispose();
    super.dispose();
  }

  void _onShellRequest() {
    if (widget.controller.goalsRequest == _seenRequest) return;
    _seenRequest = widget.controller.goalsRequest;
    if (!mounted) return;
    setState(() {
      _surface = widget.controller.goalsTab == 'zarflar'
          ? 'zarflar'
          : 'hedefler';
      if (widget.controller.goalId != null) {
        _selectedGoalId = widget.controller.goalId;
        _pendingGoalId = widget.controller.goalId;
        _surface = 'hedefler';
      } else {
        _selectedGoalId = null;
        _pendingGoalId = null;
      }
      if (widget.controller.envelopeSlug != null) {
        _selectedEnvelopeSlug = widget.controller.envelopeSlug;
        _surface = 'zarflar';
      }
    });
    if (_selectedGoalId != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _openGoalDetail(_selectedGoalId!),
      );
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
      if (_summary == null && _goals.isEmpty) _loading = true;
      _error = null;
    });
    try {
      final categoriesFuture = state.api.categories();
      final goalsFuture = state.api.goals();
      final transactionsFuture = state.api.transactions();
      final summaryFuture = state.api.summary();
      final categories = await categoriesFuture;
      final goals = await goalsFuture;
      final transactions = await transactionsFuture;
      final summary = await summaryFuture;
      final progress = <String, SavingGoalProgress>{};
      for (final goal in goals) {
        try {
          progress[goal.id] = await state.api.goalProgress(goal.id);
        } catch (_) {
          // Ignore single-goal progress failures.
        }
      }
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _goals = goals;
        _transactions = transactions;
        _summary = summary;
        _progress = progress;
        _loading = false;
        if (_selectedEnvelopeSlug == null) {
          final envelopes = summary.activeEnvelopes;
          if (envelopes.isNotEmpty) {
            _selectedEnvelopeSlug = envelopes.first.slug;
            _envelopeEditLimit.text = TlFormat.inputFromApi(
              envelopes.first.budget,
            );
          }
        } else {
          final selected = summary.activeEnvelopes
              .where((e) => e.slug == _selectedEnvelopeSlug)
              .firstOrNull;
          if (selected != null) {
            _envelopeEditLimit.text = TlFormat.inputFromApi(selected.budget);
          }
        }
      });
      final pending = _pendingGoalId;
      if (pending != null && goals.any((goal) => goal.id == pending)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _pendingGoalId = null;
          _openGoalDetail(pending);
        });
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Akıllı hedefler yüklenemedi.';
        _loading = false;
      });
    }
  }

  Future<void> _createGoal() async {
    if (!(_goalFormKey.currentState?.validate() ?? false)) return;
    setState(() {
      _savingGoal = true;
      _goalError = null;
    });
    try {
      final state = context.read<AppState>();
      if (_createMode == 'accumulation') {
        final target = TlFormat.tryParseKurus(_goalTarget.text);
        final current = TlFormat.tryParseKurus(_goalCurrent.text) ?? 0;
        if (target == null || target <= 0) {
          throw ApiException(
            422,
            'Birikim tutarını 1250,50 biçiminde girer misin?',
          );
        }
        if (current >= target) {
          throw ApiException(422, 'Başlangıç tutarı hedeften küçük olmalı.');
        }
        final monthly = TlFormat.tryParseKurus(_goalMonthly.text);
        await state.api.createGoal(
          SavingGoalCreateInput(
            goalType: 'accumulation',
            title: _goalTitle.text.trim(),
            targetAmount: TlFormat.toApiAmount(target),
            currentAmount: TlFormat.toApiAmount(current),
            monthlyContribution: monthly == null || monthly <= 0
                ? null
                : TlFormat.toApiAmount(monthly),
            targetDate: TlFormat.toApiTimestamp(
              DateTime(
                _targetDate.year,
                _targetDate.month,
                _targetDate.day,
                12,
              ),
            ),
          ),
        );
      } else {
        if (_reductionCategoryId == null) {
          throw ApiException(422, 'Tasarruf hedefi için bir kategori seç.');
        }
        final percent = double.tryParse(
          _reductionPercent.text.replaceAll(',', '.'),
        );
        if (percent == null || percent < 1 || percent > 50) {
          throw ApiException(422, 'Azaltma hedefi %1 ile %50 arasında olmalı.');
        }
        await state.api.createGoal(
          SavingGoalCreateInput(
            goalType: 'expense_reduction',
            categoryId: _reductionCategoryId,
            targetReductionPercent: percent.toStringAsFixed(2),
          ),
        );
      }
      if (!mounted) return;
      showAppSnack(
        context,
        _createMode == 'accumulation'
            ? 'Birikim hedefi oluşturuldu.'
            : 'Tasarruf hedefi oluşturuldu.',
      );
      setState(() {
        _savingGoal = false;
        _goalMonthly.clear();
      });
      context.read<RefreshBus>().bump();
      await _load();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _goalError = error.message;
        _savingGoal = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _goalError = 'Hedef oluşturulamadı, tekrar dener misin?';
        _savingGoal = false;
      });
    }
  }

  Future<void> _createEnvelope() async {
    if (!(_envelopeFormKey.currentState?.validate() ?? false)) return;
    final limit = TlFormat.tryParseKurus(_envelopeLimit.text);
    if (limit == null || limit <= 0) {
      setState(() => _envelopeError = 'Zarf limitini 0’dan büyük gir.');
      return;
    }
    setState(() {
      _savingEnvelope = true;
      _envelopeError = null;
    });
    try {
      await context.read<AppState>().api.createEnvelope(
        name: _envelopeName.text.trim(),
        budgetMonthly: TlFormat.toApiAmount(limit),
      );
      if (!mounted) return;
      setState(() {
        _envelopeName.clear();
        _envelopeLimit.clear();
        _savingEnvelope = false;
      });
      showAppSnack(context, 'Zarf eklendi.');
      context.read<RefreshBus>().bump();
      await _load();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _envelopeError = error.message;
        _savingEnvelope = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _envelopeError = 'Zarf eklenemedi, tekrar dener misin?';
        _savingEnvelope = false;
      });
    }
  }

  Future<void> _updateEnvelope() async {
    final slug = _selectedEnvelopeSlug;
    if (slug == null) return;
    final limit = TlFormat.tryParseKurus(_envelopeEditLimit.text);
    if (limit == null || limit <= 0) {
      setState(() => _envelopeError = 'Yeni limiti 0’dan büyük gir.');
      return;
    }
    setState(() {
      _savingEnvelope = true;
      _envelopeError = null;
    });
    try {
      await context.read<AppState>().api.updateEnvelope(
        slug: slug,
        budgetMonthly: TlFormat.toApiAmount(limit),
      );
      if (!mounted) return;
      showAppSnack(context, 'Zarf limiti güncellendi.');
      setState(() => _savingEnvelope = false);
      context.read<RefreshBus>().bump();
      await _load();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _envelopeError = error.message;
        _savingEnvelope = false;
      });
    }
  }

  Future<void> _deleteEnvelope() async {
    final slug = _selectedEnvelopeSlug;
    if (slug == null) return;
    final envelope = _summary?.activeEnvelopes
        .where((e) => e.slug == slug)
        .firstOrNull;
    final confirmed = await confirmDialog(
      context,
      title: 'Zarfı sil',
      message:
          '${envelope?.label ?? 'Zarf'} listeden kaldırılsın mı? Mevcut gelir/gider kayıtların silinmez.',
      confirmLabel: 'Zarfı sil',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await context.read<AppState>().api.deleteEnvelope(slug);
      if (!mounted) return;
      setState(() {
        _selectedEnvelopeSlug = null;
        _envelopeEditLimit.clear();
      });
      showAppSnack(context, 'Zarf silindi.');
      context.read<RefreshBus>().bump();
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message);
    }
  }

  Future<void> _openGoalDetail(String goalId) async {
    final goal = _goals.where((g) => g.id == goalId).firstOrNull;
    if (goal == null) {
      _pendingGoalId = goalId;
      return;
    }
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: GoalDetailSheet(
          goal: goal,
          progress: _progress[goal.id],
          transactions: _transactions,
          categories: _categories,
          onOpenChat: widget.onOpenChat,
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      _selectedGoalId = null;
      _pendingGoalId = null;
    });
    if (changed == true) {
      context.read<RefreshBus>().bump();
      await _load();
    }
  }

  void _applyTemplate(String title, int amount) {
    setState(() {
      _createMode = 'accumulation';
      _goalTitle.text = title;
      _goalTarget.text = amount.toString();
      _goalCurrent.text = '0';
      _targetDate = DateTime.now().add(const Duration(days: 180));
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final palette = AppPalette.of(context);
    if (_loading) {
      return const Center(child: LoadingBlock(label: 'Hedefler açılıyor...'));
    }
    if (_error != null && _goals.isEmpty && _summary == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ErrorNote(_error!, onRetry: _load),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      color: palette.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
        children: [
          const StampLabel('Akıllı hedefler', icon: Icons.track_changes),
          const SizedBox(height: 8),
          Text(
            state.isKid ? 'Hedefim' : 'Birikim ve tasarruf planları',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            state.isKid ? 'Kumbaranı büyütmek için küçük bir hedef seç.' : 'Bir tutara ulaş veya bir gider kategorisini kontrollü azalt.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          SegmentedToggle(
            options: const ['Hedefler', 'Zarflar'],
            value: _surface == 'zarflar' ? 'Zarflar' : 'Hedefler',
            onChanged: (value) => setState(
              () => _surface = value == 'Zarflar' ? 'zarflar' : 'hedefler',
            ),
          ),
          const SizedBox(height: 12),
          if (_error != null) ...[
            ErrorNote(_error!, onRetry: _load),
            const SizedBox(height: 10),
          ],
          if (_surface == 'hedefler') ...[
            _buildGoalSummary(),
            const SizedBox(height: 12),
            _buildGoalCreate(state.isKid),
            const SizedBox(height: 14),
            _buildGoalList(),
          ] else ...[
            _buildEnvelopeSummary(),
            const SizedBox(height: 12),
            _buildEnvelopeForms(),
            const SizedBox(height: 14),
            _buildEnvelopeList(),
          ],
        ],
      ),
    );
  }

  Widget _buildGoalSummary() {
    final active = _goals.where((g) => g.isActive).toList();
    final accumulation = active.where((g) => g.isAccumulation).toList();
    final totalSaved = accumulation.fold<int>(
      0,
      (sum, goal) => sum + TlFormat.parseKurus(goal.currentAmount),
    );
    final totalTarget = accumulation.fold<int>(
      0,
      (sum, goal) => sum + TlFormat.parseKurus(goal.targetAmount ?? '0'),
    );
    return Row(
      children: [
        Expanded(
          child: EnvelopeCard(
            label: 'Aktif hedef',
            value: '${active.length}',
            detail: '${accumulation.length} birikim',
            icon: Icons.flag_outlined,
            tone: EnvelopeTone.neutral,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: EnvelopeCard(
            label: 'Birikim',
            value: TlFormat.moneyFromKurus(totalSaved),
            detail: 'Hedef ${TlFormat.moneyFromKurus(totalTarget)}',
            icon: Icons.savings_outlined,
            tone: EnvelopeTone.savings,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: EnvelopeCard(
            label: 'Tasarruf',
            value: '${active.where((g) => g.isReduction).length}',
            detail: 'Kategori hedefi',
            icon: Icons.trending_down,
            tone: EnvelopeTone.accent,
          ),
        ),
      ],
    );
  }

  Widget _buildGoalCreate(bool isKid) {
    final templates = isKid
        ? const [
            ('Kumbara', 200),
            ('Bayram param', 300),
            ('Oyuncak', 500),
            ('Dondurma bütçem', 100),
          ]
        : const [
            ('Bayram parası', 1000),
            ('Diş parası', 500),
            ('Yeni okul', 2500),
            ('Doğum günü hediyesi', 750),
            ('Acil durum', 5000),
          ];
    return FormCard(
      title: 'Yeni hedef',
      subtitle: 'Birikim için tutar, tasarruf için kategori seç.',
      icon: Icons.add_task,
      children: [
        Form(
          key: _goalFormKey,
          child: Column(
            children: [
              SegmentedToggle(
                options: const ['Birikim', 'Tasarruf'],
                value: _createMode == 'accumulation' ? 'Birikim' : 'Tasarruf',
                onChanged: (value) => setState(
                  () => _createMode = value == 'Birikim'
                      ? 'accumulation'
                      : 'expense_reduction',
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _createMode == 'accumulation'
                    ? 'Bir tutara ulaşmak için para ayırma.'
                    : 'Bir gider kategorisini kontrollü azaltma.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              if (_createMode == 'accumulation') ...[
                SizedBox(
                  height: 38,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: templates.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (context, index) {
                      final template = templates[index];
                      return ActionChip(
                        label: Text('${template.$1} — ${template.$2} ₺'),
                        onPressed: () =>
                            _applyTemplate(template.$1, template.$2),
                      );
                    },
                  ),
                ),
                const FieldGap(),
                AppTextField(
                  controller: _goalTitle,
                  label: 'Hedef adı',
                  validator: (value) =>
                      (value == null || value.trim().length < 2)
                      ? 'Hedefe bir ad ver.'
                      : null,
                ),
                const FieldGap(),
                AmountField(controller: _goalTarget, label: 'Hedef tutar'),
                const FieldGap(),
                AmountField(
                  controller: _goalCurrent,
                  label: 'Şu an ayrılan tutar',
                  required: false,
                ),
                const FieldGap(),
                AmountField(
                  controller: _goalMonthly,
                  label: 'Aylık katkı (opsiyonel)',
                  required: false,
                ),
                const FieldGap(),
                DateField(
                  value: _targetDate,
                  label: 'Hedef tarih',
                  firstDate: DateTime.now(),
                  onChanged: (value) => setState(() => _targetDate = value),
                ),
              ] else ...[
                CategoryPicker(
                  categories: _categories,
                  value: _reductionCategoryId,
                  onChanged: (value) =>
                      setState(() => _reductionCategoryId = value),
                  label: 'Kategori',
                ),
                const FieldGap(),
                AppTextField(
                  controller: _reductionPercent,
                  label: 'Azaltma hedefi (%)',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) {
                    final parsed = double.tryParse(
                      (value ?? '').replaceAll(',', '.'),
                    );
                    if (parsed == null || parsed < 1 || parsed > 50) {
                      return '%1 ile %50 arasında bir değer gir.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 4),
                Text(
                  'Hedef, son 30 günün aynı kategori harcamasına göre hesaplanır.',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
              if (_goalError != null) ...[
                const SizedBox(height: 10),
                ErrorNote(_goalError!),
              ],
              const SizedBox(height: 12),
              PrimaryButton(
                label: _savingGoal ? 'Oluşturuluyor...' : 'Hedef oluştur',
                loading: _savingGoal,
                icon: Icons.add,
                onPressed: _createGoal,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGoalList() {
    final accumulation = _goals.where((g) => g.isAccumulation).toList();
    final reduction = _goals.where((g) => g.isReduction).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_goals.isEmpty)
          const EmptyState(
            title: 'Henüz hedef yok',
            message: 'Birikim veya tasarruf hedefi oluşturarak başla.',
            icon: Icons.track_changes,
          )
        else ...[
          if (accumulation.isNotEmpty) ...[
            SectionHeader(
              eyebrow: 'Birikim hedefleri',
              title: 'Kumbaralar',
              trailing: StatusPill(
                label: '${accumulation.length}',
                color: AppPalette.of(context).savings,
              ),
            ),
            const SizedBox(height: 6),
            ...accumulation.map(
              (goal) => _GoalCard(
                goal: goal,
                progress: _progress[goal.id],
                onTap: () => _openGoalDetail(goal.id),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (reduction.isNotEmpty) ...[
            SectionHeader(
              eyebrow: 'Tasarruf hedefleri',
              title: 'Kategori limitleri',
              trailing: StatusPill(
                label: '${reduction.length}',
                color: AppPalette.of(context).warning,
              ),
            ),
            const SizedBox(height: 6),
            ...reduction.map(
              (goal) => _GoalCard(
                goal: goal,
                progress: _progress[goal.id],
                onTap: () => _openGoalDetail(goal.id),
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildEnvelopeSummary() {
    final envelopes = _summary?.activeEnvelopes ?? const <BudgetEnvelope>[];
    final totalLimit = envelopes.fold<int>(
      0,
      (sum, envelope) => sum + TlFormat.parseKurus(envelope.budget),
    );
    final remaining = envelopes.fold<int>(
      0,
      (sum, envelope) => sum + TlFormat.parseKurus(envelope.remaining),
    );
    return Row(
      children: [
        Expanded(
          child: EnvelopeCard(
            label: 'Toplam limit',
            value: TlFormat.moneyFromKurus(totalLimit),
            detail: '${envelopes.length} açık zarf',
            icon: Icons.inventory_2_outlined,
            tone: EnvelopeTone.neutral,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: EnvelopeCard(
            label: 'Kalan',
            value: TlFormat.moneyFromKurus(remaining),
            detail: remaining < 0 ? 'Bütçe aşıldı' : 'Ay sonuna kadar',
            icon: Icons.account_balance_wallet_outlined,
            tone: remaining < 0 ? EnvelopeTone.accent : EnvelopeTone.savings,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: EnvelopeCard(
            label: 'Riskli',
            value: '${envelopes.where((e) => e.isOver || e.isWatch).length}',
            detail: 'Dikkat isteyen',
            icon: Icons.warning_amber_outlined,
            tone: EnvelopeTone.accent,
          ),
        ),
      ],
    );
  }

  Widget _buildEnvelopeForms() {
    final envelopes = _summary?.activeEnvelopes ?? const <BudgetEnvelope>[];
    final selected = envelopes
        .where((e) => e.slug == _selectedEnvelopeSlug)
        .firstOrNull;
    return Column(
      children: [
        FormCard(
          title: 'Yeni zarf ekle',
          subtitle: 'Zarflar kategori bütçesidir; aynı kategorideki giderler otomatik dolar.',
          icon: Icons.add_box_outlined,
          children: [
            Form(
              key: _envelopeFormKey,
              child: Column(
                children: [
                  AppTextField(
                    controller: _envelopeName,
                    label: 'Zarf adı',
                    hint: 'Örn. Evcil hayvan',
                    validator: (value) =>
                        (value == null || value.trim().length < 2)
                        ? 'Zarf adını en az iki karakter yaz.'
                        : null,
                  ),
                  const FieldGap(),
                  AmountField(controller: _envelopeLimit, label: 'Aylık limit'),
                  if (_envelopeError != null) ...[
                    const SizedBox(height: 10),
                    ErrorNote(_envelopeError!),
                  ],
                  const SizedBox(height: 12),
                  PrimaryButton(
                    label: _savingEnvelope ? 'Ekleniyor...' : 'Zarf ekle',
                    loading: _savingEnvelope,
                    icon: Icons.add,
                    onPressed: _createEnvelope,
                  ),
                ],
              ),
            ),
          ],
        ),
        if (envelopes.isNotEmpty) ...[
          const SizedBox(height: 10),
          FormCard(
            title: 'Mevcut zarfı düzenle',
            subtitle: selected == null ? 'Bir zarf seç.' : selected.label,
            icon: Icons.tune,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selected?.slug,
                decoration: const InputDecoration(labelText: 'Zarf'),
                items: envelopes
                    .map(
                      (envelope) => DropdownMenuItem(
                        value: envelope.slug,
                        child: Text(envelope.label),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  final envelope = envelopes
                      .where((e) => e.slug == value)
                      .firstOrNull;
                  setState(() {
                    _selectedEnvelopeSlug = value;
                    _envelopeEditLimit.text = TlFormat.inputFromApi(
                      envelope?.budget ?? '0',
                    );
                  });
                },
              ),
              const FieldGap(),
              AmountField(controller: _envelopeEditLimit, label: 'Yeni limit'),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: PrimaryButton(
                      label: _savingEnvelope
                          ? 'Güncelleniyor...'
                          : 'Limiti güncelle',
                      loading: _savingEnvelope,
                      onPressed: _updateEnvelope,
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _deleteEnvelope,
                    icon: const Icon(Icons.delete_outline, size: 16),
                    label: const Text('Sil'),
                  ),
                ],
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildEnvelopeList() {
    final palette = AppPalette.of(context);
    final envelopes = _summary?.activeEnvelopes ?? const <BudgetEnvelope>[];
    if (envelopes.isEmpty) {
      return const EmptyState(
        title: 'Henüz zarf görünmüyor',
        message: 'Market, Fatura, Okul gibi zarflar oluşturarak başla.',
        icon: Icons.inventory_2_outlined,
      );
    }
    return LedgerSheet(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            eyebrow: 'Zarflar',
            title: 'Aylık harcama sınırları',
          ),
          const SizedBox(height: 8),
          ...envelopes.map((envelope) {
            final statusColor = envelope.isOver
                ? palette.destructive
                : envelope.isWatch
                ? palette.warning
                : envelope.isSavingsGoal
                ? palette.savings
                : palette.primary;
            final statusLabel = envelope.isOver
                ? 'Aşıldı'
                : envelope.isWatch
                ? 'Dikkat'
                : envelope.isSavingsGoal
                ? 'Birikim'
                : 'Rahat';
            final selected = envelope.slug == _selectedEnvelopeSlug;
            return InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() {
                _selectedEnvelopeSlug = envelope.slug;
                _envelopeEditLimit.text = TlFormat.inputFromApi(
                  envelope.budget,
                );
              }),
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: selected
                      ? palette.secondary.withValues(alpha: 0.45)
                      : palette.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: selected ? palette.primary : palette.border,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            envelope.label,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        StatusPill(label: statusLabel, color: statusColor),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ProgressTrack(
                      value: envelope.progress,
                      color: statusColor,
                      height: 7,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Limit ${TlFormat.money(envelope.budget)}',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ),
                        Text(
                          'Harcanan ${TlFormat.money(envelope.spent)}',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Kalan ${TlFormat.money(envelope.remaining)}',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: envelope.isOver
                                      ? palette.destructive
                                      : palette.foreground,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                        Text(
                          envelope.isSavingsGoal
                              ? 'Günlük hedef ${TlFormat.money(envelope.safeDailyAmount)}'
                              : 'Güvenli günlük ${TlFormat.money(envelope.safeDailyAmount)}',
                          style: Theme.of(context).textTheme.labelSmall,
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
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.goal,
    required this.progress,
    required this.onTap,
  });

  final SavingGoal goal;
  final SavingGoalProgress? progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final color = goal.isAccumulation ? palette.savings : palette.warning;
    final statusLabel =
        progress?.statusText ??
        (goal.isCompleted
            ? 'Tamamlandı'
            : goal.isPaused
            ? 'Duraklatıldı'
            : 'Aktif');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: palette.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  StatusPill(
                    label: goal.isAccumulation ? 'Birikim' : 'Tasarruf',
                    color: color,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      goal.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  StatusPill(label: statusLabel, color: color),
                ],
              ),
              const SizedBox(height: 8),
              ProgressTrack(value: goal.progressRatio, color: color, height: 7),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      goal.isAccumulation
                          ? 'Şu an ${TlFormat.money(goal.currentAmount)} / ${TlFormat.money(goal.targetAmount ?? '0')}'
                          : progress == null
                          ? '${goal.categoryName} · hedef —'
                          : '${goal.categoryName} · hedef ${TlFormat.percent(progress!.progressPercent)}',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                  Text(
                    goal.isAccumulation
                        ? 'Kalan ${TlFormat.moneyFromKurus((TlFormat.parseKurus(goal.targetAmount ?? '0') - TlFormat.parseKurus(goal.currentAmount)).clamp(0, 1 << 62).toInt())}'
                        : 'Kalan limit ${TlFormat.money(progress?.remainingLimit ?? goal.targetSpendingAmount)}',
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: palette.mutedForeground),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right, size: 17),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GoalDetailSheet extends StatefulWidget {
  const GoalDetailSheet({
    super.key,
    required this.goal,
    required this.progress,
    required this.transactions,
    required this.categories,
    required this.onOpenChat,
  });

  final SavingGoal goal;
  final SavingGoalProgress? progress;
  final List<Transaction> transactions;
  final List<Category> categories;
  final VoidCallback onOpenChat;

  @override
  State<GoalDetailSheet> createState() => _GoalDetailSheetState();
}

class _GoalDetailSheetState extends State<GoalDetailSheet> {
  final _contribution = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _contribution.dispose();
    super.dispose();
  }

  Future<void> _update(SavingGoalUpdateInput input, String message) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AppState>().api.updateGoal(widget.goal.id, input);
      if (!mounted) return;
      showAppSnack(context, message);
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Hedef güncellenemedi, tekrar dener misin?';
        _busy = false;
      });
    }
  }

  Future<void> _addContribution() async {
    final kurus = TlFormat.tryParseKurus(_contribution.text);
    if (kurus == null || kurus <= 0) {
      setState(() => _error = 'Katkı tutarını 1250,50 biçiminde gir.');
      return;
    }
    await _update(
      SavingGoalUpdateInput(contributionAmount: TlFormat.toApiAmount(kurus)),
      'Katkı hedefe eklendi.',
    );
  }

  Future<void> _delete() async {
    final confirmed = await confirmDialog(
      context,
      title: 'Hedefi sil',
      message: 'Bu hedefi silmek istediğine emin misin?',
      confirmLabel: 'Sil',
      destructive: true,
    );
    if (!confirmed) return;
    setState(() => _busy = true);
    try {
      await context.read<AppState>().api.deleteGoal(widget.goal.id);
      if (!mounted) return;
      showAppSnack(context, 'Hedef silindi.');
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _busy = false;
      });
    }
  }

  void _askCoach() {
    final goal = widget.goal;
    context.read<AppState>().setPendingChat(
      PendingChat(
        message:
            '${goal.title} adlı ${goal.isAccumulation ? 'birikim' : 'tasarruf'} hedefim için '
            'bütçe koçluğu planı çıkar. Yatırım tavsiyesi verme; harcama ve alışkanlık önerileri ver.',
        source: 'goals',
        title: goal.title,
        createdAt: DateTime.now(),
      ),
    );
    Navigator.of(context).pop(false);
    widget.onOpenChat();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final goal = widget.goal;
    final progress = widget.progress;
    final color = goal.isAccumulation ? palette.savings : palette.warning;
    final related = widget.transactions
        .where((transaction) {
          if (!goal.isReduction || transaction.categoryId != goal.categoryId) {
            return false;
          }
          if (transaction.userId != goal.userId) return false;
          return transaction.isExpense;
        })
        .take(8)
        .toList();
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
                      StatusPill(
                        label: goal.isAccumulation
                            ? 'Birikim hedefi'
                            : 'Tasarruf hedefi',
                        color: color,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        goal.title,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      Text(
                        goal.isAccumulation
                            ? 'Hedef tarih ${TlFormat.date(goal.endDate)}'
                            : '${goal.categoryName} kategorisi',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                StatusPill(
                  label: progress?.statusText ?? goal.statusLabel,
                  color: color,
                ),
              ],
            ),
            const SizedBox(height: 12),
            ProgressTrack(value: goal.progressRatio, color: color, height: 10),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _Metric(
                    label: goal.isAccumulation ? 'Şu an' : 'Harcanan',
                    value: goal.isAccumulation
                        ? TlFormat.money(goal.currentAmount)
                        : TlFormat.money(progress?.actualSpending ?? '0'),
                  ),
                ),
                Expanded(
                  child: _Metric(
                    label: goal.isAccumulation ? 'Hedef' : 'Hedef limit',
                    value: goal.isAccumulation
                        ? TlFormat.money(goal.targetAmount ?? '0')
                        : TlFormat.money(goal.targetSpendingAmount),
                  ),
                ),
                Expanded(
                  child: _Metric(
                    label: 'Kalan',
                    value: goal.isAccumulation
                        ? TlFormat.moneyFromKurus(
                            (TlFormat.parseKurus(goal.targetAmount ?? '0') -
                                    TlFormat.parseKurus(goal.currentAmount))
                                .clamp(0, 1 << 62)
                                .toInt(),
                          )
                        : TlFormat.money(progress?.remainingLimit ?? '0'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (goal.isAccumulation && goal.isActive) ...[
              Text('Katkı ekle', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: AmountField(
                      controller: _contribution,
                      label: 'Katkı tutarı',
                    ),
                  ),
                  const SizedBox(width: 8),
                  PrimaryButton(
                    label: 'Ekle',
                    expanded: false,
                    loading: _busy,
                    onPressed: _addContribution,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Katkı yalnızca hedef ilerlemesini günceller; işlem defterine otomatik gelir/gider yazmaz.',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
            if (goal.isReduction) ...[
              Text(
                'Tasarruf hedeflerinde ilerleme ilgili kategori harcamalarından hesaplanır.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (related.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  '${goal.categoryName} hedefiyle ilgili son hareketler',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 4),
                ...related.map(
                  (transaction) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${transaction.displayMerchant} · ${TlFormat.date(transaction.occurredAt)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        Text(
                          TlFormat.transactionAmount(
                            transaction.amount,
                            transaction.type,
                          ),
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
            if (progress != null && progress.tactics.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'AI taktikleri',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 4),
              ...progress.tactics.map(
                (tactic) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.check_circle_outline, size: 14, color: color),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          tactic,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (progress != null) ...[
              const SizedBox(height: 12),
              Text(
                'İlerleme grafiği',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 6),
              ComparisonBars(
                leftLabel: goal.isAccumulation ? 'Mevcut' : 'Harcanan',
                leftValue: goal.isAccumulation
                    ? (double.tryParse(goal.currentAmount) ?? 0)
                    : (double.tryParse(progress.actualSpending) ?? 0),
                rightLabel: goal.isAccumulation ? 'Hedef' : 'Limit',
                rightValue: goal.isAccumulation
                    ? (double.tryParse(goal.targetAmount ?? '0') ?? 0)
                    : (double.tryParse(goal.targetSpendingAmount) ?? 0),
                leftColor: color,
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              ErrorNote(_error!),
            ],
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (goal.isActive)
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _update(
                            const SavingGoalUpdateInput(status: 'paused'),
                            'Hedef duraklatıldı.',
                          ),
                    icon: const Icon(Icons.pause, size: 16),
                    label: const Text('Duraklat'),
                  )
                else if (goal.isPaused)
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _update(
                            const SavingGoalUpdateInput(status: 'active'),
                            'Hedef yeniden aktif.',
                          ),
                    icon: const Icon(Icons.play_arrow, size: 16),
                    label: const Text('Sürdür'),
                  ),
                if (!goal.isCompleted)
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _update(
                            const SavingGoalUpdateInput(status: 'completed'),
                            'Hedef tamamlandı.',
                          ),
                    icon: const Icon(Icons.check, size: 16),
                    label: const Text('Tamamlandı'),
                  ),
                TextButton.icon(
                  onPressed: _askCoach,
                  icon: const Icon(Icons.auto_awesome, size: 16),
                  label: const Text('Koçtan plan iste'),
                ),
                TextButton.icon(
                  onPressed: _busy ? null : _delete,
                  icon: Icon(
                    Icons.delete_outline,
                    size: 16,
                    color: palette.destructive,
                  ),
                  label: Text(
                    'Sil',
                    style: TextStyle(color: palette.destructive),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelSmall),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(color: palette.foreground, fontSize: 13),
          ),
        ),
      ],
    );
  }
}
