/// Akıllı hedefler screen — mobile port of the web `SavingGoalsClient`.
///
/// Two surfaces in one page (web uses `?sekme=` query params): the goals
/// tab (accumulation + expense-reduction goals with inline expanding
/// detail cards) and the envelopes tab (embedded `EnvelopeBoard`).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/money_input.dart';
import '../../data/api_client.dart';
import '../../data/category_groups.dart';
import '../../data/local_state.dart';
import '../../data/models.dart';
import '../../data/services.dart';
import '../../data/session.dart';
import '../../shared/widgets.dart';
import 'envelopes_page.dart';

/// Which of the two goal surfaces is visible (web: `?sekme=zarflar`).
enum GoalsTab { goals, envelopes }

class _GoalTemplate {
  final String title;
  final String amount;
  final String label;

  const _GoalTemplate(this.title, this.amount, this.label);
}

const List<_GoalTemplate> _adultGoalTemplates = [
  _GoalTemplate('Bayram parası', '1000', 'Bayram parası — 1.000 ₺'),
  _GoalTemplate('Diş parası', '500', 'Diş parası — 500 ₺'),
  _GoalTemplate('Yeni okul', '2500', 'Yeni okul — 2.500 ₺'),
  _GoalTemplate('Doğum günü hediyesi', '750', 'Doğum günü hediyesi — 750 ₺'),
  _GoalTemplate('Acil durum', '5000', 'Acil durum — 5.000 ₺'),
];

const List<_GoalTemplate> _kidGoalTemplates = [
  _GoalTemplate('Kumbara', '200', 'Kumbara — 200 ₺'),
  _GoalTemplate('Bayram param', '300', 'Bayram param — 300 ₺'),
  _GoalTemplate('Oyuncak', '500', 'Oyuncak — 500 ₺'),
  _GoalTemplate('Dondurma bütçem', '100', 'Dondurma bütçem — 100 ₺'),
];

class _Milestone {
  final int threshold;
  final String message;

  const _Milestone(this.threshold, this.message);
}

const List<_Milestone> _goalMilestones = [
  _Milestone(25, "Güzel başlangıç! Hedefin %25'ine ulaştın."),
  _Milestone(50, "Yarısını geçtin. Hedefin %50'si tamam."),
  _Milestone(75, "Son düzlük. Hedefin %75'ine ulaştın."),
  _Milestone(100, 'Hedef tamamlandı. Harika iş.'),
];

// ---------------------------------------------------------------------------
// Small helpers (web parity: `money-input.ts` + local formatting).
// ---------------------------------------------------------------------------

String _friendlyError(Object err, String fallback) =>
    err is ApiException ? err.detail : fallback;

/// Parses a progress percent string into a 0..100 double.
double _clampedProgress(String? value) {
  final numeric = double.tryParse((value ?? '0').replaceAll(',', '.')) ?? 0;
  return numeric.clamp(0.0, 100.0);
}

String _statusLabelOf(String statusLabel) {
  switch (statusLabel) {
    case 'on_track':
      return 'İyi gidiyor';
    case 'at_risk':
      return 'Riskte';
    case 'over_limit':
      return 'Limit aşıldı';
    default:
      return 'Tamamlandı';
  }
}

String _goalTypeLabel(String goalType) =>
    goalType == 'accumulation' ? 'Birikim' : 'Tasarruf';

String _goalStatusText(SavingGoal goal, SavingGoalProgress? progress) {
  if (goal.status == 'paused') return 'Duraklatıldı';
  if (goal.status == 'completed') return 'Tamamlandı';
  return progress != null ? _statusLabelOf(progress.statusLabel) : 'Yükleniyor';
}

DateTime _dateAfterMonths(int monthCount) {
  final now = istanbulNow();
  return DateTime.utc(now.year, now.month + monthCount, now.day);
}

String _formatDateOnly(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}.'
    '${date.month.toString().padLeft(2, '0')}.'
    '${date.year}';

class GoalsPage extends ConsumerStatefulWidget {
  final String? initialGoalId;
  final GoalsTab initialTab;

  const GoalsPage({
    super.key,
    this.initialGoalId,
    this.initialTab = GoalsTab.goals,
  });

  @override
  ConsumerState<GoalsPage> createState() => _GoalsPageState();
}

class _GoalsPageState extends ConsumerState<GoalsPage> {
  List<SavingGoal> _goals = [];
  List<Transaction> _transactions = [];
  Map<String, SavingGoalProgress> _progressByGoalId = {};
  final Map<String, String> _contributionValues = {}; // goalId -> draft input
  String _mode = 'accumulation'; // accumulation | expense_reduction
  String? _selectedCategoryId;
  DateTime? _targetDate;
  String? _selectedGoalId;
  GoalsTab _activeTab = GoalsTab.goals;
  String? _error;
  bool _isSaving = false;
  String? _actionGoalId;
  int _profileGeneration = 0;
  int _loadGeneration = 0;

  // Milestone toast tracking: previous progress per goal (crossing detection)
  // plus an already-shown key set ("goalId:threshold").
  Map<String, double> _lastMilestoneProgress = {};
  bool _milestoneReady = false;
  final Set<String> _shownMilestones = {};

  late final TextEditingController _titleController;
  late final TextEditingController _targetAmountController;
  late final TextEditingController _currentAmountController;
  late final TextEditingController _reductionPercentController;
  late final TextEditingController _contributionController;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: 'Tatil birikimi');
    _targetAmountController = TextEditingController(text: '20000');
    _currentAmountController = TextEditingController(text: '0');
    _reductionPercentController = TextEditingController(text: '15');
    _contributionController = TextEditingController();
    _activeTab = widget.initialTab;
    _targetDate = _dateAfterMonths(12);
    ref.listenManual(sessionUserIdProvider, (previous, next) {
      if (previous == next) return;
      _profileGeneration++;
      setState(() {
        _goals = [];
        _transactions = [];
        _progressByGoalId = {};
        _contributionValues.clear();
        _selectedGoalId = null;
        _selectedCategoryId = null;
        _contributionController.clear();
        _titleController.text = 'Tatil birikimi';
        _targetAmountController.text = '20000';
        _currentAmountController.text = '0';
        _reductionPercentController.text = '15';
        _targetDate = _dateAfterMonths(12);
        _mode = 'accumulation';
        _error = null;
        _isSaving = false;
        _actionGoalId = null;
        _lastMilestoneProgress = {};
        _milestoneReady = false;
        _shownMilestones.clear();
      });
      _load();
    });
    _load();
  }

  @override
  void didUpdateWidget(covariant GoalsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != oldWidget.initialTab) {
      _activeTab = widget.initialTab;
    }
    if (widget.initialGoalId != oldWidget.initialGoalId &&
        widget.initialGoalId != null &&
        _goals.any((goal) => goal.id == widget.initialGoalId)) {
      _selectedGoalId = widget.initialGoalId;
      _syncContributionField();
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _targetAmountController.dispose();
    _currentAmountController.dispose();
    _reductionPercentController.dispose();
    _contributionController.dispose();
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // Data loading.
  // -------------------------------------------------------------------------

  bool _sameProfile(String userId, int generation) {
    if (!mounted || generation != _profileGeneration) return false;
    final session = ref.read(sessionProvider);
    return session.isLoggedIn && session.effectiveUser.id == userId;
  }

  Future<void> _load() async {
    if (!mounted) return;
    final session = ref.read(sessionProvider);
    if (!session.isLoggedIn) return;
    final userId = session.effectiveUser.id;
    final profile = _profileGeneration;
    final load = ++_loadGeneration;
    bool current() => _sameProfile(userId, profile) && load == _loadGeneration;
    try {
      final categoryRows = await ref.read(categoriesProvider.future);
      if (!current()) return;
      final goalRows = await ref.read(savingGoalServiceProvider).list();
      if (!current()) return;
      final transactionRows = await ref
          .read(transactionServiceProvider)
          .list(limit: 100);
      if (!current()) return;
      setState(() {
        _error = null;
        _goals = goalRows;
        _transactions = transactionRows;
        if (_selectedCategoryId == null && categoryRows.isNotEmpty) {
          _selectedCategoryId = categoryRows.first.id;
        }
        if (goalRows.isEmpty) {
          _selectedGoalId = null;
        } else if (widget.initialGoalId != null &&
            goalRows.any((goal) => goal.id == widget.initialGoalId)) {
          _selectedGoalId = widget.initialGoalId;
        } else if (_selectedGoalId != null &&
            !goalRows.any((goal) => goal.id == _selectedGoalId)) {
          _selectedGoalId = null;
        }
      });
      _syncContributionField();

      final progressRows = await Future.wait(
        goalRows.map(
          (goal) => ref.read(savingGoalServiceProvider).progress(goal.id),
        ),
      );
      if (!current()) return;
      setState(() {
        _progressByGoalId = {
          for (final progress in progressRows) progress.goal.id: progress,
        };
      });
      _checkMilestones();
    } catch (err) {
      if (!current()) return;
      setState(
        () => _error = _friendlyError(err, 'Akıllı hedefler yüklenemedi.'),
      );
    }
  }

  void _syncContributionField() {
    _contributionController.text = _selectedGoalId == null
        ? ''
        : (_contributionValues[_selectedGoalId] ?? '');
  }

  /// Fires milestone toasts when a goal's progress crosses a threshold
  /// upward between loads (web: GOAL_MILESTONES effect).
  void _checkMilestones() {
    if (_goals.isEmpty) {
      _lastMilestoneProgress = {};
      _milestoneReady = false;
      _shownMilestones.clear();
      return;
    }
    final allLoaded = _goals.every(
      (goal) => _progressByGoalId.containsKey(goal.id),
    );
    if (!allLoaded) return;

    final next = <String, double>{};
    for (final goal in _goals) {
      final progress = _clampedProgress(
        _progressByGoalId[goal.id]?.progressPercent,
      );
      final previous = _lastMilestoneProgress[goal.id];
      if (_milestoneReady && previous != null) {
        for (final milestone in _goalMilestones.reversed) {
          if (previous < milestone.threshold &&
              progress >= milestone.threshold) {
            final key = '${goal.id}:${milestone.threshold}';
            if (!_shownMilestones.contains(key)) {
              _shownMilestones.add(key);
              showAppToast(context, '${goal.title}: ${milestone.message}');
            }
            break;
          }
        }
      }
      next[goal.id] = progress;
    }
    _lastMilestoneProgress = next;
    _milestoneReady = true;
  }

  // -------------------------------------------------------------------------
  // Actions.
  // -------------------------------------------------------------------------

  void _applyTemplate(_GoalTemplate template) {
    setState(() {
      _mode = 'accumulation';
      _targetDate = _dateAfterMonths(6);
      _titleController.text = template.title;
      _targetAmountController.text = template.amount;
      _currentAmountController.text = '0';
    });
  }

  String? _effectiveCategoryId(List<Category> categories) {
    if (categories.isEmpty) return null;
    if (_selectedCategoryId != null &&
        categories.any((c) => c.id == _selectedCategoryId)) {
      return _selectedCategoryId;
    }
    return categories.first.id;
  }

  Future<void> _handleCreateGoal() async {
    if (_isSaving) return;
    final session = ref.read(sessionProvider);
    if (!session.isLoggedIn) return;
    final userId = session.effectiveUser.id;
    final profile = _profileGeneration;
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      if (_mode == 'accumulation') {
        if (_targetDate == null) {
          setState(() {
            _error = 'Birikim hedefi için hedef tarihi seçer misin?';
            _isSaving = false;
          });
          return;
        }
        final normalizedTarget = normalizeAmountInput(
          _targetAmountController.text,
        );
        final currentRaw = _currentAmountController.text.isEmpty
            ? '0'
            : _currentAmountController.text;
        final normalizedCurrent = normalizeAmountInput(currentRaw);
        if (!isValidAmount(normalizedTarget) ||
            !isValidAmount(normalizedCurrent) ||
            amountToKurus(normalizedTarget) <= 0 ||
            amountToKurus(normalizedCurrent) >=
                amountToKurus(normalizedTarget)) {
          setState(() {
            _error = 'Birikim tutarını 1250,50 biçiminde girer misin?';
            _isSaving = false;
          });
          return;
        }
        await ref.read(savingGoalServiceProvider).create({
          'goal_type': 'accumulation',
          'title': _titleController.text,
          'target_amount': normalizedTarget,
          'current_amount': normalizedCurrent,
          'target_date': istanbulWallToUtc(
            DateTime.utc(
              _targetDate!.year,
              _targetDate!.month,
              _targetDate!.day,
              12,
            ),
          ).toIso8601String(),
        });
        if (!mounted || !_sameProfile(userId, profile)) return;
        showAppToast(context, 'Birikim hedefi oluşturuldu.');
      } else {
        final categories = await ref.read(categoriesProvider.future);
        if (!_sameProfile(userId, profile)) return;
        final categoryId = _effectiveCategoryId(categories);
        if (categoryId == null) {
          setState(() {
            _isSaving = false;
          });
          return;
        }
        final percent = normalizeAmountInput(_reductionPercentController.text);
        if (!isValidAmount(percent) ||
            amountToKurus(percent) < 100 ||
            amountToKurus(percent) > 5000) {
          setState(
            () => _error = 'Azaltma hedefini %1 ile %50 arasında girer misin?',
          );
          return;
        }
        await ref.read(savingGoalServiceProvider).create({
          'goal_type': 'expense_reduction',
          'category_id': categoryId,
          'target_reduction_percent': percent,
        });
        if (!mounted || !_sameProfile(userId, profile)) return;
        showAppToast(context, 'Tasarruf hedefi oluşturuldu.');
      }
      await _load();
    } catch (err) {
      if (!_sameProfile(userId, profile)) return;
      setState(() => _error = _friendlyError(err, 'Hedef oluşturulamadı.'));
    } finally {
      if (_sameProfile(userId, profile)) setState(() => _isSaving = false);
    }
  }

  Future<void> _pickTargetDate() async {
    final userId = ref.read(sessionProvider).effectiveUser.id;
    final profile = _profileGeneration;
    final picked = await showDatePicker(
      context: context,
      locale: const Locale('tr', 'TR'),
      initialDate: _targetDate ?? istanbulNow(),
      firstDate: istanbulNow().subtract(const Duration(days: 365)),
      lastDate: istanbulNow().add(const Duration(days: 365 * 15)),
    );
    if (picked != null && _sameProfile(userId, profile)) {
      setState(() => _targetDate = picked);
    }
  }

  Future<bool> _patchGoal(
    SavingGoal goal,
    Map<String, dynamic> payload,
    String successMessage,
  ) async {
    final session = ref.read(sessionProvider);
    if (!session.isLoggedIn) return false;
    final userId = session.effectiveUser.id;
    final profile = _profileGeneration;
    setState(() => _actionGoalId = goal.id);
    try {
      await ref.read(savingGoalServiceProvider).update(goal.id, payload);
      if (!mounted || !_sameProfile(userId, profile)) return false;
      showAppToast(context, successMessage);
      await _load();
      return _sameProfile(userId, profile);
    } catch (err) {
      if (_sameProfile(userId, profile)) {
        setState(() => _error = _friendlyError(err, 'Hedef güncellenemedi.'));
      }
      return false;
    } finally {
      if (_sameProfile(userId, profile)) setState(() => _actionGoalId = null);
    }
  }

  void _addContribution(SavingGoal goal) {
    final normalized = normalizeAmountInput(_contributionController.text);
    if (!isValidAmount(normalized) || amountToKurus(normalized) <= 0) {
      setState(() => _error = 'Katkı tutarını 1250,50 biçiminde girer misin?');
      return;
    }
    () async {
      final updated = await _patchGoal(goal, {
        'contribution_amount': normalized,
      }, 'Katkı hedefe eklendi.');
      if (updated && mounted) {
        _contributionValues[goal.id] = '';
        _contributionController.clear();
      }
    }();
  }

  Future<bool> _confirmDelete(String message) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _deleteGoal(SavingGoal goal) async {
    final session = ref.read(sessionProvider);
    if (!session.isLoggedIn) return;
    final userId = session.effectiveUser.id;
    final profile = _profileGeneration;
    final confirmed = await _confirmDelete(
      'Bu hedefi silmek istediğine emin misin?',
    );
    if (!confirmed || !_sameProfile(userId, profile)) return;
    setState(() => _actionGoalId = goal.id);
    try {
      await ref.read(savingGoalServiceProvider).delete(goal.id);
      if (!mounted || !_sameProfile(userId, profile)) return;
      showAppToast(context, 'Hedef silindi.');
      await _load();
    } catch (err) {
      if (!_sameProfile(userId, profile)) return;
      setState(() => _error = _friendlyError(err, 'Hedef silinemedi.'));
    } finally {
      if (_sameProfile(userId, profile)) setState(() => _actionGoalId = null);
    }
  }

  void _askCoachForPlan(SavingGoal goal) {
    final goalTypeWord = goal.goalType == 'accumulation'
        ? 'birikim'
        : 'tasarruf';
    ref
        .read(pendingChatMessageProvider.notifier)
        .setPendingChatMessage(
          source: 'dashboard',
          title: '${goal.title} için plan',
          startNew: true,
          message:
              '${goal.title} adlı $goalTypeWord hedefim için bütçe koçluğu planı çıkar. '
              'Yatırım tavsiyesi verme; harcama alışkanlıkları, haftalık takip ve '
              'güvenli katkı önerileriyle açıkla.',
        );
    context.push('/chat');
  }

  void _toggleGoal(String goalId) {
    setState(() {
      _selectedGoalId = _selectedGoalId == goalId ? null : goalId;
    });
    _syncContributionField();
  }

  // -------------------------------------------------------------------------
  // Build.
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final isKid = session.isLoggedIn && session.isKid;
    final categoriesAsync = ref.watch(categoriesProvider);

    final accumulationGoals = _goals
        .where((goal) => goal.goalType == 'accumulation')
        .toList();
    final reductionGoals = _goals
        .where((goal) => goal.goalType == 'expense_reduction')
        .toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildHeader(),
        const SizedBox(height: 16),
        _buildTabSwitcher(),
        const SizedBox(height: 16),
        if (_activeTab == GoalsTab.envelopes)
          const EnvelopeBoard()
        else ...[
          _buildModeCards(),
          const SizedBox(height: 16),
          categoriesAsync.when(
            data: _buildCreateForm,
            loading: () => _buildCreateForm(const []),
            error: (_, __) => _buildCreateForm(const []),
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            ErrorBanner(message: _error!, onRetry: _load),
          ],
          const SizedBox(height: 16),
          _buildGoalList(accumulationGoals, reductionGoals, isKid),
        ],
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildHeader() {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Eyebrow('Akıllı hedefler'),
        const SizedBox(height: 8),
        Text(
          'Birikimi ve tasarrufu aynı defterde izle',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Birikim hedefi belirli bir tutara ulaşmayı, tasarruf hedefi ise bir '
          'gider kategorisini kontrollü azaltmayı takip eder. İkisi de yatırım '
          'tavsiyesi değil, bütçe koçluğudur.',
          style: TextStyle(
            fontSize: 13,
            height: 1.5,
            color: scheme.onSurface.withValues(alpha: 0.65),
          ),
        ),
      ],
    );
  }

  Widget _buildTabSwitcher() {
    final scheme = Theme.of(context).colorScheme;
    Widget tabButton(GoalsTab tab, String label, String helper) {
      final selected = _activeTab == tab;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() => _activeTab = tab),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: selected ? scheme.primary : Colors.transparent,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: selected ? scheme.onPrimary : scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  helper,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: selected
                        ? scheme.onPrimary.withValues(alpha: 0.85)
                        : scheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
        color: scheme.surface,
      ),
      child: Row(
        children: [
          tabButton(GoalsTab.goals, 'Hedefler', 'Birikim ve tasarruf planları'),
          const SizedBox(width: 6),
          tabButton(GoalsTab.envelopes, 'Zarflar', 'Aylık harcama sınırları'),
        ],
      ),
    );
  }

  Widget _buildModeCards() {
    final scheme = Theme.of(context).colorScheme;

    Widget modeCard(
      String mode,
      String label,
      String description,
      IconData icon,
    ) {
      final selected = _mode == mode;
      final tone = mode == 'accumulation' ? scheme.primary : scheme.tertiary;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _isSaving ? null : () => setState(() => _mode = mode),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? tone.withValues(alpha: 0.6)
                    : scheme.outline.withValues(alpha: 0.7),
                width: selected ? 1.6 : 1,
              ),
              color: selected ? tone.withValues(alpha: 0.08) : scheme.surface,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 15, color: tone),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: tone,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                    color: scheme.onSurface.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        modeCard(
          'accumulation',
          'Birikim',
          'Bir tutara ulaşmak için para ayırma',
          Icons.savings_rounded,
        ),
        const SizedBox(width: 10),
        modeCard(
          'expense_reduction',
          'Tasarruf',
          'Bir gider kategorisini kontrollü azaltma',
          Icons.flag_rounded,
        ),
      ],
    );
  }

  Widget _fieldLabel(String text) {
    final scheme = Theme.of(context).colorScheme;
    return Text(
      text,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.4,
        color: scheme.onSurface.withValues(alpha: 0.55),
      ),
    );
  }

  Widget _buildCreateForm(List<Category> categories) {
    final isKid =
        ref.read(sessionProvider).isLoggedIn && ref.read(sessionProvider).isKid;
    final templates = isKid ? _kidGoalTemplates : _adultGoalTemplates;
    final effectiveCategoryId = _effectiveCategoryId(categories);

    final List<Widget> fields = _mode == 'accumulation'
        ? [
            _fieldLabel('HEDEF ADI'),
            const SizedBox(height: 6),
            TextField(controller: _titleController, enabled: !_isSaving),
            const SizedBox(height: 12),
            _fieldLabel('HEDEF TARİH'),
            const SizedBox(height: 6),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _isSaving ? null : _pickTargetDate,
              child: InputDecorator(
                decoration: const InputDecoration(
                  suffixIcon: Icon(Icons.calendar_month_rounded),
                ),
                child: Text(
                  _targetDate == null
                      ? 'Tarih seç'
                      : _formatDateOnly(_targetDate!),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _fieldLabel('HEDEF TUTAR'),
            const SizedBox(height: 6),
            TextField(
              controller: _targetAmountController,
              enabled: !_isSaving,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
            const SizedBox(height: 12),
            _fieldLabel('ŞU AN AYRILAN TUTAR'),
            const SizedBox(height: 6),
            TextField(
              controller: _currentAmountController,
              enabled: !_isSaving,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Text(
                    'Hızlı:',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                  for (final template in templates) ...[
                    const SizedBox(width: 8),
                    ActionChip(
                      label: Text(template.label),
                      onPressed: () => _applyTemplate(template),
                    ),
                  ],
                ],
              ),
            ),
          ]
        : [
            _fieldLabel('KATEGORİ'),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              // Key forces a rebuild when the effective selection changes
              // externally (deprecated `value` was previously used here).
              key: ValueKey('goal-category-$effectiveCategoryId'),
              initialValue: effectiveCategoryId,
              items: [
                for (final category in categories)
                  DropdownMenuItem(
                    value: category.id,
                    child: Text(category.name),
                  ),
              ],
              onChanged: categories.isEmpty
                  ? null
                  : (value) => setState(() => _selectedCategoryId = value),
            ),
            const SizedBox(height: 12),
            _fieldLabel('AZALTMA HEDEFİ (%)'),
            const SizedBox(height: 6),
            TextField(
              controller: _reductionPercentController,
              enabled: !_isSaving,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
          ];

    final submitDisabled =
        _isSaving ||
        (_mode == 'expense_reduction' && effectiveCategoryId == null);

    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...fields,
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: submitDisabled ? null : _handleCreateGoal,
              icon: Icon(
                _mode == 'accumulation'
                    ? Icons.savings_rounded
                    : Icons.flag_rounded,
                size: 18,
              ),
              label: const Text('Hedef oluştur'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGoalList(
    List<SavingGoal> accumulationGoals,
    List<SavingGoal> reductionGoals,
    bool isKid,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Hedefler'),
          const SizedBox(height: 4),
          Text(
            'Birikim ve tasarruf',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 14),
          if (_goals.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: scheme.outline),
              ),
              child: Text(
                'Henüz hedef yok. Birikim tutarı veya gider azaltma hedefiyle '
                'başlayabilirsin.',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            )
          else ...[
            _buildGoalGroup(
              'Birikim hedefleri',
              'Tatil, okul masrafı veya acil durum gibi tutara bağlı planlar.',
              accumulationGoals,
            ),
            const SizedBox(height: 18),
            _buildGoalGroup(
              'Tasarruf hedefleri',
              'Market, eğlence veya fatura gibi giderleri kontrollü azaltma planları.',
              reductionGoals,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGoalGroup(String title, String helper, List<SavingGoal> goals) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    helper,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: scheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: scheme.outline),
              ),
              child: Text(
                '${goals.length}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final goal in goals) ...[
          _buildGoalCard(goal),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _statusPill(String text) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: scheme.secondary,
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: scheme.onSecondary,
        ),
      ),
    );
  }

  Widget _buildGoalCard(SavingGoal goal) {
    final scheme = Theme.of(context).colorScheme;
    final progress = _progressByGoalId[goal.id];
    final isAccumulation = goal.goalType == 'accumulation';
    final tone = isAccumulation ? scheme.primary : scheme.tertiary;
    final selected = goal.id == _selectedGoalId;
    final progressPercent = progress == null
        ? 0.0
        : _clampedProgress(progress.progressPercent) / 100;

    final remainingKurus = isAccumulation
        ? amountToKurus(goal.targetAmount) - amountToKurus(goal.currentAmount)
        : amountToKurus(progress?.remainingLimit);

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _toggleGoal(goal.id),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? tone.withValues(alpha: 0.7)
                : scheme.outline.withValues(alpha: 0.7),
            width: selected ? 1.6 : 1,
          ),
          color: selected ? tone.withValues(alpha: 0.06) : scheme.surface,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StampChip(_goalTypeLabel(goal.goalType), color: tone),
                      const SizedBox(height: 8),
                      Text(
                        goal.title,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        isAccumulation ? 'Hedef tutar' : goal.categoryName,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _statusPill(_goalStatusText(goal, progress)),
              ],
            ),
            if (progress != null) ...[
              const SizedBox(height: 12),
              UsageBar(percent: progressPercent, color: tone),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    isAccumulation ? 'Kalan' : 'Kalan limit',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    formatKurus(remainingKurus),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Text(
              'DETAJI AÇ',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.4,
                color: tone,
              ),
            ),
            if (selected) ...[
              const SizedBox(height: 6),
              _buildGoalDetail(goal, progress, tone),
            ],
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Inline expanded detail panel.
  // -------------------------------------------------------------------------

  Widget _buildGoalDetail(
    SavingGoal goal,
    SavingGoalProgress? progress,
    Color tone,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final isAccumulation = goal.goalType == 'accumulation';
    final busy = _actionGoalId == goal.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DashedDivider(),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            StampChip('${_goalTypeLabel(goal.goalType)} hedefi', color: tone),
            _statusPill(_goalStatusText(goal, progress)),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          goal.title,
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          isAccumulation
              ? 'Birikim ilerlemesi, kalan tutar ve aylık katkı planı.'
              : '${goal.categoryName} harcaması için hedef limit ve taktikler.',
          style: TextStyle(
            fontSize: 12.5,
            height: 1.45,
            color: scheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 14),

        // Action panel.
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: tone.withValues(alpha: 0.4)),
            color: tone.withValues(alpha: 0.07),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Eyebrow('HEDEF AKSİYONLARI'),
              const SizedBox(height: 10),
              if (isAccumulation && goal.status == 'active')
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _contributionController,
                      enabled: !busy,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Katkı tutarı',
                      ),
                      onChanged: (value) =>
                          _contributionValues[goal.id] = value,
                    ),
                    const SizedBox(height: 8),
                    FilledButton.tonalIcon(
                      onPressed: busy ? null : () => _addContribution(goal),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Katkı ekle'),
                    ),
                  ],
                )
              else
                Text(
                  isAccumulation
                      ? 'Bu hedef aktif değil; yeni katkı eklenmiyor.'
                      : 'Tasarruf hedeflerinde ilerleme ilgili kategori '
                            'harcamalarından hesaplanır.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: scheme.onSurface.withValues(alpha: 0.65),
                  ),
                ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (goal.status == 'paused')
                    OutlinedButton.icon(
                      onPressed: busy
                          ? null
                          : () => _patchGoal(goal, {
                              'status': 'active',
                            }, 'Hedef yeniden aktif.'),
                      icon: const Icon(
                        Icons.play_circle_outline_rounded,
                        size: 18,
                      ),
                      label: const Text('Sürdür'),
                    )
                  else
                    OutlinedButton.icon(
                      onPressed: goal.status == 'active' && !busy
                          ? () => _patchGoal(goal, {
                              'status': 'paused',
                            }, 'Hedef duraklatıldı')
                          : null,
                      icon: const Icon(
                        Icons.pause_circle_outline_rounded,
                        size: 18,
                      ),
                      label: const Text('Duraklat'),
                    ),
                  FilledButton.tonalIcon(
                    onPressed: goal.status == 'completed' || busy
                        ? null
                        : () => _patchGoal(goal, {
                            'status': 'completed',
                          }, 'Hedef tamamlandı.'),
                    icon: const Icon(
                      Icons.check_circle_outline_rounded,
                      size: 18,
                    ),
                    label: const Text('Tamamlandı'),
                  ),
                  FilledButton.icon(
                    onPressed: busy ? null : () => _askCoachForPlan(goal),
                    icon: const Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 18,
                    ),
                    label: const Text('Koçtan plan iste'),
                  ),
                  TextButton.icon(
                    onPressed: busy ? null : () => _deleteGoal(goal),
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: scheme.error,
                    ),
                    label: Text('Sil', style: TextStyle(color: scheme.error)),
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
            style: TextStyle(
              fontSize: 13,
              color: scheme.onSurface.withValues(alpha: 0.6),
            ),
          )
        else ...[
          UsageBar(
            percent: _clampedProgress(progress.progressPercent) / 100,
            color: tone,
            height: 14,
          ),
          const SizedBox(height: 14),
          _buildDetailStats(goal, progress),
          const SizedBox(height: 14),
          _buildProgressChart(goal, progress, tone),
          const SizedBox(height: 14),
          _buildTactics(progress, tone),
        ],
        if (goal.goalType == 'expense_reduction' && goal.categoryId != null)
          ..._buildRelatedSpending(goal),
      ],
    );
  }

  Widget _buildDetailStats(SavingGoal goal, SavingGoalProgress progress) {
    final scheme = Theme.of(context).colorScheme;
    final isAccumulation = goal.goalType == 'accumulation';
    final remainingKurus = isAccumulation
        ? amountToKurus(goal.targetAmount) - amountToKurus(goal.currentAmount)
        : amountToKurus(progress.remainingLimit);

    final tiles = isAccumulation
        ? [
            StatTile(label: 'Şu an', value: formatAmount(goal.currentAmount)),
            StatTile(
              label: 'Hedef tutar',
              value: formatAmount(goal.targetAmount),
            ),
            StatTile(
              label: 'Kalan',
              value: formatKurus(remainingKurus),
              valueColor: remainingKurus < 0 ? scheme.error : null,
            ),
            StatTile(label: 'Hedef tarih', value: formatDateTr(goal.endDate)),
          ]
        : [
            StatTile(
              label: 'Şu ana kadar',
              value: formatAmount(progress.actualSpending),
            ),
            StatTile(
              label: 'Hedef limit',
              value: formatAmount(goal.targetSpendingAmount),
            ),
            StatTile(
              label: 'Kalan limit',
              value: formatAmount(progress.remainingLimit),
              valueColor: amountToKurus(progress.remainingLimit) < 0
                  ? scheme.error
                  : null,
            ),
            StatTile(
              label: 'Dönem',
              value:
                  '${formatDateTr(goal.startDate)}-${formatDateTr(goal.endDate)}',
            ),
          ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth >= 360
            ? (constraints.maxWidth - 10) / 2
            : constraints.maxWidth;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final tile in tiles) SizedBox(width: width, child: tile),
          ],
        );
      },
    );
  }

  Widget _chartBar(String label, String value, double fraction, Color color) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Container(
          height: 10,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: scheme.onSurface.withValues(alpha: 0.08),
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: fraction.clamp(0.0, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: color,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProgressChart(
    SavingGoal goal,
    SavingGoalProgress progress,
    Color tone,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final isAccumulation = goal.goalType == 'accumulation';
    final actualKurus = isAccumulation
        ? amountToKurus(goal.currentAmount)
        : amountToKurus(progress.actualSpending);
    final targetKurus = isAccumulation
        ? amountToKurus(goal.targetAmount)
        : amountToKurus(goal.targetSpendingAmount);
    final maxKurus = [
      actualKurus,
      targetKurus,
      100, // min 1 lira so tiny values stay visible
    ].reduce((a, b) => a > b ? a : b);

    double fraction(int kurus) =>
        kurus <= 0 ? 0.0 : (kurus / maxKurus).clamp(0.06, 1.0);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('İLERLEME GRAFİĞİ'),
          const SizedBox(height: 12),
          _chartBar(
            'Şu an',
            formatKurus(actualKurus),
            fraction(actualKurus),
            tone,
          ),
          const SizedBox(height: 12),
          _chartBar(
            'Hedef',
            formatKurus(targetKurus),
            fraction(targetKurus),
            scheme.onSurface.withValues(alpha: 0.4),
          ),
        ],
      ),
    );
  }

  Widget _buildTactics(SavingGoalProgress progress, Color tone) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tone.withValues(alpha: 0.4)),
        color: tone.withValues(alpha: 0.07),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('AI TAKTİKLERİ'),
          const SizedBox(height: 10),
          for (final tactic in progress.tactics) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.only(top: 6),
                  decoration: BoxDecoration(
                    color: tone,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tactic,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: scheme.onSurface.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildRelatedSpending(SavingGoal goal) {
    final scheme = Theme.of(context).colorScheme;
    final related = _transactions
        .where(
          (transaction) =>
              transaction.type == 'expense' &&
              transaction.userId == goal.userId &&
              transaction.categoryId == goal.categoryId,
        )
        .take(8)
        .toList();

    return [
      const SizedBox(height: 14),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
          color: scheme.onSurface.withValues(alpha: 0.03),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.receipt_long_rounded,
                  size: 15,
                  color: scheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${goal.categoryName} hedefiyle ilgili son hareketler',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                      color: scheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                ),
              ],
            ),
            if (related.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  'Bu hedefe ait yakın zamanda kayıtlı bir harcama bulunamadı.',
                  style: TextStyle(
                    fontSize: 13,
                    color: scheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              )
            else
              for (final transaction in related)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              transaction.merchant?.trim().isNotEmpty == true
                                  ? transaction.merchant!.trim()
                                  : (transaction.description
                                                ?.trim()
                                                .isNotEmpty ==
                                            true
                                        ? transaction.description!.trim()
                                        : 'Harcama'),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: scheme.onSurface,
                              ),
                            ),
                            Text(
                              formatDateTr(transaction.occurredAt),
                              style: TextStyle(
                                fontSize: 11.5,
                                color: scheme.onSurface.withValues(alpha: 0.55),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        formatAmount(transaction.amount),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    ];
  }
}
