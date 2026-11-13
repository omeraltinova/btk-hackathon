import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/app_state.dart';
import '../core/auth_store.dart';
import '../core/formatters.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import 'shell.dart';

/// Savings + spending-reduction goals and envelope budgets.
/// Web parity: `SavingGoalsClient` + `EnvelopeBudgetClient` on `/goals`.
class GoalsScreen extends StatefulWidget {
  const GoalsScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
        length: 2, vsync: this, initialIndex: widget.initialTab);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final kid = context.watch<AuthStore>().isKid;
    return Scaffold(
      appBar: CkAppBar(
        title: kid ? 'Hedefim' : 'Hedefler',
        automaticallyImplyLeading: false,
      ),
      body: Column(
        children: [
          TabBar(
            controller: _tabs,
            tabs: const [Tab(text: 'Hedefler'), Tab(text: 'Zarflar')],
          ),
          const Expanded(
            child: TabBarView(
              children: [_GoalsPane(), _EnvelopesPane()],
            ),
          ),
        ],
      ),
    );
  }
}

// --- Goals pane ---------------------------------------------------------------

class _GoalsPane extends StatefulWidget {
  const _GoalsPane();

  @override
  State<_GoalsPane> createState() => _GoalsPaneState();
}

class _GoalsPaneState extends State<_GoalsPane> {
  bool _loading = true;
  String? _error;
  List<Category> _categories = [];
  List<SavingGoal> _goals = [];
  final Map<String, SavingGoalProgress> _progress = {};
  int _revision = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final revision = context.watch<AuthStore>().profileRevision;
    if (revision != _revision) {
      _revision = revision;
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
      final results = await Future.wait<dynamic>([
        auth.guard(() => auth.api.categories()),
        auth.guard(() => auth.api.savingGoals()),
      ]);
      final goals = results[1] as List<SavingGoal>;
      final progress = <String, SavingGoalProgress>{};
      await Future.wait(goals.map((goal) async {
        try {
          progress[goal.id] = await auth.api.goalProgress(goal.id);
        } catch (_) {}
      }));
      if (!mounted) return;
      setState(() {
        _categories = results[0] as List<Category>;
        _goals = goals;
        _progress
          ..clear()
          ..addAll(progress);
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
    if (_loading) return const LoadingView(label: 'Hedefler yükleniyor…');
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    final accumulation =
        _goals.where((g) => g.goalType == 'accumulation').toList();
    final reduction =
        _goals.where((g) => g.goalType != 'accumulation').toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _GoalCreateCard(
              categories: _categories, onSaved: _load, kid: kid),
          const SizedBox(height: 16),
          if (_goals.isEmpty)
            EmptyView(
              icon: Icons.flag_outlined,
              title: kid ? 'Henüz hedefin yok' : 'Henüz hedef yok',
              body: kid
                  ? 'Bisiklet, oyun, kitap… Biriktirmek istediğin şeyi hedef yap!'
                  : 'Birikim veya tasarruf hedefi oluştur, koçun takip etsin.',
            )
          else ...[
            if (accumulation.isNotEmpty) ...[
              const SectionTitle(
                  eyebrow: 'Birikim', title: 'Birikim hedefleri'),
              const SizedBox(height: 8),
              for (final goal in accumulation)
                _GoalCard(
                  goal: goal,
                  progress: _progress[goal.id],
                  onChanged: _load,
                ),
              const SizedBox(height: 12),
            ],
            if (reduction.isNotEmpty) ...[
              const SectionTitle(
                  eyebrow: 'Tasarruf', title: 'Tasarruf hedefleri'),
              const SizedBox(height: 8),
              for (final goal in reduction)
                _GoalCard(
                  goal: goal,
                  progress: _progress[goal.id],
                  onChanged: _load,
                ),
            ],
          ],
        ],
      ),
    );
  }
}

class _GoalCreateCard extends StatefulWidget {
  const _GoalCreateCard({
    required this.categories,
    required this.onSaved,
    required this.kid,
  });

  final List<Category> categories;
  final Future<void> Function() onSaved;
  final bool kid;

  @override
  State<_GoalCreateCard> createState() => _GoalCreateCardState();
}

class _GoalCreateCardState extends State<_GoalCreateCard> {
  String _mode = 'accumulation';
  final _title = TextEditingController();
  final _targetAmount = TextEditingController();
  final _currentAmount = TextEditingController();
  final _percent = TextEditingController(text: '15');
  String? _categoryId;
  DateTime? _targetDate;
  bool _busy = false;
  bool _expanded = false;

  @override
  void dispose() {
    _title.dispose();
    _targetAmount.dispose();
    _currentAmount.dispose();
    _percent.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    Map<String, dynamic> body;
    if (_mode == 'accumulation') {
      final target = parseMoneyInput(_targetAmount.text);
      if (target == null) {
        showSnack(context, 'Hedef tutarı kontrol eder misin?',
            error: true);
        return;
      }
      final current = _currentAmount.text.trim().isEmpty
          ? '0.00'
          : parseMoneyInput(_currentAmount.text);
      if (current == null) {
        showSnack(context, 'Mevcut tutarı kontrol eder misin?',
            error: true);
        return;
      }
      if (_targetDate == null) {
        showSnack(context, 'Hedef tarihini seç.', error: true);
        return;
      }
      body = {
        'goal_type': 'accumulation',
        'title': _title.text.trim().isEmpty ? null : _title.text.trim(),
        'target_amount': target,
        'current_amount': current,
        'target_date': _targetDate!.toUtc().toIso8601String(),
      };
    } else {
      if (_categoryId == null) {
        showSnack(context, 'Bir kategori seç.', error: true);
        return;
      }
      final percent = int.tryParse(_percent.text.trim()) ?? 0;
      if (percent < 1 || percent > 50) {
        showSnack(context, 'Hedef yüzde 1–50 arasında olmalı.',
            error: true);
        return;
      }
      body = {
        'goal_type': 'expense_reduction',
        'title': _title.text.trim().isEmpty ? null : _title.text.trim(),
        'category_id': _categoryId,
        'target_reduction_percent': percent,
      };
    }
    setState(() => _busy = true);
    try {
      await context.read<AuthStore>().api.createSavingGoal(body);
      if (mounted) {
        showSnack(context, 'Hedef oluşturuldu.');
        _title.clear();
        _targetAmount.clear();
        _currentAmount.clear();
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
              Expanded(
                child: SectionTitle(
                  eyebrow: widget.kid ? 'Yeni hedefim' : 'Yeni hedef',
                  title: _mode == 'accumulation'
                      ? 'Birikim hedefi'
                      : 'Tasarruf hedefi',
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
                  value: 'accumulation', label: Text('Birikim')),
              ButtonSegment(value: 'reduction', label: Text('Tasarruf')),
            ],
            selected: {_mode},
            onSelectionChanged: (values) =>
                setState(() => _mode = values.first),
          ),
          if (!_expanded && _mode == 'accumulation') ...[
            const SizedBox(height: 10),
            TextField(
              controller: _title,
              decoration: InputDecoration(
                labelText: widget.kid
                    ? 'Ne için biriktiriyorsun? (örn. Bisiklet)'
                    : 'Başlık (örn. Tatil)',
                prefixIcon: const Icon(Icons.flag_outlined),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _targetAmount,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Hedef tutar (₺)',
                prefixIcon: Icon(Icons.savings_outlined),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _targetDate ??
                      DateTime.now()
                          .add(const Duration(days: 180)),
                  firstDate: DateTime.now(),
                  lastDate:
                      DateTime.now().add(const Duration(days: 3650)),
                  helpText: 'Hedef tarihi',
                );
                if (picked != null) {
                  setState(() => _targetDate = picked);
                }
              },
              icon: const Icon(Icons.event_outlined),
              label: Text(_targetDate == null
                  ? 'Hedef tarihi seç'
                  : 'Hedef: ${formatPickedDate(_targetDate!)}'),
            ),
          ],
          if (!_expanded && _mode == 'reduction') ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _categoryId,
              decoration: const InputDecoration(
                labelText: 'Hangi kategoride tasarruf?',
                prefixIcon: Icon(Icons.category_outlined),
              ),
              items: [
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
              controller: _percent,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Hedef azaltma (%) — 1–50',
                prefixIcon: Icon(Icons.percent),
              ),
            ),
          ],
          if (_expanded) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _title,
              decoration: const InputDecoration(
                labelText: 'Başlık (isteğe bağlı)',
                prefixIcon: Icon(Icons.title_outlined),
              ),
            ),
            if (_mode == 'accumulation') ...[
              const SizedBox(height: 10),
              TextField(
                controller: _targetAmount,
                keyboardType: const TextInputType.numberWithOptions(
                    decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Hedef tutar (₺)',
                  prefixIcon: Icon(Icons.savings_outlined),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _currentAmount,
                keyboardType: const TextInputType.numberWithOptions(
                    decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Mevcut tutar (₺)',
                  prefixIcon:
                      Icon(Icons.account_balance_wallet_outlined),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _targetDate ??
                        DateTime.now()
                            .add(const Duration(days: 180)),
                    firstDate: DateTime.now(),
                    lastDate:
                        DateTime.now().add(const Duration(days: 3650)),
                    helpText: 'Hedef tarihi',
                  );
                  if (picked != null) {
                    setState(() => _targetDate = picked);
                  }
                },
                icon: const Icon(Icons.event_outlined),
                label: Text(_targetDate == null
                    ? 'Hedef tarihi seç'
                    : 'Hedef: ${formatPickedDate(_targetDate!)}'),
              ),
            ] else ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _categoryId,
                decoration: const InputDecoration(
                  labelText: 'Kategori',
                  prefixIcon: Icon(Icons.category_outlined),
                ),
                items: [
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
                controller: _percent,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Hedef azaltma (%) — 1–50',
                  prefixIcon: Icon(Icons.percent),
                ),
              ),
            ],
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Hedefi oluştur'),
          ),
        ],
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.goal,
    required this.progress,
    required this.onChanged,
  });

  final SavingGoal goal;
  final SavingGoalProgress? progress;
  final Future<void> Function() onChanged;

  String _statusLabel(String status) {
    switch (status) {
      case 'active':
        return 'Aktif';
      case 'paused':
        return 'Duraklatıldı';
      case 'completed':
        return 'Tamamlandı';
      default:
        return status;
    }
  }

  void _open(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        maxChildSize: 0.92,
        builder: (context, controller) => _GoalDetailSheet(
          goal: goal,
          progress: progress,
          onChanged: onChanged,
          scrollController: controller,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final percent = double.tryParse(
            (progress?.progressPercent ?? '0').replaceAll(',', '.')) ??
        0;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(goal.title,
            style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
                '${goal.categoryName} · ${_statusLabel(goal.status)}'),
            const SizedBox(height: 6),
            RoundedProgressBar(value: percent / 100, height: 8),
          ],
        ),
        trailing: Text('%${percent.round()}',
            style: const TextStyle(fontWeight: FontWeight.w800)),
        onTap: () => _open(context),
      ),
    );
  }
}

class _GoalDetailSheet extends StatefulWidget {
  const _GoalDetailSheet({
    required this.goal,
    required this.progress,
    required this.onChanged,
    required this.scrollController,
  });

  final SavingGoal goal;
  final SavingGoalProgress? progress;
  final Future<void> Function() onChanged;
  final ScrollController scrollController;

  @override
  State<_GoalDetailSheet> createState() => _GoalDetailSheetState();
}

class _GoalDetailSheetState extends State<_GoalDetailSheet> {
  final _contribution = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _contribution.dispose();
    super.dispose();
  }

  Future<void> _patch(Map<String, dynamic> body, String done) async {
    setState(() => _busy = true);
    try {
      await context
          .read<AuthStore>()
          .api
          .updateSavingGoal(widget.goal.id, body);
      await widget.onChanged();
      if (mounted) {
        Navigator.of(context).pop();
        showSnack(context, done);
      }
    } on ApiError catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _contribute() async {
    final normalized = parseMoneyInput(_contribution.text);
    if (normalized == null) {
      showSnack(context, 'Katkı tutarını kontrol eder misin?',
          error: true);
      return;
    }
    await _patch({'contribution_amount': normalized},
        'Katkın kaydedildi.');
  }

  Future<void> _delete() async {
    final confirmed = await confirmDelete(
      context,
      title: 'Hedef silinsin mi?',
      body: widget.goal.title,
    );
    if (!confirmed) return;
    setState(() => _busy = true);
    try {
      // ignore: use_build_context_synchronously
      await context
          .read<AuthStore>()
          .api
          .deleteSavingGoal(widget.goal.id);
      await widget.onChanged();
      // ignore: use_build_context_synchronously
      Navigator.of(context).pop();
    } on ApiError catch (e) {
      // ignore: use_build_context_synchronously
      showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _askCoach() {
    Navigator.of(context).pop();
    context.read<AppState>().rememberPendingChatMessage(
          PendingChatMessage(
            message:
                'Bu hedefim için bana bir plan çıkar: ${widget.goal.title}',
            source: 'goals',
            title: widget.goal.title,
          ),
        );
    context.read<AppState>().requestTab(3);
  }

  @override
  Widget build(BuildContext context) {
    final goal = widget.goal;
    final progress = widget.progress;
    final percent = double.tryParse(
            (progress?.progressPercent ?? '0').replaceAll(',', '.')) ??
        0;
    final milestone = percent >= 100
        ? 'Hedefe ulaştın!'
        : percent >= 75
            ? '%75 barajını geçtin!'
            : percent >= 50
                ? 'Yarıyı geçtin!'
                : percent >= 25
                    ? '%25 barajını geçtin!'
                    : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: ListView(
        controller: widget.scrollController,
        children: [
          Text(goal.title,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800)),
          Text(
              '${goal.categoryName} · ${formatDateTR(goal.startDate)} – ${formatDateTR(goal.endDate)}'),
          const SizedBox(height: 12),
          RoundedProgressBar(value: percent / 100),
          const SizedBox(height: 6),
          Text('%${percent.toStringAsFixed(1).replaceAll('.', ',')} tamamlandı',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          if (milestone != null) ...[
            const SizedBox(height: 6),
            StampLabel(text: milestone, icon: Icons.celebration_outlined),
          ],
          if (progress != null) ...[
            const SizedBox(height: 12),
            _ProgressRow(
                label: 'Gerçekleşen harcama',
                value: formatAmount(progress.actualSpending)),
            _ProgressRow(
                label: 'Biriken', value: formatAmount(progress.savedAmount)),
            _ProgressRow(
                label: 'Kalan limit',
                value: formatAmount(progress.remainingLimit)),
            if (progress.tactics.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text('Koç taktikleri',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              for (final tactic in progress.tactics)
                Text('• $tactic'),
            ],
          ],
          if (goal.goalType == 'accumulation' &&
              goal.status == 'active') ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _contribution,
                    keyboardType:
                        const TextInputType.numberWithOptions(
                            decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'Katkı (₺)'),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _busy ? null : _contribute,
                  child: const Text('Ekle'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (goal.status == 'active')
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _patch({'status': 'paused'},
                          'Hedef duraklatıldı.'),
                  child: const Text('Duraklat'),
                ),
              if (goal.status == 'paused')
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _patch({'status': 'active'},
                          'Hedef sürdürülüyor.'),
                  child: const Text('Sürdür'),
                ),
              if (goal.status != 'completed')
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _patch({'status': 'completed'},
                          'Hedef tamamlandı.'),
                  child: const Text('Tamamlandı'),
                ),
              FilledButton.tonalIcon(
                onPressed: _askCoach,
                icon: const Icon(Icons.chat_bubble_outline, size: 18),
                label: const Text('Koçtan plan iste'),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _delete,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Sil'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProgressRow extends StatelessWidget {
  const _ProgressRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value,
              style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

// --- Envelopes pane --------------------------------------------------------------

class _EnvelopesPane extends StatefulWidget {
  const _EnvelopesPane();

  @override
  State<_EnvelopesPane> createState() => _EnvelopesPaneState();
}

class _EnvelopesPaneState extends State<_EnvelopesPane> {
  bool _loading = true;
  String? _error;
  TransactionSummary? _summary;
  String? _selectedSlug;
  int _revision = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final revision = context.watch<AuthStore>().profileRevision;
    if (revision != _revision) {
      _revision = revision;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final summary = await context
          .read<AuthStore>()
          .guard(() => context.read<AuthStore>().api.summary());
      if (!mounted) return;
      setState(() {
        _summary = summary;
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
    if (_loading) return const LoadingView(label: 'Zarflar yükleniyor…');
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    final envelopes = [...(_summary?.envelopes ?? [])];
    // Sort: over → watch → savings → safe (web behavior).
    int rank(BudgetEnvelope e) {
      if (e.status == 'over') return 0;
      if (e.status == 'watch') return 1;
      if (e.isSavingsGoal) return 2;
      return 3;
    }

    envelopes.sort((a, b) => rank(a).compareTo(rank(b)));
    var totalBudget = 0;
    var totalRemaining = 0;
    for (final envelope in envelopes) {
      totalBudget += amountToKurus(envelope.budget);
      totalRemaining += amountToKurus(envelope.remaining);
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _EnvelopeCreateCard(onSaved: _load),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: 'Toplam limit',
                  value: formatKurus(totalBudget),
                  icon: Icons.mail_outline,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StatTile(
                  label: 'Kalan',
                  value: formatKurus(totalRemaining),
                  icon: Icons.savings_outlined,
                  accent: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StatTile(
                  label: 'Açık zarf',
                  value: '${envelopes.length}',
                  icon: Icons.folder_open_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (envelopes.isEmpty)
            const EmptyView(
              icon: Icons.mail_outlined,
              title: 'Henüz zarfın yok',
              body: 'Yukarıdan ilk zarfını oluştur; ay başı bütçeni parçalara böl.',
            )
          else
            for (final envelope in envelopes)
              _EnvelopeCard(
                envelope: envelope,
                selected: _selectedSlug == envelope.slug,
                onTap: () => setState(() => _selectedSlug =
                    _selectedSlug == envelope.slug
                        ? null
                        : envelope.slug),
                onChanged: _load,
              ),
        ],
      ),
    );
  }
}

class _EnvelopeCreateCard extends StatefulWidget {
  const _EnvelopeCreateCard({required this.onSaved});

  final Future<void> Function() onSaved;

  @override
  State<_EnvelopeCreateCard> createState() => _EnvelopeCreateCardState();
}

class _EnvelopeCreateCardState extends State<_EnvelopeCreateCard> {
  final _name = TextEditingController();
  final _budget = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _budget.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_name.text.trim().length < 2) {
      showSnack(context, 'Zarf adını yaz (en az 2 harf).',
          error: true);
      return;
    }
    final normalized = parseMoneyInput(_budget.text);
    if (normalized == null) {
      showSnack(context, 'Limit tutarını kontrol eder misin?',
          error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await context
          .read<AuthStore>()
          .api
          .createEnvelope(_name.text.trim(), normalized);
      if (mounted) {
        showSnack(context, 'Zarf oluşturuldu.');
        _name.clear();
        _budget.clear();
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
          const SectionTitle(
              eyebrow: 'Yeni zarf', title: 'Aylık limit belirle'),
          const SizedBox(height: 10),
          TextField(
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'Zarf adı (örn. Market)',
              prefixIcon: Icon(Icons.mail_outlined),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _budget,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Aylık limit (₺)',
              prefixIcon: Icon(Icons.payments_outlined),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Zarfı oluştur'),
          ),
        ],
      ),
    );
  }
}

class _EnvelopeCard extends StatelessWidget {
  const _EnvelopeCard({
    required this.envelope,
    required this.selected,
    required this.onTap,
    required this.onChanged,
  });

  final BudgetEnvelope envelope;
  final bool selected;
  final VoidCallback onTap;
  final Future<void> Function() onChanged;

  String _statusLabel() {
    if (envelope.isSavingsGoal) return 'Birikim';
    switch (envelope.status) {
      case 'safe':
        return 'Rahat';
      case 'watch':
        return 'Dikkat';
      case 'over':
        return 'Aşıldı';
      default:
        return envelope.status;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final used = double.tryParse(
            (envelope.usedPercent ?? '0').replaceAll(',', '.')) ??
        0;
    final statusColor = envelope.status == 'over'
        ? scheme.error
        : envelope.status == 'watch'
            ? scheme.tertiary
            : scheme.primary;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(26),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(envelope.label,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16)),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      _statusLabel(),
                      style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 12),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              RoundedProgressBar(
                  value: used / 100, color: statusColor),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  _Tile('Limit', formatAmount(envelope.budget)),
                  _Tile(
                      envelope.isSavingsGoal
                          ? 'Biriken'
                          : 'Harcanan',
                      formatAmount(envelope.spent)),
                  _Tile('Kalan', formatAmount(envelope.remaining)),
                  _Tile(
                      envelope.isSavingsGoal
                          ? 'Günlük hedef'
                          : 'Güvenli günlük',
                      formatAmount(envelope.safeDailyAmount)),
                ],
              ),
              if (selected) ...[
                const SizedBox(height: 8),
                Text(
                  envelope.status == 'over'
                      ? 'Bu zarf aşıldı; kalan günlerde bu kategoriye dikkat et.'
                      : envelope.status == 'watch'
                          ? 'Limitin çoğunu kullandın; ay sonuna kadar tempolu git.'
                          : 'Gidişat iyi görünüyor; böyle devam et.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                _EnvelopeEditor(
                    envelope: envelope, onChanged: onChanged),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: Theme.of(context).textTheme.bodySmall),
        Text(value,
            style:
                const TextStyle(fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class _EnvelopeEditor extends StatefulWidget {
  const _EnvelopeEditor({required this.envelope, required this.onChanged});

  final BudgetEnvelope envelope;
  final Future<void> Function() onChanged;

  @override
  State<_EnvelopeEditor> createState() => _EnvelopeEditorState();
}

class _EnvelopeEditorState extends State<_EnvelopeEditor> {
  late final TextEditingController _budget;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _budget = TextEditingController(
        text: widget.envelope.budget.replaceAll('.', ','));
  }

  @override
  void dispose() {
    _budget.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final normalized = parseMoneyInput(_budget.text);
    if (normalized == null) {
      showSnack(context, 'Limit tutarını kontrol eder misin?',
          error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await context
          .read<AuthStore>()
          .api
          .updateEnvelope(widget.envelope.slug, normalized);
      await widget.onChanged();
      if (mounted) showSnack(context, 'Zarf limiti güncellendi.');
    } on ApiError catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await confirmDelete(
      context,
      title: 'Zarf silinsin mi?',
      body:
          '${widget.envelope.label} kaldırılacak; işlemlerin duracak.',
    );
    if (!confirmed) return;
    try {
      // ignore: use_build_context_synchronously
      await context
          .read<AuthStore>()
          .api
          .deleteEnvelope(widget.envelope.slug);
      await widget.onChanged();
    } on ApiError catch (e) {
      // ignore: use_build_context_synchronously
      showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _budget,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            decoration:
                const InputDecoration(labelText: 'Limit (₺)'),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: const Text('Güncelle'),
        ),
        IconButton(
          tooltip: 'Zarfı sil',
          icon: Icon(Icons.delete_outline,
              color: Theme.of(context).colorScheme.error),
          onPressed: _delete,
        ),
      ],
    );
  }
}
