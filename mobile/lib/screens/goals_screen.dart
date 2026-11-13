import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/category_groups.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../widgets/ledger_widgets.dart';

class GoalsScreen extends StatefulWidget {
  const GoalsScreen({
    super.key,
    this.initialView = 'goals', // "goals" | "envelopes"
  });

  final String initialView;

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {
  late String _activeTab;
  SavingGoalType _createGoalType = SavingGoalType.accumulation;
  bool _isSubmitting = false;
  String? _error;

  // Goal creation fields
  final TextEditingController _goalTitleCtrl = TextEditingController();
  final TextEditingController _targetAmountCtrl =
      TextEditingController(text: '15000');
  final TextEditingController _currentAmountCtrl =
      TextEditingController(text: '0');
  final TextEditingController _notesCtrl = TextEditingController();
  DateTime _targetDate = DateTime.now().add(const Duration(days: 180));
  String? _reductionCategoryId;
  int _reductionPercent = 15;

  // Selected goal & contribution
  String? _selectedGoalId;
  final TextEditingController _contributionCtrl = TextEditingController();

  // Envelope creation / editing
  final TextEditingController _newEnvNameCtrl = TextEditingController();
  final TextEditingController _newEnvLimitCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialView;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = AppStateScope.of(context);
    if (appState.currentTab == AppTab.envelopes && !appState.isKid) {
      _activeTab = 'envelopes';
    } else if (appState.currentTab == AppTab.goals) {
      _activeTab = 'goals';
    }
    if (appState.selectedGoalId != null) {
      _selectedGoalId = appState.selectedGoalId;
      appState.selectedGoalId = null;
    }
  }

  @override
  void dispose() {
    _goalTitleCtrl.dispose();
    _targetAmountCtrl.dispose();
    _currentAmountCtrl.dispose();
    _notesCtrl.dispose();
    _contributionCtrl.dispose();
    _newEnvNameCtrl.dispose();
    _newEnvLimitCtrl.dispose();
    super.dispose();
  }

  void _checkMilestoneCelebration(int oldPercent, int newPercent, String title) {
    for (final milestone in const <int>[100, 75, 50, 25]) {
      if (oldPercent < milestone && newPercent >= milestone) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              milestone == 100
                  ? '🎉 Tebrikler! "$title" hedefini %100 tamamladın!'
                  : '👏 Harika gidiyorsun! "$title" hedefinde %$milestone eşiği geçildi.',
            ),
          ),
        );
        break;
      }
    }
  }

  Future<void> _handleCreateGoal() async {
    final appState = AppStateScope.of(context);
    final title = _goalTitleCtrl.text.trim();
    if (title.length < 2) {
      setState(() => _error = 'Hedef başlığı en az 2 karakter olmalı.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      Map<String, dynamic> payload;
      if (_createGoalType == SavingGoalType.accumulation) {
        if (!isValidPositiveMoneyInput(_targetAmountCtrl.text)) {
          setState(() {
            _error = 'Geçerli bir hedef tutarı girer misin?';
            _isSubmitting = false;
          });
          return;
        }
        payload = <String, dynamic>{
          'goal_type': SavingGoalType.accumulation.value,
          'title': title,
          'target_amount': normalizeMoneyInput(_targetAmountCtrl.text),
          'current_amount': _currentAmountCtrl.text.trim().isEmpty
              ? '0'
              : normalizeMoneyInput(_currentAmountCtrl.text),
          'target_date': toDateInputString(_targetDate),
          'notes': _notesCtrl.text.trim().isEmpty
              ? null
              : _notesCtrl.text.trim(),
        };
      } else {
        if (_reductionCategoryId == null) {
          setState(() {
            _error = 'Lütfen azaltmak istediğin gider kategorisini seç.';
            _isSubmitting = false;
          });
          return;
        }
        payload = <String, dynamic>{
          'goal_type': SavingGoalType.expenseReduction.value,
          'category_id': _reductionCategoryId,
          'title': title,
          'reduction_percent': _reductionPercent,
          'notes': _notesCtrl.text.trim().isEmpty
              ? null
              : _notesCtrl.text.trim(),
        };
      }

      final created = await appState.createSavingGoal(payload);
      _goalTitleCtrl.clear();
      _notesCtrl.clear();
      setState(() => _selectedGoalId = created.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Yeni hedef oluşturuldu.')),
        );
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _error = err is ApiError ? err.detail : 'Hedef oluşturulamadı.';
        });
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _handleAddContribution(SavingGoalProgress goal) async {
    final appState = AppStateScope.of(context);
    final raw = _contributionCtrl.text;
    if (!isValidPositiveMoneyInput(raw)) {
      setState(() => _error = 'Eklenecek katkı tutarını girer misin?');
      return;
    }

    final oldPercent = goal.progressPercent;
    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      final updated = await appState.updateSavingGoal(
        goal.id,
        <String, dynamic>{
          'contribution_amount': normalizeMoneyInput(raw),
        },
      );
      _contributionCtrl.clear();
      if (mounted) {
        _checkMilestoneCelebration(
          oldPercent,
          updated.progressPercent,
          updated.title,
        );
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _error = err is ApiError ? err.detail : 'Katkı eklenemedi.';
        });
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _handleCreateEnvelope() async {
    final appState = AppStateScope.of(context);
    final name = _newEnvNameCtrl.text.trim();
    final limit = _newEnvLimitCtrl.text;
    if (name.length < 2) {
      setState(() => _error = 'Zarf adı en az 2 karakter olmalı.');
      return;
    }
    if (!isValidPositiveMoneyInput(limit)) {
      setState(() => _error = 'Geçerli bir aylık zarf limiti girer misin?');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      await appState.createEnvelope(
        name: name,
        budgetMonthly: normalizeMoneyInput(limit),
      );
      _newEnvNameCtrl.clear();
      _newEnvLimitCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Zarf bütçesi kaydedildi.')),
        );
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _error = err is ApiError ? err.detail : 'Zarf kaydedilemedi.';
        });
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _openEditEnvelopeDialog(EnvelopeItem env) async {
    final appState = AppStateScope.of(context);
    final limitCtrl = TextEditingController(text: env.budgetMonthly);

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text('${env.name} Zarf Limiti'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                env.description,
                style: const TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: limitCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Aylık Zarf Limiti (₺)',
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                await appState.deleteEnvelope(env.slug);
                if (ctx.mounted) {
                  Navigator.of(ctx).pop();
                  messenger.showSnackBar(
                    SnackBar(content: Text('${env.name} zarfı kaldırıldı.')),
                  );
                }
              },
              child: Text(
                'Zarfı sil',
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
                if (!isValidPositiveMoneyInput(limitCtrl.text)) return;
                final messenger = ScaffoldMessenger.of(context);
                await appState.updateEnvelope(
                  slug: env.slug,
                  budgetMonthly: normalizeMoneyInput(limitCtrl.text),
                );
                if (ctx.mounted) {
                  Navigator.of(ctx).pop();
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text('${env.name} limiti güncellendi.'),
                    ),
                  );
                }
              },
              child: const Text('Kaydet'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final palette = LedgerPalette.of(context);
    final isKid = appState.isKid;

    final expenseCategories = orderedCategoriesForSelect(
      appState.categories,
      TransactionType.expense,
      transactions: appState.transactions,
      subscriptions: appState.subscriptions,
      isKid: isKid,
    );
    if (_reductionCategoryId == null && expenseCategories.isNotEmpty) {
      _reductionCategoryId = expenseCategories.first.id;
    }

    final selectedGoal = appState.savingGoals.isEmpty
        ? null
        : appState.savingGoals.firstWhere(
            (g) => g.id == _selectedGoalId,
            orElse: () => appState.savingGoals.first,
          );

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
                  text: isKid
                      ? 'Kumbara hedefim'
                      : _activeTab == 'envelopes'
                          ? 'Zarf bütçesi yönetimi'
                          : 'Akıllı hedefler ve zarflar',
                  icon: Icons.flag_outlined,
                ),
                const SizedBox(height: 10),
                Text(
                  isKid
                      ? 'Kumbaranda ne için para biriktiriyorsun?'
                      : _activeTab == 'envelopes'
                          ? 'Her gider kalemine ay başından güvenli zarf limiti koy'
                          : 'Birikim hedeflerini ve kategori tasarruflarını yönet',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                  ),
                ),
                if (!isKid) ...<Widget>[
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('Akıllı Hedefler'),
                          selected: _activeTab == 'goals',
                          onSelected: (_) => setState(() {
                            _activeTab = 'goals';
                            appState.currentTab = AppTab.goals;
                          }),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('Zarf Bütçesi'),
                          selected: _activeTab == 'envelopes',
                          onSelected: (_) => setState(() {
                            _activeTab = 'envelopes';
                            appState.currentTab = AppTab.envelopes;
                          }),
                        ),
                      ),
                    ],
                  ),
                ],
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
          if (_activeTab == 'envelopes' && !isKid)
            _buildEnvelopesView(context, appState, palette)
          else
            _buildGoalsView(
              context,
              appState,
              palette,
              isKid,
              expenseCategories,
              selectedGoal,
            ),
        ],
      ),
    );
  }

  Widget _buildGoalsView(
    BuildContext context,
    AppState appState,
    LedgerPalette palette,
    bool isKid,
    List<Category> expenseCategories,
    SavingGoalProgress? selectedGoal,
  ) {
    final templates = isKid
        ? const <Map<String, String>>[
            {'title': 'Yeni Bisiklet Kumbarası', 'amount': '4500'},
            {'title': 'Oyun & Kitap Hedefi', 'amount': '900'},
            {'title': 'Okul Gezisi Birikimi', 'amount': '1500'},
          ]
        : const <Map<String, String>>[
            {'title': 'Acil Durum Fonu', 'amount': '45000'},
            {'title': 'Aile Yaz Tatili', 'amount': '35000'},
            {'title': 'Okul & Kırtasiye Hazırlığı', 'amount': '18000'},
          ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Selected Goal Detail Card
        if (selectedGoal != null) ...<Widget>[
          _SelectedGoalDetailCard(
            goal: selectedGoal,
            contributionCtrl: _contributionCtrl,
            isSubmitting: _isSubmitting,
            onContribute: () => _handleAddContribution(selectedGoal),
            onStatusChange: (status) => appState.updateSavingGoal(
              selectedGoal.id,
              <String, dynamic>{'status': status.value},
            ),
            onDelete: () async {
              await appState.deleteSavingGoal(selectedGoal.id);
              setState(() => _selectedGoalId = null);
            },
            onAskCoach: () => appState.handoffToCoach(
              message:
                  '"${selectedGoal.title}" hedefime daha hızlı ulaşmak için harcamalarımdan nasıl tasarruf edebilirim?',
              source: 'goal-detail',
              title: selectedGoal.title,
            ),
            relatedTransactions: selectedGoal.categoryId == null
                ? const <TransactionItem>[]
                : appState.transactions
                    .where((t) =>
                        t.type == TransactionType.expense &&
                        t.categoryId == selectedGoal.categoryId)
                    .take(5)
                    .toList(),
          ),
          const SizedBox(height: 16),
        ],

        // All Goals Selector List
        if (appState.savingGoals.isNotEmpty) ...<Widget>[
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SectionEyebrow('Kayıtlı hedefler (${appState.savingGoals.length})'),
                const SizedBox(height: 8),
                ...appState.savingGoals.map((goal) {
                  final isSelected = selectedGoal?.id == goal.id;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => _selectedGoalId = goal.id),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? palette.primary.withValues(alpha: 0.1)
                              : palette.background.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color:
                                isSelected ? palette.primary : palette.border,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    goal.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                StampLabel(
                                  text:
                                      '${goal.status.labelTR} · %${goal.progressPercent}',
                                  tilted: false,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              goal.goalType == SavingGoalType.accumulation
                                  ? 'Birikim: ${formatMoneyTR(goal.currentAmount)} / ${formatMoneyTR(goal.targetAmount)}'
                                  : '${goal.categoryName} · %${goal.reductionPercent} azaltma (${formatMoneyTR(goal.monthlySavingTarget)} kazanç)',
                              style: TextStyle(
                                color: palette.mutedForeground,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 6),
                            LedgerProgressBar(
                              percent: goal.progressPercent,
                              height: 7,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Create New Goal Form
        ReceiptTape(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  const SectionEyebrow('Yeni hedef aç'),
                  TextButton.icon(
                    onPressed: () => appState.handoffToCoach(
                      message:
                          'Harcamalarıma bakarak bu ay hangi kategorilerde tasarruf hedefi açabileceğimi önerir misin?',
                      source: 'goals-create',
                      title: 'Akıllı hedef önerisi',
                    ),
                    icon: const Icon(Icons.auto_awesome, size: 15),
                    label: const Text('Koçtan plan iste'),
                  ),
                ],
              ),
              if (!isKid) ...<Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('Birikim Hedefi'),
                        selected:
                            _createGoalType == SavingGoalType.accumulation,
                        onSelected: (_) => setState(
                          () => _createGoalType = SavingGoalType.accumulation,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('Kategori Tasarrufu'),
                        selected:
                            _createGoalType == SavingGoalType.expenseReduction,
                        onSelected: (_) => setState(
                          () =>
                              _createGoalType = SavingGoalType.expenseReduction,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              if (_createGoalType == SavingGoalType.accumulation) ...<Widget>[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: templates.map((tpl) {
                    return ActionChip(
                      label: Text(
                        tpl['title']!,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      onPressed: () {
                        setState(() {
                          _goalTitleCtrl.text = tpl['title']!;
                          _targetAmountCtrl.text = tpl['amount']!;
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _goalTitleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Hedef Başlığı',
                    hintText: 'Örn. Acil Durum Fonu, Yeni Bisiklet',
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
                          labelText: 'Hedef Tutar (₺)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _currentAmountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Başlangıç (₺)',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _targetDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 1825)),
                    );
                    if (picked != null) {
                      setState(() => _targetDate = picked);
                    }
                  },
                  child: InputDecorator(
                    decoration:
                        const InputDecoration(labelText: 'Hedef Tarihi'),
                    child: Text(formatDateTR(toDateInputString(_targetDate))),
                  ),
                ),
              ] else ...<Widget>[
                DropdownButtonFormField<String?>(
                  initialValue: expenseCategories
                          .any((c) => c.id == _reductionCategoryId)
                      ? _reductionCategoryId
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Azaltılacak Gider Kategorisi',
                  ),
                  items: expenseCategories
                      .map(
                        (c) => DropdownMenuItem<String?>(
                          value: c.id,
                          child: Text(c.name),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    setState(() {
                      _reductionCategoryId = val;
                      final cat = expenseCategories
                          .where((c) => c.id == val)
                          .firstOrNull;
                      if (cat != null && _goalTitleCtrl.text.trim().isEmpty) {
                        _goalTitleCtrl.text =
                            '${cat.name} harcamasını azaltma';
                      }
                    });
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _goalTitleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Hedef Başlığı',
                    hintText: 'Örn. Market harcamasını %15 kıs',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  initialValue: _reductionPercent,
                  decoration:
                      const InputDecoration(labelText: 'Azaltma Oranı (%)'),
                  items: const <int>[5, 10, 15, 20, 25, 30]
                      .map(
                        (p) => DropdownMenuItem<int>(
                          value: p,
                          child: Text('%$p azaltma'),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _reductionPercent = val);
                  },
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: _notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Not (İsteğe bağlı)',
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _handleCreateGoal,
                icon: const Icon(Icons.add_task, size: 18),
                label: Text(
                  _isSubmitting ? 'Oluşturuluyor...' : 'Hedefi başlat',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEnvelopesView(
    BuildContext context,
    AppState appState,
    LedgerPalette palette,
  ) {
    final summary = appState.envelopeSummary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (summary != null) ...<Widget>[
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: <Widget>[
              CashEnvelope(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Toplam Zarf Bütçesi',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    Text(
                      formatMoneyTR(summary.totalExpenseBudget),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      'Harcanan: ${formatMoneyTR(summary.totalExpenseSpent)}',
                      style: TextStyle(
                        color: palette.mutedForeground,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              CashEnvelope(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Günlük Güvenli Limit',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    Text(
                      formatMoneyTR(summary.dailySafeLimit),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      'Ay sonuna ${summary.daysRemainingInMonth} gün kaldı',
                      style: TextStyle(
                        color: palette.mutedForeground,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...summary.envelopes.map((env) {
            final isOver = env.status == EnvelopeStatus.over;
            final isHighlighted = appState.selectedEnvelopeSlug == env.slug;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: CashEnvelope(
                selected: isHighlighted,
                onTap: () => _openEditEnvelopeDialog(env),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            env.name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        StampLabel(
                          text: env.status.labelTR,
                          color:
                              isOver ? palette.destructive : palette.primary,
                          tilted: false,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      env.description,
                      style: TextStyle(
                        color: palette.mutedForeground,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          'Harcanan: ${formatMoneyTR(env.spentAmount)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                          ),
                        ),
                        Text(
                          'Limit: ${formatMoneyTR(env.budgetMonthly)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    LedgerProgressBar(
                      percent: env.progressPercent,
                      color: isOver ? palette.destructive : palette.primary,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          'Kalan: ${formatMoneyTR(env.remainingAmount)}',
                          style: TextStyle(
                            color: palette.mutedForeground,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Günlük güvenli: ${formatMoneyTR(env.dailySafeAmount)}',
                          style: TextStyle(
                            color: palette.mutedForeground,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
        const SizedBox(height: 8),
        ReceiptTape(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const SectionEyebrow('Yeni zarf bütçesi aç veya güncelle'),
              const SizedBox(height: 10),
              TextField(
                controller: _newEnvNameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Zarf Adı',
                  hintText: 'Örn. Market, Fatura, Tatil, Evcil Hayvan',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _newEnvLimitCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Aylık Limit (₺)',
                  hintText: 'Örn. 7500',
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _handleCreateEnvelope,
                icon: const Icon(Icons.mail_outline, size: 18),
                label: const Text('Zarfı kaydet'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SelectedGoalDetailCard extends StatelessWidget {
  const _SelectedGoalDetailCard({
    required this.goal,
    required this.contributionCtrl,
    required this.isSubmitting,
    required this.onContribute,
    required this.onStatusChange,
    required this.onDelete,
    required this.onAskCoach,
    required this.relatedTransactions,
  });

  final SavingGoalProgress goal;
  final TextEditingController contributionCtrl;
  final bool isSubmitting;
  final VoidCallback onContribute;
  final ValueChanged<SavingGoalStatus> onStatusChange;
  final VoidCallback onDelete;
  final VoidCallback onAskCoach;
  final List<TransactionItem> relatedTransactions;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    final isAcc = goal.goalType == SavingGoalType.accumulation;

    return ReceiptTape(
      highlighted: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              StampLabel(
                text: '${goal.goalType.labelTR} · ${goal.status.labelTR}',
                icon: Icons.stars_outlined,
              ),
              IconButton(
                tooltip: 'Hedefi sil',
                onPressed: onDelete,
                icon: Icon(
                  Icons.delete_outline,
                  size: 18,
                  color: palette.destructive,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            goal.title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(
            isAcc
                ? 'Biriken: ${formatMoneyTR(goal.currentAmount)} / Hedef: ${formatMoneyTR(goal.targetAmount)} · Kalan: ${formatMoneyTR(goal.remainingTargetAmount)}'
                : '${goal.categoryName} · Geçen ay baz: ${formatMoneyTR(goal.baselineMonthlyAmount)} → Hedef tavan: ${formatMoneyTR(goal.targetMonthlyAmount)}',
            style: TextStyle(color: palette.mutedForeground, fontSize: 13),
          ),
          const SizedBox(height: 10),
          LedgerProgressBar(percent: goal.progressPercent, height: 10),
          const SizedBox(height: 12),

          if (isAcc && goal.status == SavingGoalStatus.active) ...<Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: contributionCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Kumbaraya katkı ekle (₺)',
                      hintText: 'Örn. 500',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: isSubmitting ? null : onContribute,
                  child: const Text('Katkı ekle'),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],

          if (goal.tactics.isNotEmpty) ...<Widget>[
            const SectionEyebrow('Koçun önerdiği taktikler'),
            const SizedBox(height: 6),
            ...goal.tactics.map(
              (tactic) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.check_circle_outline,
                      size: 15,
                      color: palette.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        tactic,
                        style: const TextStyle(fontSize: 12.5, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],

          if (relatedTransactions.isNotEmpty) ...<Widget>[
            const SectionEyebrow('Bu kategorideki son harcamalar'),
            const SizedBox(height: 6),
            ...relatedTransactions.map(
              (tx) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      '${tx.merchant ?? 'Harcama'} (${formatDateTR(tx.occurredAt)})',
                      style: const TextStyle(fontSize: 12),
                    ),
                    Text(
                      formatMoneyTR(tx.amount),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              ElevatedButton.icon(
                onPressed: onAskCoach,
                icon: const Icon(Icons.chat_outlined, size: 16),
                label: const Text('Koçtan plan iste'),
              ),
              if (goal.status == SavingGoalStatus.active)
                OutlinedButton(
                  onPressed: () => onStatusChange(SavingGoalStatus.paused),
                  child: const Text('Duraklat'),
                )
              else
                OutlinedButton(
                  onPressed: () => onStatusChange(SavingGoalStatus.active),
                  child: const Text('Yeniden aktif et'),
                ),
              if (goal.status != SavingGoalStatus.completed)
                OutlinedButton(
                  onPressed: () => onStatusChange(SavingGoalStatus.completed),
                  child: const Text('Tamamlandı işaretle'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
