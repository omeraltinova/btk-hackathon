import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_client.dart';
import '../../core/format/tl_format.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/ledger_charts.dart';
import '../../core/widgets/ledger_widgets.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';

/// Aile — `/family` counterpart (parent-only). Member list, child CRUD,
/// family overview stats, switch-to-child.
class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  List<FamilyMember>? _members;
  FamilyOverview? _overview;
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
      final members = await api.requestJson(
        '/api/family',
        useActiveProfile: false,
        fromJson: (j) => (j as List)
            .map((e) =>
                FamilyMember.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
      FamilyOverview? overview;
      try {
        overview = await api.requestJson(
          '/api/family/overview',
          useActiveProfile: false,
          fromJson: (j) =>
              FamilyOverview.fromJson(Map<String, dynamic>.from(j)),
        );
      } catch (_) {/* overview optional */}
      if (mounted) {
        setState(() {
          _members = members;
          _overview = overview;
        });
      }
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.detail);
    }
  }

  Future<void> _addChild() async {
    final name = TextEditingController();
    final birth = TextEditingController();
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const StampLabel('Çocuk Ekle'),
            const SizedBox(height: 12),
            TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'İsim')),
            const SizedBox(height: 10),
            TextField(
                controller: birth,
                decoration: const InputDecoration(
                    labelText: 'Doğum tarihi (YYYY-AA-GG)')),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () async {
                // ChildCreate: {name, birth_date} — the backend generates the
                // child's email itself and minors have no password.
                final birthDate = DateTime.tryParse(birth.text.trim());
                if (name.text.trim().length < 2 || birthDate == null) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(
                      content: Text(
                          'İsim (en az 2 harf) ve doğum tarihi '
                          '(YYYY-AA-GG) gerekli.'),
                    ),
                  );
                  return;
                }
                try {
                  await ctx.read<AppState>().api.requestJson<void>(
                    '/api/family/children',
                    method: 'POST',
                    useActiveProfile: false,
                    body: {
                      'name': name.text.trim(),
                      'birth_date':
                          '${birthDate.year}-'
                          '${birthDate.month.toString().padLeft(2, '0')}-'
                          '${birthDate.day.toString().padLeft(2, '0')}',
                    },
                    fromJson: (_) {},
                  );
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } on ApiError catch (e) {
                  if (!ctx.mounted) return;
                  ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(content: Text(e.detail)));
                }
              },
              child: const Text('Çocuk hesabı oluştur'),
            ),
          ],
        ),
      ),
    );
    if (created == true) _load();
  }

  Future<void> _deleteChild(FamilyMember m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Çocuğu kaldır'),
        content: Text('${m.name} ailesi hesabından silinsin mi?'),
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
          '/api/family/children/${m.id}',
          method: 'DELETE',
          useActiveProfile: false,
          fromJson: (_) {});
      _load();
    } on ApiError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.detail)));
    }
  }

  /// PATCH /api/family/children/{id} — name, birth date, finance level.
  Future<void> _editChild(FamilyMember m) async {
    final name = TextEditingController(text: m.name);
    final birth = TextEditingController(text: m.birthDate ?? '');
    var level = m.financeLevel;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const StampLabel('Çocuğu Düzenle'),
              const SizedBox(height: 12),
              TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'İsim')),
              const SizedBox(height: 10),
              TextField(
                  controller: birth,
                  decoration: const InputDecoration(
                      labelText: 'Doğum tarihi (YYYY-AA-GG)')),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: level,
                decoration:
                    const InputDecoration(labelText: 'Finans seviyesi'),
                items: const [
                  DropdownMenuItem(
                      value: 'child', child: Text('Çocuk')),
                  DropdownMenuItem(
                      value: 'beginner', child: Text('Başlangıç')),
                  DropdownMenuItem(
                      value: 'intermediate', child: Text('Orta')),
                  DropdownMenuItem(
                      value: 'advanced', child: Text('İleri')),
                ],
                onChanged: (v) =>
                    setSheetState(() => level = v ?? level),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () async {
                  final birthDate = birth.text.trim().isEmpty
                      ? null
                      : DateTime.tryParse(birth.text.trim());
                  if (name.text.trim().length < 2 ||
                      (birth.text.trim().isNotEmpty && birthDate == null)) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                        content: Text(
                            'İsim (en az 2 harf) gir; tarih varsa '
                            'YYYY-AA-GG biçiminde olmalı.'),
                      ),
                    );
                    return;
                  }
                  try {
                    await ctx.read<AppState>().api.requestJson<void>(
                      '/api/family/children/${m.id}',
                      method: 'PATCH',
                      useActiveProfile: false,
                      body: {
                        'name': name.text.trim(),
                        if (birthDate != null)
                          'birth_date':
                              '${birthDate.year}-'
                              '${birthDate.month.toString().padLeft(2, '0')}-'
                              '${birthDate.day.toString().padLeft(2, '0')}',
                        'finance_level': level,
                      },
                      fromJson: (_) {},
                    );
                    if (ctx.mounted) Navigator.pop(ctx, true);
                  } on ApiError catch (e) {
                    if (!ctx.mounted) return;
                    ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(content: Text(e.detail)));
                  }
                },
                child: const Text('Kaydet'),
              ),
            ],
          ),
        ),
      ),
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final state = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Aile')),
      floatingActionButton: FloatingActionButton(
        onPressed: _addChild,
        child: const Icon(Icons.person_add_alt),
      ),
      body: _members == null
          ? Center(
              child: _error != null
                  ? Text(_error!,
                      style: TextStyle(color: palette.destructive))
                  : const CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_overview != null) ...[
                    ReceiptTape(
                      child: Column(
                        children: [
                          const StampLabel('Aile Özeti'),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment:
                                MainAxisAlignment.spaceAround,
                            children: [
                              _ov('Gelir', _overview!.totalIncome,
                                  palette.primary),
                              _ov('Gider', _overview!.totalExpense,
                                  palette.destructive),
                              _ov('Net', _overview!.totalBalance,
                                  palette.foreground),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Aylık tekrarlar: '
                            '${formatAmount(_overview!.totalRecurringMonthly)}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: palette.mutedForeground,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  const LedgerSectionHeader(title: 'Üyeler'),
                  for (final m in _members!)
                    LedgerCard(
                      ledgerLines: false,
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(m.name,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15)),
                                    Text(
                                      '${m.email} · '
                                      '${m.ageStatus == 'minor' ? 'Küçük' : 'Yetişkin'}',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: palette.mutedForeground,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (state.session?.user.id != m.id) ...[
                                TextButton(
                                  onPressed: () =>
                                      state.switchToChild(m.id),
                                  child: const Text('Profile geç'),
                                ),
                                IconButton(
                                  icon: Icon(Icons.edit_outlined,
                                      size: 19,
                                      color: palette.mutedForeground),
                                  tooltip: 'Düzenle',
                                  onPressed: () => _editChild(m),
                                ),
                                IconButton(
                                  icon: Icon(Icons.delete_outline,
                                      size: 19,
                                      color: palette.destructive),
                                  onPressed: () => _deleteChild(m),
                                ),
                              ] else
                                const StampLabel('Sen', fontSize: 9),
                            ],
                          ),
                          ..._memberStats(m, palette),
                        ],
                      ),
                    ),
                ],
              ),
            ),
    );
  }

  Widget _ov(String label, String amount, Color color) => Column(
        children: [
          Text(label.toUpperCase(),
              style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8)),
          Text(formatAmount(amount),
              style: TextStyle(
                  fontFamily: 'Afacad',
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: color)),
        ],
      );

  List<Widget> _memberStats(FamilyMember m, AppPalette palette) {
    final finance = _overview?.members
        .where((f) => f.userId == m.id)
        .firstOrNull;
    if (finance == null) return const [];
    return [
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: Text(
              'Gider: ${formatAmount(finance.expense)} · '
              'Net: ${formatAmount(finance.balance)}',
              style: TextStyle(
                  fontSize: 12, color: palette.mutedForeground),
            ),
          ),
          Text(
            '${finance.transactionCount} işlem',
            style: TextStyle(
                fontSize: 11.5, color: palette.mutedForeground),
          ),
        ],
      ),
      if (finance.categoryBreakdown.isNotEmpty) ...[
        const SizedBox(height: 8),
        LedgerBarList(
          barHeight: 7,
          data: [
            for (final c in finance.categoryBreakdown.take(4))
              ChartDatum(
                label: c.categoryName,
                value: double.tryParse(c.amount) ?? 0,
                valueText:
                    '${formatAmount(c.amount)} · %${c.sharePercent}',
              ),
          ],
        ),
      ],
    ];
  }
}
