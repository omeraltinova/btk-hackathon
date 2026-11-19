import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format/datetime_tr.dart';
import '../../core/format/money.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../state/app_state.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';
import '../../widgets/charts/family_charts.dart';

class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  List<FamilyMember> _children = const [];
  FamilyOverview? _overview;
  bool _loading = true;
  String? _error;
  bool _showDetails = true;
  int _lastRevision = -1;

  // Create child form
  final _childNameCtrl = TextEditingController();
  DateTime _childBirthDate = DateTime(istanbulNow().year - 10, 1, 1);
  String _childLevel = 'child';
  bool _addingChild = false;

  @override
  void dispose() {
    _childNameCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = context.watch<AppState>();
    if (_lastRevision != appState.dataRevision) {
      _lastRevision = appState.dataRevision;
      unawaited(_loadAll());
    }
  }

  String _suggestedLevelForBirth(DateTime bd) {
    final age = calculateAgeFromIso(formatIsoDateOnly(bd));
    return (age != null && age < 18) ? 'child' : 'beginner';
  }

  Future<void> _loadAll() async {
    final appState = context.read<AppState>();
    if (!appState.isAuthenticated || appState.parentUser?.role != 'parent') {
      if (mounted) setState(() => _loading = false);
      return;
    }
    if (_children.isEmpty && _overview == null && mounted) {
      setState(() => _loading = true);
    }

    try {
      final results = await Future.wait<Object?>([
        appState.api.get<List<FamilyMember>>(
          '/api/family',
          (json) => (json as List)
              .map((e) => FamilyMember.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList(),
          useActiveProfile: false,
        ),
        appState.api.get<FamilyOverview>(
          '/api/family/overview',
          (json) => FamilyOverview.fromJson(Map<String, dynamic>.from(json as Map)),
          useActiveProfile: false,
        ),
      ]);
      if (!mounted) return;
      setState(() {
        _children = results[0] as List<FamilyMember>;
        _overview = results[1] as FamilyOverview;
        _loading = false;
        _error = null;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err is ApiError ? err.detail : 'Aile verileri yüklenemedi.';
        _loading = false;
      });
    }
  }

  Future<void> _addChild() async {
    final name = _childNameCtrl.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Çocuk adı en az 2 karakter olmalı.');
      return;
    }

    setState(() {
      _addingChild = true;
      _error = null;
    });
    final appState = context.read<AppState>();
    try {
      await appState.api.post<FamilyMember>(
        '/api/family/children',
        (json) => FamilyMember.fromJson(Map<String, dynamic>.from(json as Map)),
        body: <String, dynamic>{
          'name': name,
          'birth_date': formatIsoDateOnly(_childBirthDate),
          'finance_level': _childLevel,
        },
        useActiveProfile: false,
      );
      if (!mounted) return;
      _childNameCtrl.clear();
      setState(() => _addingChild = false);
      appState.notifyDataChanged();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$name aileye eklendi!')),
      );
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err is ApiError ? err.detail : 'Çocuk profili eklenemedi.';
        _addingChild = false;
      });
    }
  }

  Future<void> _openEditChildSheet(FamilyMember child) async {
    final appState = context.read<AppState>();
    final nameCtrl = TextEditingController(text: child.name);
    var birthDate = child.birthDate != null
        ? (DateTime.tryParse(child.birthDate!) ?? DateTime(istanbulNow().year - 10, 1, 1))
        : DateTime(istanbulNow().year - 10, 1, 1);
    var level = child.financeLevel;
    bool saving = false;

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
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.of(context).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Eyebrow('Profil düzenle'),
                const SizedBox(height: 4),
                Text(child.name, style: context.displayStyle(size: 20)),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Ad *'),
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: birthDate,
                      firstDate: DateTime(1920),
                      lastDate: istanbulNow(),
                    );
                    if (picked != null) {
                      setModalState(() {
                        birthDate = picked;
                        level = _suggestedLevelForBirth(picked);
                      });
                    }
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: 'Doğum tarihi'),
                    child: Text(formatDateFromDateTimeTR(birthDate)),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: level,
                  decoration: const InputDecoration(labelText: 'Finans seviyesi'),
                  items: const [
                    DropdownMenuItem(value: 'child', child: Text('Çocuk (Lite)')),
                    DropdownMenuItem(value: 'beginner', child: Text('Başlangıç')),
                    DropdownMenuItem(value: 'intermediate', child: Text('Orta')),
                    DropdownMenuItem(value: 'advanced', child: Text('İleri')),
                  ],
                  onChanged: (v) {
                    if (v != null) setModalState(() => level = v);
                  },
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: saving
                        ? null
                        : () async {
                            if (nameCtrl.text.trim().length < 2) return;
                            setModalState(() => saving = true);
                            try {
                              await appState.api.patch<FamilyMember>(
                                '/api/family/children/${child.id}',
                                (json) => FamilyMember.fromJson(Map<String, dynamic>.from(json as Map)),
                                body: <String, dynamic>{
                                  'name': nameCtrl.text.trim(),
                                  'birth_date': formatIsoDateOnly(birthDate),
                                  'finance_level': level,
                                },
                                useActiveProfile: false,
                              );
                              appState.notifyDataChanged();
                              if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                            } catch (_) {
                              setModalState(() => saving = false);
                            }
                          },
                    child: Text(saving ? 'Kaydediliyor...' : 'Değişiklikleri kaydet'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    nameCtrl.dispose();
  }

  Future<void> _removeChild(FamilyMember child) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Aileden kaldır?'),
        content: Text('${child.name} profili kaldırılsın mı?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Kaldır')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final appState = context.read<AppState>();
    try {
      await appState.api.delete('/api/family/children/${child.id}', useActiveProfile: false);
      appState.notifyDataChanged();
    } catch (err) {
      if (mounted) {
        setState(() => _error = err is ApiError ? err.detail : 'Profil kaldırılamadı.');
      }
    }
  }

  Future<void> _switchToChild(FamilyMember child) async {
    final appState = context.read<AppState>();
    try {
      final tokenResp = await appState.api.post<TokenResponse>(
        '/api/family/switch/${child.id}',
        (json) => TokenResponse.fromJson(Map<String, dynamic>.from(json as Map)),
        useActiveProfile: false,
      );
      await appState.switchToChildProfile(tokenResp);
      if (mounted) {
        appState.navigateTo(AppRoute.dashboard);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${child.name} profiline geçildi.')),
        );
      }
    } catch (err) {
      if (mounted) {
        setState(() => _error = err is ApiError ? err.detail : 'Profile geçilemedi.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final palette = context.ledger;

    if (appState.parentUser?.role != 'parent') {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: LedgerSheet(
            child: Text(
              'Aile yönetimi yalnızca ebeveyn hesapları için açıktır.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ),
      );
    }

    final ov = _overview;
    final members = ov?.members ?? const <FamilyMemberFinance>[];

    FamilyMemberFinance? topIncome;
    FamilyMemberFinance? topExpense;
    FamilyMemberFinance? topSaver;
    if (members.isNotEmpty) {
      topIncome = members.reduce((a, b) => amountToKurus(a.income) >= amountToKurus(b.income) ? a : b);
      topExpense = members.reduce((a, b) => amountToKurus(a.expense) >= amountToKurus(b.expense) ? a : b);
      topSaver = members.reduce((a, b) => amountToKurus(a.balance) >= amountToKurus(b.balance) ? a : b);
    }

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          if (_error != null) ...[
            ErrorBanner(message: _error!, onDismiss: () => setState(() => _error = null)),
            const SizedBox(height: 12),
          ],
          if (appState.isSwitchedChild) ...[
            LedgerSheet(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Şu an ${appState.activeUser?.name} profilini görüntülüyorsun.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  FilledButton(
                    onPressed: () => appState.returnToParentProfile(),
                    child: const Text('Ebeveyne dön'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (ov != null) ...[
            LedgerSheet(
              showBinderHoles: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Eyebrow('Aile ortak görünümü'),
                  const SizedBox(height: 4),
                  Text('Hane özeti', style: context.displayStyle(size: 22)),
                  const SizedBox(height: 12),
                  GridView.count(
                    crossAxisCount: MediaQuery.sizeOf(context).width >= 680 ? 4 : 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    childAspectRatio: 1.55,
                    children: [
                      _FamilyMetricTile(
                        label: 'Aile geliri',
                        value: formatKurus(amountToKurus(ov.totalIncome)),
                        color: palette.primary,
                      ),
                      _FamilyMetricTile(
                        label: 'Aile gideri',
                        value: formatKurus(amountToKurus(ov.totalExpense)),
                      ),
                      _FamilyMetricTile(
                        label: 'Aile neti',
                        value: formatKurus(amountToKurus(ov.totalBalance)),
                        color: amountToKurus(ov.totalBalance) >= 0 ? palette.primary : palette.destructive,
                      ),
                      _FamilyMetricTile(
                        label: 'Aylık tekrar',
                        value: formatKurus(amountToKurus(ov.totalRecurringMonthly)),
                      ),
                    ],
                  ),
                  if (topIncome != null && topExpense != null && topSaver != null) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        StampLabel(text: 'En yüksek gelir: ${topIncome.name}'),
                        StampLabel(text: 'En yüksek gider: ${topExpense.name}', color: palette.onAccent),
                        StampLabel(text: 'En çok biriktiren: ${topSaver.name}'),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Switch.adaptive(
                        value: _showDetails,
                        onChanged: (v) => setState(() => _showDetails = v),
                      ),
                      Text(
                        'Kişi detayları ve grafikleri göster',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_showDetails && members.isNotEmpty) ...[
              FamilyBarComparison(members: members),
              const SizedBox(height: 14),
              FamilyExpensePie(members: members),
              const SizedBox(height: 14),
              for (final m in members) ...[
                LedgerSheet(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(m.name, style: context.displayStyle(size: 18))),
                          StampLabel(text: m.role == 'parent' ? 'Ebeveyn' : 'Çocuk'),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Gelir: ${formatKurus(amountToKurus(m.income))} · Gider: ${formatKurus(amountToKurus(m.expense))} · Net: ${formatKurus(amountToKurus(m.balance))}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      if (m.categoryBreakdown.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final cat in m.categoryBreakdown.take(4))
                              Chip(
                                label: Text(
                                  '${cat.categoryName}: ${formatKurus(amountToKurus(cat.amount))}',
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ],
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow('Çocuk profilleri'),
                const SizedBox(height: 4),
                Text('Yeni çocuk ekle', style: context.displayStyle(size: 20)),
                const SizedBox(height: 10),
                TextField(
                  controller: _childNameCtrl,
                  decoration: const InputDecoration(labelText: 'Ad soyad *', hintText: 'Örn. Can Yılmaz'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _childBirthDate,
                            firstDate: DateTime(1920),
                            lastDate: istanbulNow(),
                          );
                          if (picked != null && mounted) {
                            setState(() {
                              _childBirthDate = picked;
                              _childLevel = _suggestedLevelForBirth(picked);
                            });
                          }
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: InputDecorator(
                          decoration: const InputDecoration(labelText: 'Doğum tarihi *'),
                          child: Text(formatDateFromDateTimeTR(_childBirthDate)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey('add-child-$_childLevel'),
                        initialValue: _childLevel,
                        decoration: const InputDecoration(labelText: 'Seviye'),
                        items: const [
                          DropdownMenuItem(value: 'child', child: Text('Çocuk (Lite)')),
                          DropdownMenuItem(value: 'beginner', child: Text('Başlangıç')),
                          DropdownMenuItem(value: 'intermediate', child: Text('Orta')),
                          DropdownMenuItem(value: 'advanced', child: Text('İleri')),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _childLevel = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _addingChild ? null : _addChild,
                    icon: _addingChild
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.person_add_alt_1_rounded, size: 18),
                    label: Text(_addingChild ? 'Ekleniyor...' : 'Çocuk profili ekle'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_loading && _children.isEmpty)
            const Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())
          else
            for (final child in _children) ...[
              LedgerSheet(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(child.name, style: context.displayStyle(size: 18)),
                              Text(
                                '${child.age != null ? '${child.age} yaş · ' : ''}${child.ageStatus == 'minor' ? 'Çocuk Lite Mod' : 'Klasik Arayüz'}',
                                style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Düzenle',
                          onPressed: () => _openEditChildSheet(child),
                          icon: const Icon(Icons.edit_outlined, size: 19),
                        ),
                        IconButton(
                          tooltip: 'Kaldır',
                          onPressed: () => _removeChild(child),
                          icon: const Icon(Icons.delete_outline_rounded, size: 19),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonalIcon(
                        onPressed: () => _switchToChild(child),
                        icon: const Icon(Icons.switch_account_rounded, size: 18),
                        label: const Text('Bu profile geç'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _FamilyMetricTile extends StatelessWidget {
  const _FamilyMetricTile({
    required this.label,
    required this.value,
    this.color,
  });

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border.withValues(alpha: 0.65)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: context.displayStyle(size: 16, color: color)),
          ),
        ],
      ),
    );
  }
}
