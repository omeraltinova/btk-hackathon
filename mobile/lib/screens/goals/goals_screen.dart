import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_client.dart';
import '../../core/format/tl_format.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/ledger_charts.dart';
import '../../core/widgets/ledger_widgets.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';

/// Hedefler + Zarflar — `/goals` counterpart. Two tabs: saving goals (with
/// progress + contribution) and budget envelopes (set/adjust/delete).
class GoalsScreen extends StatefulWidget {
  const GoalsScreen({super.key, this.showEnvelopes = false});

  /// When opened from the menu's "Zarflar" item, jump straight to envelopes.
  final bool showEnvelopes;

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {
  List<SavingGoal>? _goals;
  Map<String, SavingGoalProgress> _progress = {};
  List<BudgetEnvelope>? _envelopes;
  List<Category>? _categories;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final api = context.read<AppState>().api;
      final goals = await api.requestJson(
        '/api/saving-goals',
        fromJson: (j) => (j as List)
            .map((e) => SavingGoal.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
      final summary = await api.requestJson(
        '/api/transactions/summary',
        fromJson: (j) =>
            TransactionSummary.fromJson(Map<String, dynamic>.from(j)),
      );
      final cats = await api.requestJson(
        '/api/categories',
        fromJson: (j) => (j as List)
            .map((e) => Category.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
      final progress = <String, SavingGoalProgress>{};
      for (final g in goals) {
        try {
          progress[g.id] = await api.requestJson(
            '/api/saving-goals/${g.id}/progress',
            fromJson: (j) =>
                SavingGoalProgress.fromJson(Map<String, dynamic>.from(j)),
          );
        } catch (_) {/* progress optional */}
      }
      if (mounted) {
        setState(() {
          _goals = goals;
          _envelopes = summary.envelopes;
          _categories = cats;
          _progress = progress;
        });
      }
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.detail);
    }
  }

  void _toast(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m)));

  Future<void> _createGoal() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => GoalFormSheet(categories: _categories ?? const []),
    );
    if (created == true) _load();
  }

  Future<void> _editEnvelope(BudgetEnvelope? existing) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => EnvelopeFormSheet(
        categories: _categories ?? const [],
        existing: existing,
      ),
    );
    if (saved == true) _load();
  }

  Future<void> _deleteGoal(SavingGoal g) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hedefi sil'),
        content: Text('"${g.title}" silinsin mi?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await context.read<AppState>().api.requestJson<void>(
          '/api/saving-goals/${g.id}',
          method: 'DELETE',
          fromJson: (_) {});
      _load();
    } on ApiError catch (e) {
      _toast(e.detail);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final isKid = context.watch<AppState>().isKidMode;
    return DefaultTabController(
      length: 2,
      initialIndex: widget.showEnvelopes ? 1 : 0,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(isKid ? 'Hedefim' : 'Hedefler'),
          bottom: TabBar(
            tabs: [
              Tab(text: isKid ? 'Hedefim' : 'Hedefler'),
              const Tab(text: 'Zarflar'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () {
            final tab = DefaultTabController.of(context).index;
            if (tab == 0) {
              _createGoal();
            } else {
              _editEnvelope(null);
            }
          },
          child: const Icon(Icons.add),
        ),
        body: _error != null
            ? Center(
                child: Text(_error!,
                    style: TextStyle(color: palette.destructive)))
            : (_goals == null || _envelopes == null)
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    children: [
                      _GoalsTab(
                        goals: _goals!,
                        progress: _progress,
                        onRefresh: _load,
                        onDelete: _deleteGoal,
                      ),
                      _EnvelopesTab(
                        envelopes: _envelopes!,
                        onRefresh: _load,
                        onEdit: _editEnvelope,
                      ),
                    ],
                  ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _GoalsTab extends StatelessWidget {
  const _GoalsTab({
    required this.goals,
    required this.progress,
    required this.onRefresh,
    required this.onDelete,
  });

  final List<SavingGoal> goals;
  final Map<String, SavingGoalProgress> progress;
  final Future<void> Function() onRefresh;
  final ValueChanged<SavingGoal> onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    if (goals.isEmpty) {
      return const EmptyLedger(
        icon: Icons.flag_outlined,
        title: 'Henüz hedef yok',
        message:
            'Bir birikim hedefi oluştur ya da Koç\'tan öneri iste.',
      );
    }
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        itemCount: goals.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          final g = goals[i];
          final p = progress[g.id];
          final fraction = p != null
              ? ((double.tryParse(p.progressPercent) ?? 0) / 100)
                  .clamp(0.0, 1.0)
              : g.accumulationFraction;
          return CashEnvelope(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        g.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15.5,
                        ),
                      ),
                    ),
                    StatusChip(
                      switch (p?.statusLabel ?? g.status) {
                        'completed' => 'Tamamlandı',
                        'at_risk' => 'Riskte',
                        'over_limit' => 'Aşıldı',
                        'paused' => 'Duraklatıldı',
                        _ => 'Yolunda',
                      },
                      severity: p?.statusLabel ??
                          (g.isCompleted
                              ? 'safe'
                              : g.isPaused
                                  ? 'watch'
                                  : 'safe'),
                    ),
                    PopupMenuButton<String>(
                      onSelected: (v) {
                        if (v == 'delete') onDelete(g);
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                            value: 'delete', child: Text('Sil')),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  g.isAccumulation
                      ? '${formatAmount(g.currentAmount)} / '
                          '${formatAmount(g.targetAmount ?? '0')} birikti'
                      : 'Hedef: ${formatAmount(g.targetSpendingAmount)} '
                          '(${g.categoryName})',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: palette.mutedForeground,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                LedgerProgressBar(
                  fraction: fraction,
                  color: palette.severityColor(p?.statusLabel ?? 'safe'),
                ),
                if (p != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Bugüne kadar: ${formatAmount(p.actualSpending)} '
                    '· kalan: ${formatAmount(p.remainingLimit)}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: palette.mutedForeground,
                    ),
                  ),
                  if (p.tactics.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '💡 ${p.tactics.first}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _EnvelopesTab extends StatelessWidget {
  const _EnvelopesTab({
    required this.envelopes,
    required this.onRefresh,
    required this.onEdit,
  });

  final List<BudgetEnvelope> envelopes;
  final Future<void> Function() onRefresh;
  final ValueChanged<BudgetEnvelope?> onEdit;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    if (envelopes.isEmpty) {
      return EmptyLedger(
        icon: Icons.wallet_outlined,
        title: 'Zarf tanımlı değil',
        message: 'Kategori bazlı aylık bütçe zarfları oluştur.',
        actionLabel: 'Zarf oluştur',
        onAction: () => onEdit(null),
      );
    }
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        itemCount: envelopes.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          final e = envelopes[i];
          return CashEnvelope(
            onTap: () => onEdit(e),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        e.label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    StatusChip(
                      switch (e.status) {
                        'over' => 'Aşıldı',
                        'watch' => 'Dikkat',
                        _ => 'Güvende',
                      },
                      severity: e.status,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${formatAmount(e.spent)} / ${formatAmount(e.budget)}'
                  ' · ${e.daysLeftInMonth} gün kaldı',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: palette.mutedForeground,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                LedgerProgressBar(
                  fraction: e.usedFraction,
                  color: palette.severityColor(e.status),
                ),
                const SizedBox(height: 5),
                Text(
                  'Günlük güvenli: ${formatAmount(e.safeDailyAmount)}'
                  ' · kalan: ${formatAmount(e.remaining)}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: palette.severityColor(e.status),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Forms
// ---------------------------------------------------------------------------

class GoalFormSheet extends StatefulWidget {
  const GoalFormSheet({super.key, required this.categories});

  final List<Category> categories;

  @override
  State<GoalFormSheet> createState() => _GoalFormSheetState();
}

class _GoalFormSheetState extends State<GoalFormSheet> {
  final _title = TextEditingController();
  final _target = TextEditingController();
  final _monthly = TextEditingController();
  String _type = 'accumulation';
  String? _categoryId;
  DateTime? _targetDate;
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    final target = double.tryParse(_target.text.replaceAll(',', '.'));
    if (_title.text.trim().isEmpty) {
      setState(() => _error = 'Hedef başlığı gir.');
      return;
    }
    if (_type == 'accumulation') {
      if (target == null || target <= 0) {
        setState(() => _error = 'Geçerli bir hedef tutar gir.');
        return;
      }
      if (_targetDate == null) {
        setState(() => _error = 'Birikim hedefi için hedef tarihi seç.');
        return;
      }
    } else {
      if (_categoryId == null) {
        setState(() => _error = 'Kategori seç.');
        return;
      }
      if (target == null || target < 1 || target > 50) {
        setState(
            () => _error = 'Azaltma oranı %1 ile %50 arasında olmalı.');
        return;
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<AppState>().api.requestJson<void>(
        '/api/saving-goals',
        method: 'POST',
        body: {
          'title': _title.text.trim(),
          'goal_type': _type,
          if (_type == 'accumulation') ...{
            'target_amount': _target.text.replaceAll(',', '.'),
            'target_date': _dateKey(_targetDate!),
            if (_monthly.text.isNotEmpty)
              'monthly_contribution': _monthly.text.replaceAll(',', '.'),
          },
          if (_type == 'expense_reduction') ...{
            'category_id': _categoryId,
            'target_reduction_percent':
                _target.text.replaceAll(',', '.'),
          },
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

  static String _dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const StampLabel('Yeni Hedef'),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                    value: 'accumulation', label: Text('Birikim')),
                ButtonSegment(
                    value: 'expense_reduction',
                    label: Text('Harcama azalt')),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              decoration: const InputDecoration(
                  labelText: 'Hedef adı', hintText: 'Tatil fonu'),
            ),
            const SizedBox(height: 12),
            if (_type == 'expense_reduction')
              DropdownButtonFormField<String>(
                initialValue: _categoryId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: [
                  for (final c in widget.categories)
                    DropdownMenuItem(
                        value: c.id,
                        child: Text('${c.icon ?? ''} ${c.name}'.trim())),
                ],
                onChanged: (v) => setState(() => _categoryId = v),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _target,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: _type == 'accumulation'
                    ? 'Hedef tutar (₺)'
                    : 'Azaltma oranı (%)',
              ),
            ),
            if (_type == 'accumulation') ...[
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Hedef tarihi'),
                subtitle: Text(
                  _targetDate == null
                      ? 'Seçilmedi'
                      : '${_targetDate!.day.toString().padLeft(2, '0')}.'
                          '${_targetDate!.month.toString().padLeft(2, '0')}.'
                          '${_targetDate!.year}',
                ),
                trailing: const Icon(Icons.calendar_today_outlined),
                onTap: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: now.add(const Duration(days: 180)),
                    firstDate: now,
                    lastDate: now.add(const Duration(days: 3650)),
                    locale: const Locale('tr', 'TR'),
                  );
                  if (picked != null) {
                    setState(() => _targetDate = picked);
                  }
                },
              ),
              TextField(
                controller: _monthly,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: 'Aylık katkı (₺, isteğe bağlı)'),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: palette.destructive)),
            ],
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child:
                          CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Hedefi oluştur'),
            ),
          ],
        ),
      ),
    );
  }
}

class EnvelopeFormSheet extends StatefulWidget {
  const EnvelopeFormSheet({
    super.key,
    required this.categories,
    this.existing,
  });

  final List<Category> categories;
  final BudgetEnvelope? existing;

  @override
  State<EnvelopeFormSheet> createState() => _EnvelopeFormSheetState();
}

class _EnvelopeFormSheetState extends State<EnvelopeFormSheet> {
  String? _name;
  final _budget = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _budget.text = widget.existing?.budget ?? '';
  }

  Future<void> _save() async {
    if (widget.existing == null && _name == null) {
      setState(() => _error = 'Kategori seç.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final api = context.read<AppState>().api;
      if (widget.existing != null) {
        await api.requestJson<void>(
          '/api/categories/envelopes/${widget.existing!.slug}',
          method: 'PATCH',
          body: {'budget_monthly': _budget.text.replaceAll(',', '.')},
          fromJson: (_) {},
        );
      } else {
        // EnvelopeCreate takes the category/envelope *name* — the backend
        // resolves it to the built-in slug or creates a custom envelope.
        await api.requestJson<void>(
          '/api/categories/envelopes',
          method: 'POST',
          body: {
            'name': _name,
            'budget_monthly': _budget.text.replaceAll(',', '.'),
          },
          fromJson: (_) {},
        );
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiError catch (e) {
      setState(() => _error = e.detail);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    if (widget.existing == null) return;
    try {
      await context.read<AppState>().api.requestJson<void>(
          '/api/categories/envelopes/${widget.existing!.slug}',
          method: 'DELETE',
          fromJson: (_) {});
      if (mounted) Navigator.pop(context, true);
    } on ApiError catch (e) {
      setState(() => _error = e.detail);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StampLabel(
              widget.existing != null ? 'Zarfı Düzenle' : 'Yeni Zarf'),
          const SizedBox(height: 12),
          if (widget.existing == null)
            DropdownButtonFormField<String>(
              initialValue: _name,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Kategori'),
              // Names deduped — the backend resolves the envelope by name.
              items: [
                for (final c in {
                  for (final cat in widget.categories) cat.name: cat
                }.values)
                  DropdownMenuItem(
                    value: c.name,
                    child: Text('${c.icon ?? ''} ${c.name}'.trim()),
                  ),
              ],
              onChanged: (v) => setState(() => _name = v),
            )
          else
            Text(widget.existing!.label,
                style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          TextField(
            controller: _budget,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            decoration:
                const InputDecoration(labelText: 'Aylık bütçe (₺)'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: palette.destructive)),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              if (widget.existing != null)
                TextButton(
                  onPressed: _delete,
                  child: Text('Zarfı kaldır',
                      style: TextStyle(color: palette.destructive)),
                ),
              const Spacer(),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child:
                            CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Kaydet'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
