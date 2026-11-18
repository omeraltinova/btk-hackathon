// Saving Goals & Envelopes hub mirroring `SavingGoalsClient.tsx`:
// - Segmented switcher (`Hedefler` / `Zarflar`, with `Zarflar` hidden in KidLite)
// - `Birikim` (accumulation) & `Tasarruf` (expense_reduction) creation
// - Cultural Turkish quick templates (5 Adult, 4 Kid)
// - Goal progress detail, manual contribution with %25/%50/%75/%100 milestone
//   celebration SnackBars, pause/resume/complete/delete, `Koçtan plan iste`,
//   AI tactics, and `RelatedSpendingList`.

import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/ledger_primitives.dart';
import 'envelopes_view.dart';

const List<({String title, String amount, String label})> _kAdultTemplates =
    <({String title, String amount, String label})>[
      (
        title: 'Bayram parası',
        amount: '1000',
        label: 'Bayram parası — 1.000 ₺',
      ),
      (title: 'Diş parası', amount: '500', label: 'Diş parası — 500 ₺'),
      (title: 'Yeni okul', amount: '2500', label: 'Yeni okul — 2.500 ₺'),
      (
        title: 'Doğum günü hediyesi',
        amount: '750',
        label: 'Doğum günü hediyesi — 750 ₺',
      ),
      (title: 'Acil durum', amount: '5000', label: 'Acil durum — 5.000 ₺'),
    ];

const List<({String title, String amount, String label})> _kKidTemplates =
    <({String title, String amount, String label})>[
      (title: 'Kumbara', amount: '200', label: 'Kumbara — 200 ₺'),
      (title: 'Bayram param', amount: '300', label: 'Bayram param — 300 ₺'),
      (title: 'Oyuncak', amount: '500', label: 'Oyuncak — 500 ₺'),
      (
        title: 'Dondurma bütçem',
        amount: '100',
        label: 'Dondurma bütçem — 100 ₺',
      ),
    ];

const List<({int threshold, String message})> _kGoalMilestones =
    <({int threshold, String message})>[
      (threshold: 25, message: "Güzel başlangıç! Hedefin %25'ine ulaştın."),
      (threshold: 50, message: "Yarısını geçtin. Hedefin %50'si tamam."),
      (threshold: 75, message: "Son düzlük. Hedefin %75'ine ulaştın."),
      (threshold: 100, message: 'Hedef tamamlandı. Harika iş!'),
    ];

class GoalsScreen extends StatefulWidget {
  const GoalsScreen({super.key, this.showEnvelopes = false});

  final bool showEnvelopes;

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {
  late bool _envelopesTab;
  String _goalMode = 'accumulation'; // 'accumulation' | 'expense_reduction'
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _targetAmountCtrl = TextEditingController();
  final TextEditingController _currentAmountCtrl = TextEditingController(
    text: '0',
  );
  final TextEditingController _reductionPctCtrl = TextEditingController(
    text: '20',
  );
  final TextEditingController _contributionCtrl = TextEditingController();
  late DateTime _targetDate;
  String _reductionCategoryId = '';

  List<SavingGoal> _goals = <SavingGoal>[];
  Map<String, SavingGoalProgress> _progressById =
      <String, SavingGoalProgress>{};
  List<Category> _categories = <Category>[];
  List<TransactionItem> _transactions = <TransactionItem>[];
  String? _selectedGoalId;
  int? _loadedRevision;
  bool _loading = true;
  bool _creating = false;
  bool _updating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _envelopesTab = widget.showEnvelopes;
    final now = nowInIstanbul();
    _targetDate = DateTime.utc(now.year + 1, now.month, now.day);
  }

  @override
  void didUpdateWidget(covariant GoalsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.showEnvelopes != widget.showEnvelopes) {
      _envelopesTab = widget.showEnvelopes;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppStateScope.of(context);
    if (state.selectedGoalId != null &&
        state.selectedGoalId != _selectedGoalId) {
      _selectedGoalId = state.selectedGoalId;
    }
    if (_loadedRevision != state.profileRevision) {
      _loadedRevision = state.profileRevision;
      _loadAll();
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _targetAmountCtrl.dispose();
    _currentAmountCtrl.dispose();
    _reductionPctCtrl.dispose();
    _contributionCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    final state = AppStateScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Future.wait<Object?>(<Future<Object?>>[
        state.api.listSavingGoals(),
        state.api.listCategories(),
        state.api.listTransactions(limit: 150),
      ]);
      final goals = res[0] as List<SavingGoal>;
      final cats = res[1] as List<Category>;
      final txs = res[2] as List<TransactionItem>;

      final expenseCats = categoriesForType(cats, TransactionType.expense);
      if (!expenseCats.any((Category c) => c.id == _reductionCategoryId)) {
        _reductionCategoryId = expenseCats.isNotEmpty
            ? expenseCats.first.id
            : '';
      }

      final progressEntries = await Future.wait<SavingGoalProgress?>(
        goals.map((SavingGoal g) async {
          try {
            return await state.api.getSavingGoalProgress(g.id);
          } catch (_) {
            return null;
          }
        }),
      );

      final progressMap = <String, SavingGoalProgress>{};
      for (final p in progressEntries) {
        if (p != null) progressMap[p.goal.id] = p;
      }

      if (!mounted) return;
      setState(() {
        _goals = goals;
        _categories = cats;
        _transactions = txs;
        _progressById = progressMap;
        if (_selectedGoalId == null ||
            !goals.any((SavingGoal g) => g.id == _selectedGoalId)) {
          _selectedGoalId = goals.isNotEmpty ? goals.first.id : null;
        }
        _loading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = err.toString();
      });
    }
  }

  double _clampedProgress(SavingGoal goal, SavingGoalProgress? progress) {
    if (progress != null) {
      final p =
          double.tryParse(progress.progressPercent.replaceAll(',', '.')) ?? 0.0;
      return p.clamp(0.0, 100.0);
    }
    final target = goal.goalType == 'accumulation'
        ? amountToKurus(goal.targetAmount)
        : amountToKurus(goal.targetSpendingAmount);
    if (target <= 0) return 0;
    return ((amountToKurus(goal.currentAmount) / target) * 100.0).clamp(
      0.0,
      100.0,
    );
  }

  String _goalStatusLabel(SavingGoal goal, SavingGoalProgress? progress) {
    if (goal.status == 'paused') return 'Duraklatıldı';
    if (goal.status == 'completed') return 'Tamamlandı';
    return switch (progress?.statusLabel) {
      'at_risk' => 'Riskte',
      'over_limit' => 'Limit aşıldı',
      'completed' => 'Tamamlandı',
      _ => 'İyi gidiyor',
    };
  }

  Future<void> _createGoal() async {
    final state = AppStateScope.of(context);
    setState(() => _creating = true);
    try {
      SavingGoal created;
      if (_goalMode == 'accumulation') {
        final title = _titleCtrl.text.trim();
        if (title.length < 2) {
          throw Exception('Hedef adı en az 2 karakter olmalıdır.');
        }
        final targetNorm = normalizeAmountInput(_targetAmountCtrl.text);
        if (!isValidNormalizedAmount(targetNorm) ||
            amountToKurus(targetNorm) <= 0) {
          throw Exception('Geçerli bir hedef tutarı girer misin?');
        }
        final currentNorm = normalizeAmountInput(
          _currentAmountCtrl.text.trim().isEmpty
              ? '0'
              : _currentAmountCtrl.text,
        );
        created = await state.api.createAccumulationGoal(
          title: title,
          targetAmount: targetNorm,
          currentAmount: isValidNormalizedAmount(currentNorm)
              ? currentNorm
              : '0',
          targetDateIso: toApiDateString(_targetDate),
        );
      } else {
        if (_reductionCategoryId.isEmpty) {
          throw Exception('Azaltılacak bir gider kategorisi seçer misin?');
        }
        final pct = normalizeAmountInput(_reductionPctCtrl.text);
        created = await state.api.createExpenseReductionGoal(
          categoryId: _reductionCategoryId,
          targetReductionPercent: pct,
        );
      }

      if (!mounted) return;
      _titleCtrl.clear();
      _targetAmountCtrl.clear();
      _currentAmountCtrl.text = '0';
      _selectedGoalId = created.id;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('"${created.title}" hedefi oluşturuldu.')),
      );
      await _loadAll();
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(err.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _addContribution(SavingGoal goal) async {
    final normalized = normalizeAmountInput(_contributionCtrl.text);
    if (!isValidNormalizedAmount(normalized) ||
        amountToKurus(normalized) <= 0) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Geçerli bir katkı tutarı girer misin?')),
      );
      return;
    }

    final beforePct = _clampedProgress(goal, _progressById[goal.id]);
    final state = AppStateScope.of(context);
    setState(() => _updating = true);

    try {
      await state.api.updateSavingGoal(
        goalId: goal.id,
        contributionAmount: normalized,
      );
      _contributionCtrl.clear();
      await _loadAll();
      if (!mounted) return;

      final updatedGoal = _goals.firstWhere(
        (SavingGoal g) => g.id == goal.id,
        orElse: () => goal,
      );
      final afterPct = _clampedProgress(
        updatedGoal,
        _progressById[updatedGoal.id],
      );

      String? milestoneMsg;
      for (final m in _kGoalMilestones) {
        if (beforePct < m.threshold && afterPct >= m.threshold) {
          milestoneMsg = m.message;
        }
      }
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(milestoneMsg ?? 'Katkı hedefe eklendi.')),
      );
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(err.toString())));
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  Future<void> _changeGoalStatus(SavingGoal goal, String nextStatus) async {
    final state = AppStateScope.of(context);
    setState(() => _updating = true);
    try {
      await state.api.updateSavingGoal(goalId: goal.id, status: nextStatus);
      await _loadAll();
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Hedef durumu güncellendi.')),
      );
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(err.toString())));
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  Future<void> _deleteGoal(SavingGoal goal) async {
    final state = AppStateScope.of(context);
    setState(() => _updating = true);
    try {
      await state.api.deleteSavingGoal(goal.id);
      if (!mounted) return;
      if (_selectedGoalId == goal.id) _selectedGoalId = null;
      await _loadAll();
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(const SnackBar(content: Text('Hedef silindi.')));
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(err.toString())));
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final isKid = state.isKidMode;
    final showEnv = !isKid && _envelopesTab;

    return Column(
      children: <Widget>[
        if (!isKid)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                segments: const <ButtonSegment<bool>>[
                  ButtonSegment<bool>(
                    value: false,
                    label: Text('Hedefler'),
                    icon: Icon(Icons.track_changes_rounded, size: 17),
                  ),
                  ButtonSegment<bool>(
                    value: true,
                    label: Text('Zarflar'),
                    icon: Icon(Icons.mail_outline_rounded, size: 17),
                  ),
                ],
                selected: <bool>{showEnv},
                onSelectionChanged: (Set<bool> s) {
                  final next = s.first;
                  setState(() => _envelopesTab = next);
                  state.navigateTo(
                    next ? AppDestination.envelopes : AppDestination.goals,
                  );
                },
              ),
            ),
          ),
        Expanded(
          child: showEnv
              ? const EnvelopesView()
              : _buildGoalsBody(context, state),
        ),
      ],
    );
  }

  Widget _buildGoalsBody(BuildContext context, AppState state) {
    final tokens = context.ledger;
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(18),
        child: ErrorBanner(message: _error!, onRetry: _loadAll),
      );
    }

    final templates = state.isKidMode ? _kKidTemplates : _kAdultTemplates;
    final expenseCats = categoriesForType(_categories, TransactionType.expense);
    final selectedGoal = _goals.any((SavingGoal g) => g.id == _selectedGoalId)
        ? _goals.firstWhere((SavingGoal g) => g.id == _selectedGoalId)
        : (_goals.isNotEmpty ? _goals.first : null);

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: <Widget>[
          ReceiptTapeCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                StampBadge(
                  label: state.isKidMode ? 'Kumbara Hedefi' : 'Yeni Hedef Kur',
                  icon: Icons.flag_rounded,
                ),
                const SizedBox(height: 8),
                Text(
                  state.isKidMode
                      ? 'Kumbaranda ne için biriktiriyorsun?'
                      : 'Birikim veya gider azaltma hedefi',
                  style: context.displayStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  segments: const <ButtonSegment<String>>[
                    ButtonSegment<String>(
                      value: 'accumulation',
                      label: Text('Birikim'),
                      icon: Icon(Icons.savings_outlined, size: 17),
                    ),
                    ButtonSegment<String>(
                      value: 'expense_reduction',
                      label: Text('Tasarruf'),
                      icon: Icon(Icons.trending_down_rounded, size: 17),
                    ),
                  ],
                  selected: <String>{_goalMode},
                  onSelectionChanged: (Set<String> s) =>
                      setState(() => _goalMode = s.first),
                ),
                const SizedBox(height: 12),
                if (_goalMode == 'accumulation') ...<Widget>[
                  Text('HIZLI ŞABLONLAR', style: context.eyebrowStyle()),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: templates.map((tpl) {
                      return ActionChip(
                        label: Text(
                          tpl.label,
                          style: const TextStyle(fontSize: 12),
                        ),
                        onPressed: () {
                          setState(() {
                            _titleCtrl.text = tpl.title;
                            _targetAmountCtrl.text = tpl.amount;
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Hedef başlığı',
                      hintText: 'Örn. Yaz tatili, Bayram kumbarası',
                    ),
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
                            labelText: 'Hedef tutar (₺)',
                            hintText: '2500',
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
                            labelText: 'Başlangıç birikimi (₺)',
                            hintText: '0',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: DateTime(
                                _targetDate.year,
                                _targetDate.month,
                                _targetDate.day,
                              ),
                              firstDate: DateTime.now(),
                              lastDate: DateTime(2036),
                            );
                            if (picked != null && mounted) {
                              setState(() => _targetDate = picked);
                            }
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Hedef tarihi',
                            ),
                            child: Text(formatDateObjectTR(_targetDate)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ...[3, 6, 12].map((int months) {
                        return Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: ActionChip(
                            label: Text('${months}A'),
                            onPressed: () {
                              final now = nowInIstanbul();
                              setState(() {
                                _targetDate = DateTime.utc(
                                  now.year,
                                  now.month + months,
                                  now.day,
                                );
                              });
                            },
                          ),
                        );
                      }),
                    ],
                  ),
                ] else ...<Widget>[
                  DropdownButtonFormField<String>(
                    initialValue:
                        expenseCats.any(
                          (Category c) => c.id == _reductionCategoryId,
                        )
                        ? _reductionCategoryId
                        : (expenseCats.isNotEmpty
                              ? expenseCats.first.id
                              : null),
                    decoration: const InputDecoration(
                      labelText: 'Azaltılacak gider kategorisi',
                    ),
                    items: expenseCats
                        .map(
                          (Category c) => DropdownMenuItem<String>(
                            value: c.id,
                            child: Text(c.name),
                          ),
                        )
                        .toList(),
                    onChanged: (String? v) {
                      if (v != null) setState(() => _reductionCategoryId = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _reductionPctCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Hedef azaltma oranı (%)',
                      hintText: 'Örn. 20',
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _creating ? null : _createGoal,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(_creating ? 'Oluşturuluyor...' : 'Hedefi kaydet'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_goals.isEmpty)
            const EmptyStateCard(
              icon: Icons.track_changes_rounded,
              title: 'Henüz kayıtlı hedef yok',
              description: 'Yukarıdaki şablonlardan birine dokunarak ilk birikim veya tasarruf hedefini başlatabilirsin.',
            )
          else ...<Widget>[
            Text(
              'HEDEFLERİN (${_goals.length})',
              style: context.eyebrowStyle(),
            ),
            const SizedBox(height: 8),
            ..._goals.map((SavingGoal goal) {
              final progress = _progressById[goal.id];
              final pct = _clampedProgress(goal, progress);
              final isSelected = selectedGoal?.id == goal.id;
              final isAccum = goal.goalType == 'accumulation';

              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => setState(() => _selectedGoalId = goal.id),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? tokens.primary.withValues(alpha: 0.10)
                          : tokens.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isSelected ? tokens.primary : tokens.border,
                        width: isSelected ? 1.8 : 1.0,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            StampBadge(
                              label: isAccum ? 'Birikim' : 'Tasarruf',
                              color: isAccum
                                  ? tokens.primary
                                  : tokens.accentForeground,
                              tilted: false,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                goal.title,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Text(
                              _goalStatusLabel(goal, progress),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: tokens.mutedForeground,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: (pct / 100.0).clamp(0.02, 1.0),
                            minHeight: 8,
                            backgroundColor: tokens.muted,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              isAccum ? tokens.primary : tokens.accent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                isAccum
                                    ? '${formatAmountString(goal.currentAmount)} / ${formatAmountString(goal.targetAmount)}'
                                    : 'Harcanan: ${formatAmountString(progress?.actualSpending ?? '0')} / Limit: ${formatAmountString(goal.targetSpendingAmount)}',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: tokens.mutedForeground,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '%${pct.round()}',
                              style: context.displayStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
            if (selectedGoal != null) ...<Widget>[
              const SizedBox(height: 12),
              _buildSelectedGoalDetail(
                context,
                state,
                selectedGoal,
                _progressById[selectedGoal.id],
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildSelectedGoalDetail(
    BuildContext context,
    AppState state,
    SavingGoal goal,
    SavingGoalProgress? progress,
  ) {
    final tokens = context.ledger;
    final isAccum = goal.goalType == 'accumulation';
    final relatedTransactions = goal.categoryId == null
        ? const <TransactionItem>[]
        : _transactions
              .where(
                (TransactionItem t) =>
                    t.userId == goal.userId &&
                    t.categoryId == goal.categoryId &&
                    t.type == TransactionType.expense,
              )
              .take(5)
              .toList();

    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('SEÇİLİ HEDEF DETAYI', style: context.eyebrowStyle()),
                    const SizedBox(height: 2),
                    Text(
                      goal.title,
                      style: context.displayStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Hedefi sil',
                onPressed: _updating ? null : () => _deleteGoal(goal),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: tokens.destructive,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Başlangıç: ${formatDateTR(goal.startDate)} · Bitiş: ${formatDateTR(goal.endDate)}',
            style: TextStyle(fontSize: 12.5, color: tokens.mutedForeground),
          ),
          if (isAccum && goal.status == 'active') ...<Widget>[
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _contributionCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Katkı ekle (₺)',
                      hintText: 'Örn. 250',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: _updating ? null : () => _addContribution(goal),
                  child: const Text('Katkı ekle'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              if (goal.status == 'active')
                OutlinedButton.icon(
                  onPressed: _updating
                      ? null
                      : () => _changeGoalStatus(goal, 'paused'),
                  icon: const Icon(
                    Icons.pause_circle_outline_rounded,
                    size: 17,
                  ),
                  label: const Text('Duraklat'),
                )
              else if (goal.status == 'paused')
                OutlinedButton.icon(
                  onPressed: _updating
                      ? null
                      : () => _changeGoalStatus(goal, 'active'),
                  icon: const Icon(Icons.play_circle_outline_rounded, size: 17),
                  label: const Text('Sürdür'),
                ),
              if (goal.status != 'completed')
                OutlinedButton.icon(
                  onPressed: _updating
                      ? null
                      : () => _changeGoalStatus(goal, 'completed'),
                  icon: const Icon(
                    Icons.check_circle_outline_rounded,
                    size: 17,
                  ),
                  label: const Text('Tamamlandı işaretle'),
                ),
              FilledButton.tonalIcon(
                onPressed: () {
                  state.sendPromptToChat(
                    message:
                        '"${goal.title}" hedefime ulaşmak için bu ay bütçeme uygun somut bir eylem planı hazırlar mısın?',
                    source: 'dashboard',
                    title: goal.title,
                  );
                },
                icon: const Icon(Icons.forum_outlined, size: 17),
                label: const Text('Koçtan plan iste'),
              ),
            ],
          ),
          if (progress != null && progress.tactics.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            Text('KOÇ TAKTİKLERİ', style: context.eyebrowStyle()),
            const SizedBox(height: 6),
            ...progress.tactics.map((String tactic) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: tokens.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tactic,
                        style: const TextStyle(fontSize: 13.5, height: 1.4),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
          if (relatedTransactions.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            Text(
              'İLGİLİ KATEGORİ HARCAMALARI (${goal.categoryName})',
              style: context.eyebrowStyle(),
            ),
            const SizedBox(height: 6),
            ...relatedTransactions.map((TransactionItem tx) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${tx.merchant ?? goal.categoryName} · ${formatDateTR(tx.occurredAt)}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    Text(
                      formatAmountString(tx.amount),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}
