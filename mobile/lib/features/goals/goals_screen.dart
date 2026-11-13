import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/tr_format.dart';
import '../../core/theme/app_colors.dart';
import '../../data/api_client.dart';
import '../../data/models/domain.dart';
import '../../data/models/transaction.dart';
import '../../providers/data_providers.dart';
import '../../providers/providers.dart';
import '../../widgets/common.dart';

/// Hedefler: tasarruf (kategori azaltma) + birikim hedefleri.
/// Kid mode sees the same data with friendlier copy.
class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LedgerPalette p = context.palette;
    final bool isKid = ref.watch(kidModeProvider);
    final AsyncValue<List<SavingGoal>> goals = ref.watch(goalsProvider);

    return Scaffold(
      backgroundColor: p.background,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCreateSheet(context, ref),
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: p.border),
        ),
        icon: const Icon(Icons.add),
        label: Text(isKid ? 'Hedefim' : 'Hedef ekle'),
      ),
      body: RefreshIndicator(
        color: p.primary,
        backgroundColor: p.card,
        onRefresh: () async => bumpDataVersion(ref),
        child: goals.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object e, StackTrace st) => ErrorState(
            message: e is ApiException ? e.detail : 'Hedefler yüklenemedi.',
            onRetry: () => bumpDataVersion(ref),
          ),
          data: (List<SavingGoal> list) {
            if (list.isEmpty) {
              return EmptyState(
                icon: Icons.flag_outlined,
                title: isKid ? 'Bir hedef seç bakalım!' : 'Henüz hedef yok',
                message: isKid
                    ? 'Kumbarana bir amaç seç: bisiklet mi, oyun mu?'
                    : 'Tasarruf hedefi ile bir kategoride harcamayı azaltabilir, '
                        'birikim hedefi ile tatile kadar para biriktirebilirsin.',
                actionLabel: isKid ? 'Hedefim' : 'Hedef ekle',
                onAction: () => _openCreateSheet(context, ref),
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                for (final SavingGoal goal in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: GoalCard(
                      goal: goal,
                      onTap: () => _openDetailSheet(context, ref, goal),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _openDetailSheet(BuildContext context, WidgetRef ref, SavingGoal goal) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => GoalDetailSheet(goal: goal),
    );
  }

  void _openCreateSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const GoalCreateSheet(),
    );
  }
}

/// Goal card with progress bar and status chip.
class GoalCard extends StatelessWidget {
  const GoalCard({super.key, required this.goal, this.onTap});

  final SavingGoal goal;
  final VoidCallback? onTap;

  String get _statusLabel => switch (goal.status) {
        'completed' => 'Tamamlandı',
        'paused' => 'Duraklatıldı',
        _ => 'Aktif',
      };

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    final bool isAccumulation = goal.isAccumulation;
    final double progress = isAccumulation
        ? (double.tryParse(goal.targetAmount ?? '0') ?? 0) > 0
            ? ((double.tryParse(goal.currentAmount) ?? 0) /
                    (double.tryParse(goal.targetAmount ?? '1') ?? 1))
                .clamp(0.0, 1.0)
            : 0.0
        : (double.tryParse(goal.baselineAmount) ?? 0) > 0
            ? 1 -
                (((double.tryParse(goal.targetSpendingAmount) ?? 0) /
                        (double.tryParse(goal.baselineAmount) ?? 1)))
                    .clamp(0.0, 1.0)
            : 0.0;
    final Color statusColor = switch (goal.status) {
      'completed' => p.income,
      'paused' => p.mutedForeground,
      _ => p.primary,
    };

    return HardShadowCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: (isAccumulation ? p.accent : p.primary).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isAccumulation ? Icons.savings_outlined : Icons.trending_down,
                  size: 18,
                  color: isAccumulation ? p.onAccent : p.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  goal.title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: p.foreground,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _statusLabel,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress.clamp(0, 1),
              minHeight: 9,
              backgroundColor: p.input.withValues(alpha: 0.5),
              color: statusColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isAccumulation
                ? '${TrFormat.money(goal.currentAmount)} / ${TrFormat.money(goal.targetAmount ?? '0')} biriktirildi'
                : '${goal.categoryName.isEmpty ? 'Kategori' : goal.categoryName} harcamasını '
                    '${TrFormat.money(goal.targetSpendingAmount)} seviyesine düşürmeyi hedefliyoruz',
            style: TextStyle(fontSize: 12, color: p.mutedForeground),
          ),
        ],
      ),
    );
  }
}

/// Goal detail sheet: progress fetch, tactics, status actions, contribution.
class GoalDetailSheet extends ConsumerStatefulWidget {
  const GoalDetailSheet({super.key, required this.goal});

  final SavingGoal goal;

  @override
  ConsumerState<GoalDetailSheet> createState() => _GoalDetailSheetState();
}

class _GoalDetailSheetState extends ConsumerState<GoalDetailSheet> {
  SavingGoalProgress? _progress;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadProgress();
  }

  Future<void> _loadProgress() async {
    try {
      final SavingGoalProgress progress =
          await ref.read(goalRepoProvider).progress(widget.goal.id);
      if (mounted) {
        setState(() {
          _progress = progress;
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.detail;
          _loading = false;
        });
      }
    }
  }

  Future<void> _updateStatus(String status) async {
    try {
      await ref.read(goalRepoProvider).update(widget.goal.id, {'status': status});
      bumpDataVersion(ref);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.detail, error: true);
    }
  }

  Future<void> _addContribution() async {
    final TextEditingController controller = TextEditingController();
    final double? amount = await showDialog<double>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Katkı ekle'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Tutar',
            suffixText: '₺',
            hintText: '0,00',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () {
              final String normalized = TrFormat.normalizeAmountInput(controller.text.trim());
              Navigator.of(context).pop(double.tryParse(normalized));
            },
            child: const Text('Ekle'),
          ),
        ],
      ),
    );
    if (amount == null || amount <= 0) return;
    try {
      await ref.read(goalRepoProvider).update(widget.goal.id, {
        'contribution_amount': amount.toString(),
      });
      bumpDataVersion(ref);
      await _loadProgress();
      if (mounted) showToast(context, 'Katkı eklendi');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.detail, error: true);
    }
  }

  Future<void> _deleteGoal() async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Hedefi sil'),
        content: const Text('Bu hedef kalıcı olarak silinecek. Devam edelim mi?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Vazgeç')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: context.palette.destructive),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(goalRepoProvider).delete(widget.goal.id);
      bumpDataVersion(ref);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.detail, error: true);
    }
  }

  String get _statusLabelTr => switch (_progress?.statusLabel) {
        'on_track' => 'Yolda gidiyoruz',
        'at_risk' => 'Risk altında',
        'over_limit' => 'Limit aşıldı',
        'completed' => 'Tamamlandı',
        _ => '',
      };

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    final SavingGoal goal = widget.goal;

    return Container(
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      goal.title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: p.foreground,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                ErrorState(message: _error!, onRetry: _loadProgress)
              else ...[
                Text(
                  _statusLabelTr,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: goal.isAccumulation ? p.onAccent : p.primary,
                  ),
                ),
                const SizedBox(height: 12),
                if (goal.isAccumulation) ...[
                  _DetailRow(
                    label: 'Birikmiş',
                    value: TrFormat.money(goal.currentAmount),
                  ),
                  _DetailRow(
                    label: 'Hedef',
                    value: TrFormat.money(goal.targetAmount ?? '0'),
                  ),
                  _DetailRow(
                    label: 'Hedef tarih',
                    value: TrFormat.date(goal.endDate),
                  ),
                  if (goal.monthlyContribution != null)
                    _DetailRow(
                      label: 'Önerilen aylık katkı',
                      value: TrFormat.money(goal.monthlyContribution!),
                    ),
                ] else ...[
                  _DetailRow(
                    label: 'Şu ana kadar harcama',
                    value: TrFormat.money(_progress!.actualSpending),
                  ),
                  _DetailRow(
                    label: 'Hedef harcama',
                    value: TrFormat.money(goal.targetSpendingAmount),
                  ),
                  _DetailRow(
                    label: 'Kalan limit',
                    value: TrFormat.money(_progress!.remainingLimit),
                  ),
                  _DetailRow(
                    label: 'İlerleme',
                    value: '%${double.tryParse(_progress!.progressPercent)?.toStringAsFixed(0) ?? '0'}',
                  ),
                ],
                if (_progress!.tactics.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  SectionHeader(title: 'Taktikler'),
                  for (final String tactic in _progress!.tactics)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(Icons.check_circle_outline, size: 15, color: p.primary),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              tactic,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: p.mutedForeground,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 14),
                Text(
                  'Bu katkı işlem defterine yazılmaz; yalnızca hedef ilerlemesini günceller.',
                  style: TextStyle(fontSize: 10.5, color: p.mutedForeground),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (goal.isAccumulation && goal.status == 'active')
                      OutlinedButton.icon(
                        onPressed: _addContribution,
                        icon: const Icon(Icons.add_card, size: 17),
                        label: const Text('Katkı ekle'),
                      ),
                    if (goal.status == 'active')
                      OutlinedButton(
                        onPressed: () => _updateStatus('paused'),
                        child: const Text('Duraklat'),
                      ),
                    if (goal.status == 'paused')
                      OutlinedButton(
                        onPressed: () => _updateStatus('active'),
                        child: const Text('Yeniden başlat'),
                      ),
                    if (goal.status != 'completed')
                      OutlinedButton(
                        onPressed: () => _updateStatus('completed'),
                        child: const Text('Tamamlandı'),
                      ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(foregroundColor: p.destructive),
                      onPressed: _deleteGoal,
                      child: const Text('Sil'),
                    ),
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        context.go('/chat');
                      },
                      icon: const Icon(Icons.auto_awesome, size: 16),
                      label: const Text('Koçtan plan iste'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: p.mutedForeground)),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: p.foreground,
            ),
          ),
        ],
      ),
    );
  }
}

/// Create goal sheet: tasarruf (kategori + %azaltma) veya birikim (tutar + tarih).
class GoalCreateSheet extends ConsumerStatefulWidget {
  const GoalCreateSheet({super.key});

  @override
  ConsumerState<GoalCreateSheet> createState() => _GoalCreateSheetState();
}

class _GoalCreateSheetState extends ConsumerState<GoalCreateSheet> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _targetAmount = TextEditingController();
  final TextEditingController _currentAmount = TextEditingController();
  final TextEditingController _monthly = TextEditingController();
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  String _goalType = 'expense_reduction';
  String? _categoryId;
  int _reductionPercent = 15;
  DateTime _targetDate = DateTime.now().add(const Duration(days: 90));
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _targetAmount.dispose();
    _currentAmount.dispose();
    _monthly.dispose();
    super.dispose();
  }

  Future<void> _pickTargetDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _targetDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
      locale: const Locale('tr', 'TR'),
      helpText: 'Hedef tarihi',
    );
    if (picked != null) setState(() => _targetDate = picked);
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final Map<String, dynamic> body = <String, dynamic>{
      'goal_type': _goalType,
      'target_date': _targetDate.toUtc().toIso8601String(),
    };
    final List<Category> categories =
        ref.read(categoriesProvider).valueOrNull ?? const <Category>[];
    if (_goalType == 'expense_reduction') {
      final Category? selected = categories.where((c) => c.id == _categoryId).firstOrNull;
      body
        ..['category_id'] = _categoryId
        ..['category_name'] = selected?.name
        ..['target_reduction_percent'] = _reductionPercent
        ..['title'] = _title.text.trim().isEmpty
            ? '${selected?.name ?? 'Kategori'} harcamasını azalt'
            : _title.text.trim();
    } else {
      body
        ..['title'] = _title.text.trim().isEmpty ? 'Birikim hedefim' : _title.text.trim()
        ..['target_amount'] = TrFormat.normalizeAmountInput(_targetAmount.text.trim())
        ..['current_amount'] = _currentAmount.text.trim().isEmpty
            ? '0'
            : TrFormat.normalizeAmountInput(_currentAmount.text.trim());
      if (_monthly.text.trim().isNotEmpty) {
        body['monthly_contribution'] = TrFormat.normalizeAmountInput(_monthly.text.trim());
      }
    }
    try {
      await ref.read(goalRepoProvider).create(body);
      bumpDataVersion(ref);
      if (mounted) {
        Navigator.of(context).pop();
        showToast(context, 'Hedef oluşturuldu');
      }
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.detail, error: true);
    } catch (_) {
      if (mounted) showToast(context, 'Bir sorun çıktı, tekrar dener misin?', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    final List<Category> categories =
        ref.watch(categoriesProvider).valueOrNull ?? const <Category>[];

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: p.border)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Yeni hedef',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: p.foreground,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'expense_reduction',
                        label: Text('Tasarruf'),
                        icon: Icon(Icons.trending_down, size: 17),
                      ),
                      ButtonSegment(
                        value: 'accumulation',
                        label: Text('Birikim'),
                        icon: Icon(Icons.savings_outlined, size: 17),
                      ),
                    ],
                    selected: {_goalType},
                    onSelectionChanged: (Set<String> s) => setState(() => _goalType = s.first),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _goalType == 'expense_reduction'
                        ? 'Bir kategorideki harcamayı bu ay azaltmayı hedefle.'
                        : 'Tatil, okul veya acil durum için belirli bir tutara ulaş.',
                    style: TextStyle(fontSize: 11.5, color: p.mutedForeground),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _title,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: _goalType == 'expense_reduction'
                          ? 'Hedef adı (isteğe bağlı)'
                          : 'Hedef adı (örn. Yaz tatili)',
                      prefixIcon: const Icon(Icons.label_outline, size: 20),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_goalType == 'expense_reduction') ...[
                    DropdownButtonFormField<String>(
                      initialValue: _categoryId,
                      decoration: const InputDecoration(
                        labelText: 'Kategori',
                        prefixIcon: Icon(Icons.category_outlined, size: 20),
                      ),
                      items: [
                        for (final Category c in categories)
                          DropdownMenuItem<String>(value: c.id, child: Text(c.name)),
                      ],
                      validator: (String? v) =>
                          v == null ? 'Bir kategori seçmelisin.' : null,
                      onChanged: (String? v) => setState(() => _categoryId = v),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Azaltma oranı: %$_reductionPercent',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: p.foreground,
                      ),
                    ),
                    Slider(
                      value: _reductionPercent.toDouble(),
                      min: 5,
                      max: 50,
                      divisions: 9,
                      label: '%$_reductionPercent',
                      activeColor: p.primary,
                      onChanged: (double v) => setState(() => _reductionPercent = v.round()),
                    ),
                  ] else ...[
                    TextFormField(
                      controller: _targetAmount,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Hedef tutar',
                        suffixText: '₺',
                        prefixIcon: Icon(Icons.flag_outlined, size: 20),
                      ),
                      validator: (String? v) {
                        final String n = TrFormat.normalizeAmountInput(v ?? '');
                        if (!TrFormat.isValidAmount(n) || double.parse(n) <= 0) {
                          return 'Geçerli bir hedef tutar gir.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _currentAmount,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Başlangıç tutarı (varsa)',
                        suffixText: '₺',
                        prefixIcon: Icon(Icons.savings_outlined, size: 20),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _monthly,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Önerilen aylık katkı (isteğe bağlı)',
                        suffixText: '₺',
                        prefixIcon: Icon(Icons.event_repeat_outlined, size: 20),
                      ),
                    ),
                    const SizedBox(height: 14),
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: _pickTargetDate,
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Hedef tarihi',
                          prefixIcon: Icon(Icons.event_outlined, size: 20),
                        ),
                        child: Text(
                          TrFormat.date(_targetDate),
                          style: TextStyle(fontSize: 14, color: p.foreground),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _saving ? null : _submit,
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                    child: _saving
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.4, color: p.onPrimary),
                          )
                        : const Text('Hedefi oluştur'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
