import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/tr_format.dart';
import '../../core/theme/app_colors.dart';
import '../../data/api_client.dart';
import '../../data/models/domain.dart';
import '../../data/models/user.dart';
import '../../data/repositories/coach_repos.dart';
import '../../providers/data_providers.dart';
import '../../providers/providers.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';

/// Aile: member list, parent-only finance overview with per-member category
/// breakdown, child create/edit/delete, family switch.
class FamilyScreen extends ConsumerWidget {
  const FamilyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LedgerPalette p = context.palette;
    final SessionState? session = ref.watch(sessionProvider).valueOrNull;
    final AuthUser? baseUser = session?.baseUser;
    final bool isParent = baseUser?.role == 'parent';
    final bool isKid = ref.watch(kidModeProvider);

    if (!isParent) {
      return EmptyState(
        icon: Icons.family_restroom,
        title: 'Aile modu',
        message: 'Aile üyelerini yalnızca ebeveyn hesabı yönetebilir. '
            'Senin kendi verilerin yalnızca sana görünür.',
      );
    }

    return RefreshIndicator(
      color: p.primary,
      backgroundColor: p.card,
      onRefresh: () async => bumpDataVersion(ref),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (isKid)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                'Çocuk modu: verilerin yalnızca sana görünür 🌟',
                style: TextStyle(fontSize: 11.5, color: p.mutedForeground),
              ),
            ),
          _FamilyOverviewCard(),
          const SizedBox(height: 16),
          SectionHeader(title: 'Aile üyeleri'),
          _MemberList(isParent: isParent),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => _openChildDialog(context, ref),
            icon: const Icon(Icons.child_care_outlined),
            label: const Text('Çocuk hesabı ekle'),
          ),
          const SizedBox(height: 8),
          Text(
            'Davet sistemi yok: ebeveyn çocuk hesabını yaratır. Çocuk yalnızca '
            'kendi verisini görür (İK-4).',
            style: TextStyle(fontSize: 11, color: p.mutedForeground, height: 1.4),
          ),
        ],
      ),
    );
  }

  Future<void> _openChildDialog(BuildContext context, WidgetRef ref,
      {FamilyMemberFinance? existing}) async {
    final TextEditingController name = TextEditingController(text: existing?.name ?? '');
    final GlobalKey<FormState> form = GlobalKey<FormState>();
    String financeLevel = existing == null ? 'child' : 'child';
    DateTime? birthDate = existing?.birthDate == null
        ? DateTime(2013)
        : TrFormat.parseDateOnly(existing!.birthDate!);

    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => StatefulBuilder(
        builder: (BuildContext context, void Function(void Function()) setDialogState) =>
            AlertDialog(
          title: Text(existing == null ? 'Çocuk hesabı ekle' : 'Çocuk hesabını düzenle'),
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Ad'),
                  validator: (String? v) =>
                      (v == null || v.trim().length < 2) ? 'Adını yazabilir misin?' : null,
                ),
                const SizedBox(height: 12),
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () async {
                    final DateTime? picked = await showDatePicker(
                      context: context,
                      initialDate: birthDate ?? DateTime(2013),
                      firstDate: DateTime(2000),
                      lastDate: DateTime.now(),
                      locale: const Locale('tr', 'TR'),
                      helpText: 'Doğum tarihi',
                    );
                    if (picked != null) setDialogState(() => birthDate = picked);
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Doğum tarihi',
                      prefixIcon: Icon(Icons.cake_outlined, size: 20),
                    ),
                    child: Text(
                      birthDate == null ? 'Seç' : TrFormat.date(birthDate!),
                      style: TextStyle(
                        fontSize: 14,
                        color: birthDate == null ? context.palette.mutedForeground : null,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: financeLevel,
                  decoration: const InputDecoration(labelText: 'Finans seviyesi'),
                  items: const [
                    DropdownMenuItem(value: 'child', child: Text('Çocuk')),
                    DropdownMenuItem(value: 'beginner', child: Text('Başlangıç')),
                    DropdownMenuItem(value: 'intermediate', child: Text('Orta')),
                  ],
                  onChanged: (String? v) => setDialogState(() => financeLevel = v ?? 'child'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Vazgeç')),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.of(context).pop(true);
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
    if (saved != true) return;

    final FamilyRepository repo = ref.read(familyRepoProvider);
    try {
      final Map<String, dynamic> body = <String, dynamic>{
        'name': name.text.trim(),
        'birth_date': birthDate == null ? null : TrFormat.toIsoDateOnly(birthDate!),
        'finance_level': financeLevel,
      }..removeWhere((_, v) => v == null);
      if (existing == null) {
        await repo.createChild(body);
      } else {
        await repo.updateChild(existing.userId, body);
      }
      bumpDataVersion(ref);
      if (context.mounted) showToast(context, existing == null ? 'Çocuk hesabı eklendi' : 'Güncellendi');
    } on ApiException catch (e) {
      if (context.mounted) showToast(context, e.detail, error: true);
    }
  }
}

/// Parent-only family finance overview (v0.9).
class _FamilyOverviewCard extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LedgerPalette p = context.palette;
    return ref.watch(familyOverviewProvider).when(
          loading: () => const Center(child: Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(),
          )),
          error: (Object e, StackTrace st) => const SizedBox.shrink(),
          data: (FamilyOverview o) => HardShadowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(title: 'Aile finans özeti (bu ay)'),
                Row(
                  children: [
                    Expanded(
                      child: StatCard(
                        label: 'Toplam gelir',
                        value: TrFormat.money(o.totalIncome),
                        valueColor: p.income,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StatCard(
                        label: 'Toplam gider',
                        value: TrFormat.money(o.totalExpense),
                        valueColor: p.expense,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StatCard(
                        label: 'Aylık düzenli',
                        value: TrFormat.money(o.totalRecurringMonthly),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                for (final FamilyMemberFinance m in o.members)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 13,
                              backgroundColor: m.role == 'child'
                                  ? p.accent.withValues(alpha: 0.35)
                                  : p.primary.withValues(alpha: 0.16),
                              child: Text(
                                TrFormat.initials(m.name),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: m.role == 'child' ? p.onAccent : p.primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${m.name} (${m.role == 'child' ? 'Çocuk' : 'Ebeveyn'}'
                                '${m.age != null ? ', ${m.age}' : ''})',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: p.foreground,
                                ),
                              ),
                            ),
                            Text(
                              '${TrFormat.money(m.expense)} gider',
                              style: TextStyle(fontSize: 12, color: p.mutedForeground),
                            ),
                          ],
                        ),
                        if (m.categoryBreakdown.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.only(left: 34),
                            child: LedgerPieChart(
                              points: [
                                for (final FamilyMemberCategoryBreakdown b in m.categoryBreakdown.take(4))
                                  ChartPoint(b.categoryName, TrFormat.amountToKurus(b.amount)),
                              ],
                              maxSlices: 4,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
  }
}

final FutureProvider<FamilyOverview> familyOverviewProvider =
    FutureProvider<FamilyOverview>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.read(familyRepoProvider).overview();
});

class _MemberList extends ConsumerWidget {
  const _MemberList({required this.isParent});

  final bool isParent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LedgerPalette p = context.palette;
    final AsyncValue<List<FamilyMemberFinance>> members = ref.watch(familyMembersProvider);
    final SessionState? session = ref.watch(sessionProvider).valueOrNull;

    return members.when(
      loading: () => const Center(child: Padding(
        padding: EdgeInsets.all(24),
        child: CircularProgressIndicator(),
      )),
      error: (Object e, StackTrace st) => ErrorState(
        message: e is ApiException ? e.detail : 'Üyeler yüklenemedi.',
        onRetry: () => bumpDataVersion(ref),
      ),
      data: (List<FamilyMemberFinance> list) => Column(
        children: [
          for (final FamilyMemberFinance m in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: HardShadowCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: m.role == 'child'
                          ? p.accent.withValues(alpha: 0.35)
                          : p.primary.withValues(alpha: 0.16),
                      child: Text(
                        TrFormat.initials(m.name),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: m.role == 'child' ? p.onAccent : p.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.name,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: p.foreground,
                            ),
                          ),
                          Text(
                            '${m.role == 'child' ? 'Çocuk' : 'Ebeveyn'}'
                            '${m.age != null ? ' • ${m.age} yaş' : ''}'
                            '${m.isMinor ? ' • Çocuk modu' : ''}',
                            style: TextStyle(fontSize: 11.5, color: p.mutedForeground),
                          ),
                        ],
                      ),
                    ),
                    if (isParent && session?.activeProfileUser?.id != m.userId) ...[
                      if (m.role == 'child') ...[
                        // Switch to this child's profile
                        IconButton(
                          tooltip: 'Bu profile geç',
                          icon: Icon(Icons.swap_horiz, size: 20, color: p.primary),
                          onPressed: () async {
                            try {
                              await ref.read(sessionProvider.notifier).switchProfile(m.userId);
                              bumpDataVersion(ref);
                              if (context.mounted) {
                                showToast(context, '${m.name} profiline geçildi');
                              }
                            } on ApiException catch (e) {
                              if (context.mounted) showToast(context, e.detail, error: true);
                            }
                          },
                        ),
                        PopupMenuButton<String>(
                          icon: Icon(Icons.more_vert, size: 20, color: p.mutedForeground),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          onSelected: (String action) async {
                            if (action == 'edit') {
                              await _editChild(context, ref, m);
                            } else if (action == 'delete') {
                              await _deleteChild(context, ref, m);
                            }
                          },
                          itemBuilder: (BuildContext context) => const [
                            PopupMenuItem(value: 'edit', child: Text('Düzenle')),
                            PopupMenuItem(value: 'delete', child: Text('Sil')),
                          ],
                        ),
                      ] else if (session?.activeProfileUser == null)
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Text(
                            'Sen',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: p.primary,
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _editChild(BuildContext context, WidgetRef ref, FamilyMemberFinance m) async {
    // Reuse the family dialog through the screen-level helper.
    final TextEditingController name = TextEditingController(text: m.name);
    final GlobalKey<FormState> form = GlobalKey<FormState>();
    String financeLevel = 'child';
    DateTime birthDate = m.birthDate == null ? DateTime(2013) : TrFormat.parseDateOnly(m.birthDate!);

    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => StatefulBuilder(
        builder: (BuildContext context, void Function(void Function()) setDialogState) =>
            AlertDialog(
          title: Text('${m.name} hesabını düzenle'),
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Ad'),
                  validator: (String? v) =>
                      (v == null || v.trim().length < 2) ? 'Adını yazabilir misin?' : null,
                ),
                const SizedBox(height: 12),
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () async {
                    final DateTime? picked = await showDatePicker(
                      context: context,
                      initialDate: birthDate,
                      firstDate: DateTime(2000),
                      lastDate: DateTime.now(),
                      locale: const Locale('tr', 'TR'),
                      helpText: 'Doğum tarihi',
                    );
                    if (picked != null) setDialogState(() => birthDate = picked);
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Doğum tarihi',
                      prefixIcon: Icon(Icons.cake_outlined, size: 20),
                    ),
                    child: Text(TrFormat.date(birthDate)),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: financeLevel,
                  decoration: const InputDecoration(labelText: 'Finans seviyesi'),
                  items: const [
                    DropdownMenuItem(value: 'child', child: Text('Çocuk')),
                    DropdownMenuItem(value: 'beginner', child: Text('Başlangıç')),
                    DropdownMenuItem(value: 'intermediate', child: Text('Orta')),
                  ],
                  onChanged: (String? v) => setDialogState(() => financeLevel = v ?? 'child'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Vazgeç')),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.of(context).pop(true);
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
    if (saved != true) return;
    try {
      await ref.read(familyRepoProvider).updateChild(m.userId, {
        'name': name.text.trim(),
        'birth_date': TrFormat.toIsoDateOnly(birthDate),
        'finance_level': financeLevel,
      });
      bumpDataVersion(ref);
      if (context.mounted) showToast(context, 'Güncellendi');
    } on ApiException catch (e) {
      if (context.mounted) showToast(context, e.detail, error: true);
    }
  }

  Future<void> _deleteChild(BuildContext context, WidgetRef ref, FamilyMemberFinance m) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Çocuk hesabını sil'),
        content: Text(
          '${m.name} hesabı ve tüm verileri kalıcı olarak silinecek. Devam edelim mi?',
        ),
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
      await ref.read(familyRepoProvider).deleteChild(m.userId);
      bumpDataVersion(ref);
      if (context.mounted) showToast(context, 'Hesap silindi');
    } on ApiException catch (e) {
      if (context.mounted) showToast(context, e.detail, error: true);
    }
  }
}

final FutureProvider<List<FamilyMemberFinance>> familyMembersProvider =
    FutureProvider<List<FamilyMemberFinance>>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.read(familyRepoProvider).members();
});
