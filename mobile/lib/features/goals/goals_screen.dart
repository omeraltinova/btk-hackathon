import 'dart:math' as math;

import 'package:cuzdan_kocu/core/network/api_error.dart';
import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/utils/money_input.dart';
import 'package:cuzdan_kocu/core/widgets/app_toast.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/features/goals/widgets/envelopes_panel.dart';
import 'package:cuzdan_kocu/models/finance_models.dart';
import 'package:cuzdan_kocu/models/goal_models.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:cuzdan_kocu/state/goals_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class _GoalTemplate {
  const _GoalTemplate(this.label, this.title, this.amount);
  final String label;
  final String title;
  final String amount;
}

const List<_GoalTemplate> _adultTemplates = <_GoalTemplate>[
  _GoalTemplate('Bayram parası — 1.000 ₺', 'Bayram parası', '1000'),
  _GoalTemplate('Diş parası — 500 ₺', 'Diş parası', '500'),
  _GoalTemplate('Yeni okul — 2.500 ₺', 'Yeni okul', '2500'),
  _GoalTemplate('Doğum günü hediyesi — 750 ₺', 'Doğum günü hediyesi', '750'),
  _GoalTemplate('Acil durum — 5.000 ₺', 'Acil durum', '5000'),
];

const List<_GoalTemplate> _kidTemplates = <_GoalTemplate>[
  _GoalTemplate('Kumbara — 200 ₺', 'Kumbara', '200'),
  _GoalTemplate('Bayram param — 300 ₺', 'Bayram param', '300'),
  _GoalTemplate('Oyuncak — 500 ₺', 'Oyuncak', '500'),
  _GoalTemplate('Dondurma bütçem — 100 ₺', 'Dondurma bütçem', '100'),
];

String _goalStatusLabel(
  SavingGoalModel goal,
  SavingGoalProgressModel? progress,
) {
  if (goal.isPaused) return 'Duraklatıldı';
  if (goal.isCompleted) return 'Tamamlandı';
  if (progress == null) return 'Yükleniyor';
  return switch (progress.statusLabel) {
    'on_track' => 'İyi gidiyor',
    'at_risk' => 'Riskte',
    'over_limit' => 'Limit aşıldı',
    'completed' => 'Tamamlandı',
    _ => 'Aktif',
  };
}

/// Smart Saving Goals + Envelopes screen (`/goals`) matching `SavingGoalsClient.tsx`.
class GoalsScreen extends ConsumerStatefulWidget {
  const GoalsScreen({
    super.key,
    this.initialSurface = 'goals',
    this.initialGoalId,
    this.initialEnvelopeSlug,
  });

  final String initialSurface; // 'goals' | 'envelopes'
  final String? initialGoalId;
  final String? initialEnvelopeSlug;

  @override
  ConsumerState<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends ConsumerState<GoalsScreen> {
  late String _surface;
  String _createMode = 'accumulation'; // 'accumulation' | 'expense_reduction'
  String? _selectedGoalId;

  // Accumulation creation form
  final _titleCtrl = TextEditingController(text: 'Tatil birikimi');
  final _targetAmountCtrl = TextEditingController(text: '20000');
  final _currentAmountCtrl = TextEditingController(text: '0');
  late DateTime _targetDate;

  // Expense reduction creation form
  String? _selectedCategoryId;
  final _reductionPctCtrl = TextEditingController(text: '15');

  // Contribution input
  final _contribCtrl = TextEditingController();
  String? _formError;

  @override
  void initState() {
    super.initState();
    _surface = widget.initialSurface;
    _selectedGoalId = widget.initialGoalId;
    final now = DateTime.now();
    _targetDate = DateTime(now.year + 1, now.month, now.day);
  }

  @override
  void didUpdateWidget(covariant GoalsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSurface != oldWidget.initialSurface) {
      _surface = widget.initialSurface;
    }
    if (widget.initialGoalId != null &&
        widget.initialGoalId != oldWidget.initialGoalId) {
      _selectedGoalId = widget.initialGoalId;
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _targetAmountCtrl.dispose();
    _currentAmountCtrl.dispose();
    _reductionPctCtrl.dispose();
    _contribCtrl.dispose();
    super.dispose();
  }

  void _applyTemplate(_GoalTemplate tpl) {
    final now = DateTime.now();
    setState(() {
      _createMode = 'accumulation';
      _titleCtrl.text = tpl.title;
      _targetAmountCtrl.text = tpl.amount;
      _currentAmountCtrl.text = '0';
      _targetDate = DateTime(now.year, now.month + 6, now.day);
      _formError = null;
    });
  }

  Future<void> _submitCreateGoal(List<CategoryModel> categories) async {
    setState(() => _formError = null);

    if (_createMode == 'accumulation') {
      final normTarget = normalizeAmountInput(_targetAmountCtrl.text);
      final normCurrent = normalizeAmountInput(
        _currentAmountCtrl.text.trim().isEmpty ? '0' : _currentAmountCtrl.text,
      );
      if (!isValidAmount(normTarget) || !isValidAmount(normCurrent)) {
        setState(
          () => _formError = 'Birikim tutarını 1250,50 biçiminde girer misin?',
        );
        return;
      }
      try {
        await ref
            .read(goalsProvider.notifier)
            .createAccumulationGoal(
              title: _titleCtrl.text,
              targetAmount: normTarget,
              currentAmount: normCurrent,
              targetDate: _targetDate,
            );
        if (mounted) showAppToast(context, 'Birikim hedefi oluşturuldu.');
      } on ApiError catch (err) {
        setState(() => _formError = err.detail);
      } catch (_) {
        setState(() => _formError = 'Hedef oluşturulamadı.');
      }
    } else {
      final catId =
          _selectedCategoryId ??
          (categories.isNotEmpty ? categories.first.id : null);
      if (catId == null) {
        setState(() => _formError = 'Önce bir gider kategorisi seç.');
        return;
      }
      try {
        await ref
            .read(goalsProvider.notifier)
            .createReductionGoal(
              categoryId: catId,
              targetReductionPercent: normalizeAmountInput(
                _reductionPctCtrl.text,
              ),
            );
        if (mounted) showAppToast(context, 'Tasarruf hedefi oluşturuldu.');
      } on ApiError catch (err) {
        setState(() => _formError = err.detail);
      } catch (_) {
        setState(() => _formError = 'Hedef oluşturulamadı.');
      }
    }
  }

  Future<void> _submitContribution(SavingGoalModel goal) async {
    final norm = normalizeAmountInput(_contribCtrl.text);
    if (!isValidAmount(norm) || amountToKurus(norm) <= 0) {
      showAppToast(
        context,
        'Katkı tutarını 1250,50 biçiminde girer misin?',
        isError: true,
      );
      return;
    }
    try {
      await ref.read(goalsProvider.notifier).contributeToGoal(goal.id, norm);
      _contribCtrl.clear();
      if (mounted) showAppToast(context, 'Katkı hedefe eklendi.');
    } on ApiError catch (err) {
      if (mounted) showAppToast(context, err.detail, isError: true);
    } catch (_) {
      if (mounted) {
        showAppToast(context, 'Hedef güncellenemedi.', isError: true);
      }
    }
  }

  Future<void> _updateStatus(SavingGoalModel goal, String nextStatus) async {
    try {
      await ref
          .read(goalsProvider.notifier)
          .updateGoalStatus(goal.id, nextStatus);
      if (!mounted) return;
      final msg = switch (nextStatus) {
        'active' => 'Hedef yeniden aktif.',
        'paused' => 'Hedef duraklatıldı.',
        _ => 'Hedef tamamlandı.',
      };
      showAppToast(context, msg);
    } on ApiError catch (err) {
      if (mounted) showAppToast(context, err.detail, isError: true);
    } catch (_) {
      if (mounted) {
        showAppToast(context, 'Hedef güncellenemedi.', isError: true);
      }
    }
  }

  Future<void> _deleteGoal(SavingGoalModel goal) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hedefi sil'),
        content: const Text('Bu hedefi silmek istediğine emin misin?'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ctx.colors.destructive,
              foregroundColor: ctx.colors.destructiveForeground,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(goalsProvider.notifier).deleteGoal(goal.id);
      setState(() => _selectedGoalId = null);
      if (mounted) showAppToast(context, 'Hedef silindi.');
    } on ApiError catch (err) {
      if (mounted) showAppToast(context, err.detail, isError: true);
    } catch (_) {
      if (mounted) showAppToast(context, 'Hedef silinemedi.', isError: true);
    }
  }

  Future<void> _askCoachForPlan(SavingGoalModel goal) async {
    final goalTypeLabel = goal.isAccumulation ? 'birikim' : 'tasarruf';
    final store = ref.read(localStoreProvider);
    await store.writePendingChatMessage(
      source: 'dashboard',
      title: '${goal.title} için plan',
      startNew: true,
      message:
          '${goal.title} adlı $goalTypeLabel hedefim için bütçe koçluğu planı çıkar. Yatırım tavsiyesi verme; harcama alışkanlıkları, haftalık takip ve güvenli katkı önerileriyle açıkla.',
    );
    await store.clearActiveConversationId();
    if (mounted) context.go('/chat');
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(goalsProvider);
    final isKid = ref.watch(isKidModeProvider);
    final c = context.colors;

    ref.listen<String?>(goalsProvider.select((s) => s.milestoneAnnouncement), (
      _,
      next,
    ) {
      if (next != null && mounted) {
        showAppToast(context, next, duration: const Duration(seconds: 4));
        ref.read(goalsProvider.notifier).clearMilestone();
      }
    });

    final selectedGoal = state.goals.isEmpty
        ? null
        : state.goals.firstWhere(
            (g) => g.id == _selectedGoalId,
            orElse: () => state.goals.first,
          );
    final selectedProgress = selectedGoal != null
        ? state.progressByGoalId[selectedGoal.id]
        : null;

    final templates = isKid ? _kidTemplates : _adultTemplates;
    final defaultCatId = state.categories.isNotEmpty
        ? state.categories.first.id
        : null;
    final activeCatId =
        state.categories.any((cat) => cat.id == _selectedCategoryId)
        ? _selectedCategoryId
        : defaultCatId;

    return RefreshIndicator(
      onRefresh: () => ref.read(goalsProvider.notifier).loadAll(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: <Widget>[
          // Hedefler | Zarflar surface switcher
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(c.isKid ? 24 : 20),
              border: Border.all(color: c.border),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _SurfaceTab(
                    title: 'Hedefler',
                    subtitle: 'Birikim ve tasarruf planları',
                    selected: _surface == 'goals',
                    onTap: () {
                      setState(() => _surface = 'goals');
                      context.go(
                        selectedGoal != null
                            ? '/goals?hedef=${selectedGoal.id}'
                            : '/goals',
                      );
                    },
                  ),
                ),
                Expanded(
                  child: _SurfaceTab(
                    title: 'Zarflar',
                    subtitle: 'Aylık harcama sınırları',
                    selected: _surface == 'envelopes',
                    onTap: () {
                      setState(() => _surface = 'envelopes');
                      context.go('/goals?sekme=zarflar');
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (state.error != null) ...<Widget>[
            ErrorCallout(message: state.error!),
            const SizedBox(height: 12),
          ],
          if (_surface == 'envelopes')
            EnvelopesPanel(initialSlug: widget.initialEnvelopeSlug)
          else ...<Widget>[
            // Goal Creation Hero
            ReceiptTapeCard(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const StampLabel(text: 'Akıllı hedefler', rotate: false),
                  const SizedBox(height: 10),
                  Text(
                    'Birikimi ve tasarrufu aynı defterde izle',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Birikim hedefi belirli bir tutara ulaşmayı, tasarruf hedefi ise bir gider kategorisini kontrollü azaltmayı takip eder. İkisi de yatırım tavsiyesi değil, bütçe koçluğudur.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _GoalTypeChoice(
                          icon: LucideIcons.piggyBank,
                          title: 'Birikim',
                          subtitle: 'Bir tutara ulaşmak için para ayırma',
                          selected: _createMode == 'accumulation',
                          tone: c.primary,
                          onTap: () => setState(() {
                            _createMode = 'accumulation';
                            _formError = null;
                          }),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _GoalTypeChoice(
                          icon: LucideIcons.target,
                          title: 'Tasarruf',
                          subtitle: 'Bir gider kategorisini azaltma',
                          selected: _createMode == 'expense_reduction',
                          tone: c.accent,
                          onTap: () => setState(() {
                            _createMode = 'expense_reduction';
                            _formError = null;
                          }),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (_formError != null) ...<Widget>[
                    ErrorCallout(message: _formError!),
                    const SizedBox(height: 10),
                  ],
                  if (_createMode == 'accumulation') ...<Widget>[
                    // Quick Turkish Cultural Templates Rail
                    Row(
                      children: <Widget>[
                        Text(
                          'HIZLI:',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(fontSize: 10.5),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SizedBox(
                            height: 34,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: templates.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 6),
                              itemBuilder: (_, i) => ActionChip(
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  templates[i].label,
                                  style: const TextStyle(fontSize: 12),
                                ),
                                onPressed: () => _applyTemplate(templates[i]),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _titleCtrl,
                      decoration: const InputDecoration(labelText: 'Hedef adı'),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: _targetAmountCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Hedef tutar',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _currentAmountCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Şu an ayrılan tutar',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _targetDate,
                          firstDate: DateTime.now().add(
                            const Duration(days: 1),
                          ),
                          lastDate: DateTime(2040),
                          locale: const Locale('tr', 'TR'),
                        );
                        if (picked != null) {
                          setState(() => _targetDate = picked);
                        }
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Hedef tarih',
                          suffixIcon: Icon(LucideIcons.calendar, size: 18),
                        ),
                        child: Text(
                          formatDateKeyTR(formatIsoDateOnly(_targetDate)),
                        ),
                      ),
                    ),
                  ] else ...<Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          flex: 3,
                          child: DropdownButtonFormField<String>(
                            initialValue: activeCatId,
                            decoration: const InputDecoration(
                              labelText: 'Kategori',
                            ),
                            items: state.categories
                                .map(
                                  (cat) => DropdownMenuItem<String>(
                                    value: cat.id,
                                    child: Text(cat.name),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) =>
                                setState(() => _selectedCategoryId = v),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _reductionPctCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Azaltma (%)',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: state.isSaving
                        ? null
                        : () => _submitCreateGoal(state.categories),
                    icon: Icon(
                      _createMode == 'accumulation'
                          ? LucideIcons.piggyBank
                          : LucideIcons.target,
                      size: 17,
                    ),
                    label: const Text('Hedef oluştur'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Grouped Goals List
            LedgerSheet(
              showBinderHoles: false,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'HEDEFLER',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  Text(
                    'Birikim ve tasarruf',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  if (state.isLoading && state.goals.isEmpty)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (state.goals.isEmpty)
                    Text(
                      'Henüz hedef yok. Birikim tutarı veya gider azaltma hedefiyle başlayabilirsin.',
                      style: Theme.of(context).textTheme.bodySmall,
                    )
                  else ...<Widget>[
                    _GoalGroupHeader(
                      title: 'Birikim hedefleri',
                      subtitle: 'Tatil, okul masrafı veya acil durum gibi tutara bağlı planlar.',
                      count: state.accumulationGoals.length,
                    ),
                    const SizedBox(height: 8),
                    for (final goal in state.accumulationGoals) ...<Widget>[
                      _GoalRowCard(
                        goal: goal,
                        progress: state.progressByGoalId[goal.id],
                        selected: selectedGoal?.id == goal.id,
                        onTap: () => setState(() => _selectedGoalId = goal.id),
                      ),
                      const SizedBox(height: 8),
                    ],
                    const SizedBox(height: 8),
                    _GoalGroupHeader(
                      title: 'Tasarruf hedefleri',
                      subtitle: 'Market, eğlence veya fatura gibi giderleri kontrollü azaltma planları.',
                      count: state.reductionGoals.length,
                    ),
                    const SizedBox(height: 8),
                    for (final goal in state.reductionGoals) ...<Widget>[
                      _GoalRowCard(
                        goal: goal,
                        progress: state.progressByGoalId[goal.id],
                        selected: selectedGoal?.id == goal.id,
                        onTap: () => setState(() => _selectedGoalId = goal.id),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ],
              ),
            ),
            if (selectedGoal != null) ...<Widget>[
              const SizedBox(height: 16),
              _SelectedGoalDetailCard(
                goal: selectedGoal,
                progress: selectedProgress,
                transactions: state.transactions,
                contribCtrl: _contribCtrl,
                isSaving: state.isSaving,
                onContribute: () => _submitContribution(selectedGoal),
                onUpdateStatus: (status) => _updateStatus(selectedGoal, status),
                onAskCoach: () => _askCoachForPlan(selectedGoal),
                onDelete: () => _deleteGoal(selectedGoal),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _SurfaceTab extends StatelessWidget {
  const _SurfaceTab({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? c.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: selected ? c.primaryForeground : c.foreground,
              ),
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: 11,
                color: selected
                    ? c.primaryForeground.withValues(alpha: 0.8)
                    : c.mutedForeground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoalTypeChoice extends StatelessWidget {
  const _GoalTypeChoice({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.tone,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final Color tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? tone.withValues(alpha: 0.16) : c.background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? tone : c.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon, size: 15, color: c.foreground),
                const SizedBox(width: 6),
                Text(title, style: Theme.of(context).textTheme.titleSmall),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoalGroupHeader extends StatelessWidget {
  const _GoalGroupHeader({
    required this.title,
    required this.subtitle,
    required this.count,
  });

  final String title;
  final String subtitle;
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: c.border),
          ),
          child: Text('$count', style: Theme.of(context).textTheme.labelMedium),
        ),
      ],
    );
  }
}

class _GoalRowCard extends StatelessWidget {
  const _GoalRowCard({
    required this.goal,
    required this.progress,
    required this.selected,
    required this.onTap,
  });

  final SavingGoalModel goal;
  final SavingGoalProgressModel? progress;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isAcc = goal.isAccumulation;
    final tone = isAcc ? c.primary : c.accent;
    final remainingStr = isAcc
        ? (progress?.remainingAmount ?? goal.targetAmount ?? '0')
        : (progress?.remainingLimit ?? goal.targetSpendingAmount);
    final pct = (progress?.clampedPercent ?? 0) / 100;

    return LedgerCard(
      onTap: onTap,
      padding: const EdgeInsets.all(13),
      backgroundColor: selected
          ? tone.withValues(alpha: isAcc ? 0.14 : 0.24)
          : tone.withValues(alpha: isAcc ? 0.06 : 0.11),
      borderColor: selected ? tone : tone.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              ActiveBadge(
                text: isAcc ? 'Birikim' : 'Tasarruf',
                icon: isAcc ? LucideIcons.piggyBank : LucideIcons.target,
                backgroundColor: c.card,
                foregroundColor: c.foreground,
                borderColor: c.border,
              ),
              const Spacer(),
              ActiveBadge(
                text: _goalStatusLabel(goal, progress),
                backgroundColor: c.card.withValues(alpha: 0.9),
                foregroundColor: c.foreground,
                borderColor: c.border,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(goal.title, style: Theme.of(context).textTheme.titleMedium),
          Text(
            isAcc ? 'Hedef tutar' : goal.categoryName,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 6,
              backgroundColor: c.background.withValues(alpha: 0.8),
              valueColor: AlwaysStoppedAnimation<Color>(
                isAcc ? c.primary : c.accentForeground,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                isAcc ? 'Kalan' : 'Kalan limit',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              MoneyText(
                formatKurus(amountToKurus(remainingStr)),
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SelectedGoalDetailCard extends StatelessWidget {
  const _SelectedGoalDetailCard({
    required this.goal,
    required this.progress,
    required this.transactions,
    required this.contribCtrl,
    required this.isSaving,
    required this.onContribute,
    required this.onUpdateStatus,
    required this.onAskCoach,
    required this.onDelete,
  });

  final SavingGoalModel goal;
  final SavingGoalProgressModel? progress;
  final List<TransactionModel> transactions;
  final TextEditingController contribCtrl;
  final bool isSaving;
  final VoidCallback onContribute;
  final ValueChanged<String> onUpdateStatus;
  final VoidCallback onAskCoach;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isAcc = goal.isAccumulation;
    final tone = isAcc ? c.primary : c.accent;

    final relatedExpenses = (!isAcc && goal.categoryId != null)
        ? transactions
              .where(
                (tx) =>
                    tx.type == 'expense' &&
                    tx.userId == goal.userId &&
                    tx.categoryId == goal.categoryId,
              )
              .take(8)
              .toList()
        : const <TransactionModel>[];

    final actualKurus = isAcc
        ? amountToKurus(goal.currentAmount)
        : amountToKurus(progress?.actualSpending ?? '0');
    final targetKurus = isAcc
        ? amountToKurus(goal.targetAmount ?? '0')
        : amountToKurus(goal.targetSpendingAmount);
    final maxBar = math.max(math.max(actualKurus, targetKurus), 1);

    return LedgerCard(
      padding: const EdgeInsets.all(18),
      backgroundColor: tone.withValues(alpha: isAcc ? 0.08 : 0.14),
      borderColor: tone.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              ActiveBadge(
                text: isAcc ? 'Birikim hedefi' : 'Tasarruf hedefi',
                icon: isAcc ? LucideIcons.piggyBank : LucideIcons.target,
                backgroundColor: c.card,
                foregroundColor: c.foreground,
                borderColor: c.border,
              ),
              const Spacer(),
              ActiveBadge(
                text: _goalStatusLabel(goal, progress),
                backgroundColor: c.card,
                foregroundColor: c.foreground,
                borderColor: c.border,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(goal.title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 3),
          Text(
            isAcc
                ? 'Birikim ilerlemesi, kalan tutar ve aylık katkı planı.'
                : '${goal.categoryName} harcaması için hedef limit ve taktikler.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          // Actions box
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.card.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'HEDEF AKSİYONLARI',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                const SizedBox(height: 8),
                if (isAcc && goal.isActive) ...<Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: contribCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            hintText: 'Katkı tutarı',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: isSaving ? null : onContribute,
                        icon: const Icon(LucideIcons.plus, size: 15),
                        label: const Text('Katkı ekle'),
                      ),
                    ],
                  ),
                ] else
                  Text(
                    isAcc ? 'Bu hedef aktif değil; yeni katkı eklenmiyor.' : 'Tasarruf hedeflerinde ilerleme ilgili kategori harcamalarından hesaplanır.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    if (goal.isPaused)
                      OutlinedButton.icon(
                        onPressed: isSaving
                            ? null
                            : () => onUpdateStatus('active'),
                        icon: const Icon(LucideIcons.circlePlay, size: 15),
                        label: const Text('Sürdür'),
                      )
                    else
                      OutlinedButton.icon(
                        onPressed: (isSaving || !goal.isActive)
                            ? null
                            : () => onUpdateStatus('paused'),
                        icon: const Icon(LucideIcons.circlePause, size: 15),
                        label: const Text('Duraklat'),
                      ),
                    OutlinedButton.icon(
                      onPressed: (isSaving || goal.isCompleted)
                          ? null
                          : () => onUpdateStatus('completed'),
                      icon: const Icon(LucideIcons.circleCheck, size: 15),
                      label: const Text('Tamamlandı'),
                    ),
                    FilledButton.icon(
                      onPressed: onAskCoach,
                      icon: const Icon(LucideIcons.messageCircle, size: 15),
                      label: const Text('Koçtan plan iste'),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: c.destructive,
                      ),
                      onPressed: isSaving ? null : onDelete,
                      icon: const Icon(LucideIcons.trash2, size: 15),
                      label: const Text('Sil'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (progress == null)
            Text(
              'Hedef detayı yükleniyor.',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else ...<Widget>[
            // 4 KPI Tiles
            Row(
              children: <Widget>[
                Expanded(
                  child: _GoalKpiBox(
                    label: isAcc ? 'Şu an' : 'Şu ana kadar',
                    value: formatKurus(actualKurus),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _GoalKpiBox(
                    label: isAcc ? 'Hedef tutar' : 'Hedef limit',
                    value: formatKurus(targetKurus),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: _GoalKpiBox(
                    label: isAcc ? 'Kalan' : 'Kalan limit',
                    value: formatKurus(
                      amountToKurus(
                        isAcc
                            ? progress!.remainingAmount
                            : progress!.remainingLimit,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _GoalKpiBox(
                    label: isAcc ? 'Hedef tarih' : 'Dönem',
                    value: isAcc
                        ? formatDateTR(goal.endDate)
                        : '${formatDateTR(goal.startDate)}-${formatDateTR(goal.endDate)}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // Progress Bar Comparison
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.card.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'İLERLEME GRAFİĞİ',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  const SizedBox(height: 10),
                  _GoalCompareBar(
                    label: isAcc ? 'Şu an' : 'Bu ay harcama',
                    amountText: formatKurus(actualKurus),
                    fraction: actualKurus > 0
                        ? (actualKurus / maxBar).clamp(0.06, 1.0)
                        : 0,
                    color: isAcc ? c.primary : c.accent,
                  ),
                  const SizedBox(height: 8),
                  _GoalCompareBar(
                    label: isAcc ? 'Hedef' : 'Hedef limit',
                    amountText: formatKurus(targetKurus),
                    fraction: targetKurus > 0
                        ? (targetKurus / maxBar).clamp(0.06, 1.0)
                        : 0,
                    color: c.mutedForeground.withValues(alpha: 0.55),
                  ),
                ],
              ),
            ),
            if (progress!.tactics.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.card.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'AI TAKTİKLERİ',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const SizedBox(height: 8),
                    for (final tactic in progress!.tactics) ...<Widget>[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        margin: const EdgeInsets.only(bottom: 6),
                        decoration: BoxDecoration(
                          color: c.muted.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          tactic,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: c.foreground),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (!isAcc && goal.categoryId != null) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.card.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${goal.categoryName.toUpperCase()} HEDEFİYLE İLGİLİ SON HAREKETLER',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const SizedBox(height: 8),
                    if (relatedExpenses.isEmpty)
                      Text(
                        'Bu hedefe ait yakın zamanda kayıtlı bir harcama bulunamadı.',
                        style: Theme.of(context).textTheme.bodySmall,
                      )
                    else
                      for (final tx in relatedExpenses)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      (tx.merchant?.trim().isNotEmpty ?? false)
                                          ? tx.merchant!.trim()
                                          : (tx.description
                                                    ?.trim()
                                                    .isNotEmpty ??
                                                false)
                                          ? tx.description!.trim()
                                          : 'Harcama',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                    Text(
                                      formatDateTR(tx.occurredAt),
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              MoneyText(
                                formatKurus(amountToKurus(tx.amount)),
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w900),
                              ),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _GoalKpiBox extends StatelessWidget {
  const _GoalKpiBox({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: c.card.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          MoneyText(
            value,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }
}

class _GoalCompareBar extends StatelessWidget {
  const _GoalCompareBar({
    required this.label,
    required this.amountText,
    required this.fraction,
    required this.color,
  });

  final String label;
  final String amountText;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            MoneyText(
              amountText,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 8,
            backgroundColor: c.muted,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
