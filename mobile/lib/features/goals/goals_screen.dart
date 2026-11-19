import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format/category_groups.dart';
import '../../core/format/datetime_tr.dart';
import '../../core/format/money.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../state/app_state.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';

class _GoalTemplate {
  const _GoalTemplate({required this.title, required this.amount, required this.label});
  final String title;
  final String amount;
  final String label;
}

const List<_GoalTemplate> _adultGoalTemplates = <_GoalTemplate>[
  _GoalTemplate(title: 'Bayram parası', amount: '1000', label: 'Bayram parası — 1.000 ₺'),
  _GoalTemplate(title: 'Diş parası', amount: '500', label: 'Diş parası — 500 ₺'),
  _GoalTemplate(title: 'Yeni okul', amount: '2500', label: 'Yeni okul — 2.500 ₺'),
  _GoalTemplate(title: 'Doğum günü hediyesi', amount: '750', label: 'Doğum günü hediyesi — 750 ₺'),
  _GoalTemplate(title: 'Acil durum', amount: '5000', label: 'Acil durum — 5.000 ₺'),
];

const List<_GoalTemplate> _kidGoalTemplates = <_GoalTemplate>[
  _GoalTemplate(title: 'Kumbara', amount: '200', label: 'Kumbara — 200 ₺'),
  _GoalTemplate(title: 'Bayram param', amount: '300', label: 'Bayram param — 300 ₺'),
  _GoalTemplate(title: 'Oyuncak', amount: '500', label: 'Oyuncak — 500 ₺'),
  _GoalTemplate(title: 'Dondurma bütçem', amount: '100', label: 'Dondurma bütçem — 100 ₺'),
];

const List<({int threshold, String message})> _goalMilestones = [
  (threshold: 25, message: "Güzel başlangıç! Hedefin %25'ine ulaştın."),
  (threshold: 50, message: "Yarısını geçtin. Hedefin %50'si tamam."),
  (threshold: 75, message: "Son düzlük. Hedefin %75'ine ulaştın."),
  (threshold: 100, message: 'Hedef tamamlandı. Harika iş!'),
];

const List<String> _envelopeSuggestions = <String>[
  'Market',
  'Fatura',
  'Okul',
  'Ulaşım',
  'Harçlık',
  'Birikim',
];

class GoalsScreen extends StatefulWidget {
  const GoalsScreen({super.key});

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {
  String _surface = 'goals'; // goals | envelopes
  List<SavingGoal> _goals = const [];
  List<Category> _categories = const [];
  TransactionSummary? _summary;
  bool _loading = true;
  String? _error;
  int _lastRevision = -1;

  // Goal creation form state
  String _goalMode = 'accumulation'; // accumulation | expense_reduction
  final _titleCtrl = TextEditingController();
  final _targetAmountCtrl = TextEditingController();
  final _currentAmountCtrl = TextEditingController(text: '0');
  final _monthlyContribCtrl = TextEditingController();
  final _reductionPctCtrl = TextEditingController(text: '15');
  String _selectedCategoryId = '';
  DateTime _targetDate = istanbulNow().add(const Duration(days: 365));
  bool _creatingGoal = false;

  // Envelope creation & edit drafts
  final _newEnvelopeNameCtrl = TextEditingController();
  final _newEnvelopeBudgetCtrl = TextEditingController();
  bool _creatingEnvelope = false;
  final Map<String, TextEditingController> _envelopeBudgetCtrls = <String, TextEditingController>{};

  @override
  void dispose() {
    _titleCtrl.dispose();
    _targetAmountCtrl.dispose();
    _currentAmountCtrl.dispose();
    _monthlyContribCtrl.dispose();
    _reductionPctCtrl.dispose();
    _newEnvelopeNameCtrl.dispose();
    _newEnvelopeBudgetCtrl.dispose();
    for (final c in _envelopeBudgetCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = context.watch<AppState>();
    if (appState.goalsStartOnEnvelopes && !appState.isKidMode) {
      _surface = 'envelopes';
      appState.clearGoalsTabFlag();
    }
    if (appState.isKidMode && _surface == 'envelopes') {
      _surface = 'goals';
    }
    if (_lastRevision != appState.dataRevision) {
      _lastRevision = appState.dataRevision;
      unawaited(_loadAll());
    }
  }

  Future<void> _loadAll() async {
    final appState = context.read<AppState>();
    if (!appState.isAuthenticated) return;
    if (_goals.isEmpty && _summary == null && mounted) setState(() => _loading = true);

    try {
      final results = await Future.wait<Object?>([
        appState.api.get<List<SavingGoal>>(
          '/api/saving-goals',
          (json) => (json as List)
              .map((e) => SavingGoal.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList(),
        ),
        appState.api.get<List<Category>>(
          '/api/categories',
          (json) => (json as List)
              .map((e) => Category.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList(),
        ),
        appState.api.get<TransactionSummary>(
          '/api/transactions/summary',
          (json) => TransactionSummary.fromJson(Map<String, dynamic>.from(json as Map)),
        ),
      ]);

      if (!mounted) return;
      final goals = results[0] as List<SavingGoal>;
      final cats = results[1] as List<Category>;
      final summary = results[2] as TransactionSummary;
      final expenseCats = sortCategories(categoriesForType(cats, 'expense'));

      for (final env in summary.envelopes) {
        _envelopeBudgetCtrls.putIfAbsent(
          env.slug,
          () => TextEditingController(text: amountInput(env.budget)),
        );
      }

      setState(() {
        _goals = goals;
        _categories = cats;
        _summary = summary;
        if (_selectedCategoryId.isEmpty && expenseCats.isNotEmpty) {
          _selectedCategoryId = expenseCats.first.id;
        }
        _loading = false;
        _error = null;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err is ApiError ? err.detail : 'Hedef ve zarf bilgileri yüklenemedi.';
        _loading = false;
      });
    }
  }

  Future<void> _createGoal() async {
    final appState = context.read<AppState>();
    setState(() {
      _creatingGoal = true;
      _error = null;
    });

    try {
      final body = <String, dynamic>{
        'goal_type': _goalMode,
        if (_titleCtrl.text.trim().isNotEmpty) 'title': _titleCtrl.text.trim(),
      };

      if (_goalMode == 'accumulation') {
        final targetNorm = normalizeAmountInput(_targetAmountCtrl.text);
        if (!isValidPositiveAmount(targetNorm)) {
          setState(() {
            _error = "Hedef tutarı 1000,00 biçiminde ve 0'dan büyük girer misin?";
            _creatingGoal = false;
          });
          return;
        }
        final currentNorm = normalizeAmountInput(
          _currentAmountCtrl.text.trim().isEmpty ? '0' : _currentAmountCtrl.text,
        );
        if (amountToKurus(currentNorm) >= amountToKurus(targetNorm)) {
          setState(() {
            _error = 'Başlangıç tutarı hedef tutardan küçük olmalı.';
            _creatingGoal = false;
          });
          return;
        }
        body['target_amount'] = targetNorm;
        body['current_amount'] = currentNorm;
        body['target_date'] = fromIstanbulWallClock(_targetDate).toUtc().toIso8601String();
        final contribNorm = normalizeAmountInput(_monthlyContribCtrl.text);
        if (_monthlyContribCtrl.text.trim().isNotEmpty && isValidPositiveAmount(contribNorm)) {
          body['monthly_contribution'] = contribNorm;
        }
      } else {
        if (_selectedCategoryId.isEmpty) {
          setState(() {
            _error = 'Gider azaltma hedefi için kategori seçmelisin.';
            _creatingGoal = false;
          });
          return;
        }
        final pct = int.tryParse(_reductionPctCtrl.text.trim()) ?? 15;
        body['category_id'] = _selectedCategoryId;
        body['target_reduction_percent'] = pct.clamp(1, 50);
      }

      await appState.api.post<SavingGoal>(
        '/api/saving-goals',
        (json) => SavingGoal.fromJson(Map<String, dynamic>.from(json as Map)),
        body: body,
      );
      if (!mounted) return;
      _titleCtrl.clear();
      _targetAmountCtrl.clear();
      _currentAmountCtrl.text = '0';
      _monthlyContribCtrl.clear();
      setState(() => _creatingGoal = false);
      appState.notifyDataChanged();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hedef oluşturuldu!')),
      );
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err is ApiError ? err.detail : 'Hedef oluşturulamadı.';
        _creatingGoal = false;
      });
    }
  }

  Future<void> _contributeToGoal(SavingGoal goal) async {
    final contribCtrl = TextEditingController();
    final addedNorm = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${goal.title} — Katkı ekle'),
        content: TextField(
          controller: contribCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Katkı tutarı (₺)',
            hintText: '250,00',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () {
              final norm = normalizeAmountInput(contribCtrl.text);
              if (!isValidPositiveAmount(norm)) return;
              Navigator.of(ctx).pop(norm);
            },
            child: const Text('Ekle'),
          ),
        ],
      ),
    );
    contribCtrl.dispose();
    if (addedNorm == null || !mounted) return;

    final appState = context.read<AppState>();
    try {
      final prevPercent = _goalProgressPercent(goal);
      final updated = await appState.api.patch<SavingGoal>(
        '/api/saving-goals/${goal.id}',
        (json) => SavingGoal.fromJson(Map<String, dynamic>.from(json as Map)),
        body: <String, dynamic>{'contribution_amount': addedNorm},
      );
      if (!mounted) return;
      appState.notifyDataChanged();

      final newPercent = _goalProgressPercent(updated);
      String? milestoneMsg;
      for (final m in _goalMilestones) {
        if (prevPercent < m.threshold && newPercent >= m.threshold) {
          milestoneMsg = m.message;
        }
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(milestoneMsg ?? 'Katkı eklendi!')),
      );
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err is ApiError ? err.detail : 'Katkı eklenemedi.')),
        );
      }
    }
  }

  Future<void> _updateGoalStatus(SavingGoal goal, String newStatus) async {
    final appState = context.read<AppState>();
    try {
      await appState.api.patch<SavingGoal>(
        '/api/saving-goals/${goal.id}',
        (json) => SavingGoal.fromJson(Map<String, dynamic>.from(json as Map)),
        body: <String, dynamic>{'status': newStatus},
      );
      appState.notifyDataChanged();
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err is ApiError ? err.detail : 'Durum güncellenemedi.')),
        );
      }
    }
  }

  Future<void> _deleteGoal(SavingGoal goal) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hedefi sil?'),
        content: Text('${goal.title} kalıcı olarak silinsin mi?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final appState = context.read<AppState>();
    try {
      await appState.api.delete('/api/saving-goals/${goal.id}');
      appState.notifyDataChanged();
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err is ApiError ? err.detail : 'Silinemedi.')),
        );
      }
    }
  }

  Future<void> _openGoalDetailSheet(SavingGoal goal) async {
    final appState = context.read<AppState>();
    SavingGoalProgress? progress;
    String? loadErr;
    bool busy = true;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: context.ledger.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) {
          if (busy && progress == null && loadErr == null) {
            unawaited(() async {
              try {
                final p = await appState.api.get<SavingGoalProgress>(
                  '/api/saving-goals/${goal.id}/progress',
                  (json) => SavingGoalProgress.fromJson(Map<String, dynamic>.from(json as Map)),
                );
                if (sheetCtx.mounted) {
                  setModalState(() {
                    progress = p;
                    busy = false;
                  });
                }
              } catch (err) {
                if (sheetCtx.mounted) {
                  setModalState(() {
                    loadErr = err is ApiError ? err.detail : 'İlerleme alınamadı.';
                    busy = false;
                  });
                }
              }
            }());
          }
          final palette = context.ledger;
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Eyebrow('Hedef ilerlemesi & Koç taktikleri'),
                  const SizedBox(height: 4),
                  Text(goal.title, style: context.displayStyle(size: 22)),
                  const SizedBox(height: 12),
                  if (busy)
                    const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
                  else if (loadErr != null)
                    ErrorBanner(message: loadErr!)
                  else if (progress != null) ...[
                    Row(
                      children: [
                        Expanded(
                          child: _GoalStatTile(
                            label: goal.goalType == 'accumulation' ? 'Biriken' : 'Tasarruf edilen',
                            value: formatKurus(amountToKurus(progress!.savedAmount)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _GoalStatTile(
                            label: 'Kalan hedef',
                            value: formatKurus(amountToKurus(progress!.remainingAmount)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (progress!.tactics.isNotEmpty) ...[
                      const Eyebrow('Koç taktikleri'),
                      const SizedBox(height: 8),
                      for (final tactic in progress!.tactics)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.check_circle_outline_rounded, size: 17, color: palette.primary),
                              const SizedBox(width: 8),
                              Expanded(child: Text(tactic, style: Theme.of(context).textTheme.bodySmall)),
                            ],
                          ),
                        ),
                    ],
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonalIcon(
                        onPressed: () {
                          Navigator.of(sheetCtx).pop();
                          appState.openChatWithPrompt(
                            PendingChatHandoff(
                              message:
                                  '"${goal.title}" hedefim için gerçekçi, adım adım haftalık plan önerir misin?',
                              source: 'hedef',
                              title: goal.title,
                            ),
                          );
                        },
                        icon: const Icon(Icons.forum_outlined, size: 17),
                        label: const Text('Koçtan plan iste'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _createEnvelope() async {
    final name = _newEnvelopeNameCtrl.text.trim();
    final norm = normalizeAmountInput(_newEnvelopeBudgetCtrl.text);
    if (name.length < 2) {
      setState(() => _error = 'Zarf adını en az 2 karakter yazar mısın?');
      return;
    }
    if (!isValidPositiveAmount(norm)) {
      setState(() => _error = "Yeni zarf limitini 2500,00 biçiminde ve 0'dan büyük girer misin?");
      return;
    }
    setState(() {
      _creatingEnvelope = true;
      _error = null;
    });

    final appState = context.read<AppState>();
    try {
      await appState.api.post<Category>(
        '/api/categories/envelopes',
        (json) => Category.fromJson(Map<String, dynamic>.from(json as Map)),
        body: <String, dynamic>{'name': name, 'budget_monthly': norm},
      );
      if (!mounted) return;
      _newEnvelopeNameCtrl.clear();
      _newEnvelopeBudgetCtrl.clear();
      setState(() => _creatingEnvelope = false);
      appState.notifyDataChanged();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Zarf oluşturuldu!')),
      );
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err is ApiError ? err.detail : 'Zarf eklenemedi.';
        _creatingEnvelope = false;
      });
    }
  }

  Future<void> _saveEnvelopeBudget(BudgetEnvelope env) async {
    final text = _envelopeBudgetCtrls[env.slug]?.text ?? '';
    final norm = normalizeAmountInput(text);
    if (!isValidPositiveAmount(norm)) {
      setState(() => _error = 'Zarf limitini geçerli bir tutar olarak girer misin?');
      return;
    }
    final appState = context.read<AppState>();
    try {
      await appState.api.patch<Category>(
        '/api/categories/envelopes/${env.slug}',
        (json) => Category.fromJson(Map<String, dynamic>.from(json as Map)),
        body: <String, dynamic>{'budget_monthly': norm},
      );
      appState.notifyDataChanged();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${env.label} limiti güncellendi.')),
        );
      }
    } catch (err) {
      if (mounted) {
        setState(() => _error = err is ApiError ? err.detail : 'Zarf güncellenemedi.');
      }
    }
  }

  Future<void> _deleteEnvelope(BudgetEnvelope env) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Zarfı sil?'),
        content: Text('${env.label} silinsin mi? Mevcut gelir/gider kayıtların silinmez.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final appState = context.read<AppState>();
    try {
      await appState.api.delete('/api/categories/envelopes/${env.slug}');
      appState.notifyDataChanged();
    } catch (err) {
      if (mounted) {
        setState(() => _error = err is ApiError ? err.detail : 'Zarf silinemedi.');
      }
    }
  }

  double _goalProgressPercent(SavingGoal g) {
    final target = g.goalType == 'accumulation'
        ? amountToKurus(g.targetAmount ?? '0')
        : amountToKurus(g.targetSavingAmount);
    if (target <= 0) return 0;
    final current = amountToKurus(g.currentAmount);
    return ((current / target) * 100).clamp(0.0, 100.0);
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final isKid = appState.isKidMode;
    final palette = context.ledger;

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          if (_error != null) ...[
            ErrorBanner(message: _error!, onDismiss: () => setState(() => _error = null)),
            const SizedBox(height: 12),
          ],
          if (!isKid) ...[
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'goals', label: Text('Hedefler'), icon: Icon(Icons.track_changes_rounded)),
                ButtonSegment(value: 'envelopes', label: Text('Zarflar'), icon: Icon(Icons.mail_outline_rounded)),
              ],
              selected: {_surface},
              onSelectionChanged: (sel) => setState(() => _surface = sel.first),
            ),
            const SizedBox(height: 14),
          ],
          if (_surface == 'envelopes' && !isKid)
            _buildEnvelopesSurface(context, palette)
          else
            _buildGoalsSurface(context, palette, isKid, appState),
        ],
      ),
    );
  }

  Widget _buildGoalsSurface(
    BuildContext context,
    LedgerPalette palette,
    bool isKid,
    AppState appState,
  ) {
    final templates = isKid ? _kidGoalTemplates : _adultGoalTemplates;
    final expenseCats = sortCategories(categoriesForType(_categories, 'expense'));

    return Column(
      children: [
        LedgerSheet(
          showBinderHoles: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Eyebrow(isKid ? 'Kumbara hedefi ekle' : 'Yeni hedef'),
              const SizedBox(height: 4),
              Text(isKid ? 'Neye para biriktiriyorsun?' : 'Hedef oluştur', style: context.displayStyle(size: 20)),
              const SizedBox(height: 10),
              if (!isKid) ...[
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'accumulation', label: Text('Birikim')),
                    ButtonSegment(value: 'expense_reduction', label: Text('Gider azaltma')),
                  ],
                  selected: {_goalMode},
                  onSelectionChanged: (sel) => setState(() => _goalMode = sel.first),
                ),
                const SizedBox(height: 12),
              ],
              if (_goalMode == 'accumulation') ...[
                Text(
                  'Hızlı şablonlar:',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tpl in templates)
                      ActionChip(
                        label: Text(tpl.label),
                        onPressed: () {
                          _titleCtrl.text = tpl.title;
                          _targetAmountCtrl.text = tpl.amount;
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(labelText: 'Hedef adı', hintText: 'Örn. Acil durum fonu'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _targetAmountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Hedef tutar (₺) *', hintText: '5000'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _currentAmountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Başlangıç (₺)', hintText: '0'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _targetDate,
                            firstDate: istanbulNow().add(const Duration(days: 1)),
                            lastDate: istanbulNow().add(const Duration(days: 3650)),
                          );
                          if (picked != null && mounted) setState(() => _targetDate = picked);
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: InputDecorator(
                          decoration: const InputDecoration(labelText: 'Hedef tarihi *'),
                          child: Text(
                            formatDateFromDateTimeTR(_targetDate),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _monthlyContribCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Aylık katkı (isteğe bağlı)'),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                if (expenseCats.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: expenseCats.any((c) => c.id == _selectedCategoryId)
                        ? _selectedCategoryId
                        : expenseCats.first.id,
                    decoration: const InputDecoration(labelText: 'Kategori *'),
                    items: expenseCats.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))).toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedCategoryId = v);
                    },
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _titleCtrl,
                        decoration: const InputDecoration(labelText: 'Hedef başlığı (isteğe bağlı)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 130,
                      child: TextField(
                        controller: _reductionPctCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Azaltma %'),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _creatingGoal ? null : _createGoal,
                  icon: _creatingGoal
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.add_rounded, size: 18),
                  label: Text(_creatingGoal ? 'Ekleniyor...' : 'Hedef oluştur'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (_loading && _goals.isEmpty)
          const Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())
        else if (_goals.isEmpty)
          LedgerSheet(
            child: Text(
              'Henüz hedefin yok. Yukarıdan hazır bir şablon seçerek başlayabilirsin.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
            ),
          )
        else
          for (final goal in _goals) ...[
            Builder(
              builder: (context) {
                final pct = _goalProgressPercent(goal);
                final targetKurus = goal.goalType == 'accumulation'
                    ? amountToKurus(goal.targetAmount ?? '0')
                    : amountToKurus(goal.targetSavingAmount);
                final currentKurus = amountToKurus(goal.currentAmount);

                return LedgerSheet(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          StampLabel(
                            text: goal.goalType == 'accumulation' ? 'Birikim' : 'Tasarruf',
                            color: goal.goalType == 'accumulation' ? palette.primary : palette.onAccent,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              goal.status == 'completed'
                                  ? 'Tamamlandı'
                                  : (goal.status == 'paused' ? 'Duraklatıldı' : 'Aktif'),
                              textAlign: TextAlign.right,
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(goal.title, style: context.displayStyle(size: 19)),
                      const SizedBox(height: 4),
                      Text(
                        '${goal.categoryName} · Bitiş: ${formatDateTR(goal.endDate)}',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${formatKurus(currentKurus)} / ${formatKurus(targetKurus)}',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          Text('%${pct.round()}', style: context.displayStyle(size: 16, color: palette.primary)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: (pct / 100).clamp(0.0, 1.0),
                          minHeight: 8,
                          backgroundColor: palette.muted.withValues(alpha: 0.45),
                          valueColor: AlwaysStoppedAnimation<Color>(palette.primary),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (goal.goalType == 'accumulation' && goal.status == 'active')
                            FilledButton.tonalIcon(
                              onPressed: () => _contributeToGoal(goal),
                              icon: const Icon(Icons.savings_outlined, size: 16),
                              label: const Text('Katkı ekle'),
                            ),
                          OutlinedButton.icon(
                            onPressed: () => _openGoalDetailSheet(goal),
                            icon: const Icon(Icons.insights_rounded, size: 16),
                            label: const Text('Detay / Taktik'),
                          ),
                          OutlinedButton(
                            onPressed: () => appState.openChatWithPrompt(
                              PendingChatHandoff(
                                message: '"${goal.title}" hedefime daha hızlı nasıl ulaşabilirim?',
                                source: 'hedef',
                                title: goal.title,
                              ),
                            ),
                            child: const Text('Koçtan plan iste'),
                          ),
                          if (goal.status == 'active')
                            TextButton(
                              onPressed: () => _updateGoalStatus(goal, 'paused'),
                              child: const Text('Duraklat'),
                            )
                          else if (goal.status == 'paused')
                            TextButton(
                              onPressed: () => _updateGoalStatus(goal, 'active'),
                              child: const Text('Devam et'),
                            ),
                          if (goal.status != 'completed')
                            TextButton(
                              onPressed: () => _updateGoalStatus(goal, 'completed'),
                              child: const Text('Tamamla'),
                            ),
                          IconButton(
                            tooltip: 'Sil',
                            onPressed: () => _deleteGoal(goal),
                            icon: const Icon(Icons.delete_outline_rounded, size: 18),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }

  Widget _buildEnvelopesSurface(BuildContext context, LedgerPalette palette) {
    final activeEnvelopes = (_summary?.envelopes ?? const <BudgetEnvelope>[])
        .where((e) => amountToKurus(e.budget) > 0)
        .toList();

    return Column(
      children: [
        LedgerSheet(
          showBinderHoles: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('Zarf ekle'),
              const SizedBox(height: 4),
              Text('Yeni kategori zarfı oluştur', style: context.displayStyle(size: 20)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final name in _envelopeSuggestions)
                    ActionChip(
                      label: Text(name),
                      onPressed: () => _newEnvelopeNameCtrl.text = name,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _newEnvelopeNameCtrl,
                decoration: const InputDecoration(labelText: 'Zarf adı *', hintText: 'Örn. Market, Fatura'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _newEnvelopeBudgetCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Aylık limit (₺) *', hintText: '2500,00'),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _creatingEnvelope ? null : _createEnvelope,
                  icon: _creatingEnvelope
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.mail_outline_rounded, size: 18),
                  label: Text(_creatingEnvelope ? 'Ekleniyor...' : 'Zarf ekle'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (activeEnvelopes.isEmpty)
          LedgerSheet(
            child: Text(
              'Henüz aktif zarfın yok. Yukarıdan limit tanımlayarak harcamalarını zarflara ayırabilirsin.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
            ),
          )
        else
          for (final env in activeEnvelopes) ...[
            Builder(
              builder: (context) {
                final budget = amountToKurus(env.budget);
                final spent = amountToKurus(env.spent);
                final pct = budget > 0 ? (spent / budget).clamp(0.0, 1.0) : 0.0;
                final statusColor = env.isSavingsGoal
                    ? palette.primary
                    : env.status == 'over'
                        ? palette.destructive
                        : env.status == 'watch'
                            ? palette.accent
                            : palette.primary;
                final ctrl = _envelopeBudgetCtrls.putIfAbsent(
                  env.slug,
                  () => TextEditingController(text: amountInput(env.budget)),
                );

                return CashEnvelope(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(env.label, style: context.displayStyle(size: 18))),
                          StampLabel(
                            text: env.isSavingsGoal
                                ? 'Birikim'
                                : (env.status == 'over'
                                    ? 'Aşıldı'
                                    : (env.status == 'watch' ? 'Dikkat' : 'Rahat')),
                            color: statusColor == palette.accent ? palette.onAccent : statusColor,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Harcanan: ${formatKurus(spent)} / Limit: ${formatKurus(budget)} · Kalan: ${formatKurus(amountToKurus(env.remaining))}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: pct,
                          minHeight: 8,
                          backgroundColor: palette.muted.withValues(alpha: 0.45),
                          valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: ctrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Aylık limit (₺)',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.tonal(
                            onPressed: () => _saveEnvelopeBudget(env),
                            child: const Text('Güncelle'),
                          ),
                          IconButton(
                            tooltip: 'Sil',
                            onPressed: () => _deleteEnvelope(env),
                            icon: const Icon(Icons.delete_outline_rounded, size: 19),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

class _GoalStatTile extends StatelessWidget {
  const _GoalStatTile({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border.withValues(alpha: 0.65)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground)),
          const SizedBox(height: 4),
          Text(value, style: context.displayStyle(size: 16)),
        ],
      ),
    );
  }
}
