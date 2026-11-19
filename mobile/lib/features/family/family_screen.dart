import 'dart:math' as math;

import 'package:cuzdan_kocu/core/network/api_error.dart';
import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/widgets/app_toast.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/features/family/widgets/child_profile_sheet.dart';
import 'package:cuzdan_kocu/models/family_models.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:cuzdan_kocu/state/family_controller.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

int? _calculateAge(String birthDateIso) {
  final parsed = DateTime.tryParse(birthDateIso);
  if (parsed == null) return null;
  final today = istanbulNow();
  var age = today.year - parsed.year;
  final hadBirthday =
      today.month > parsed.month ||
      (today.month == parsed.month && today.day >= parsed.day);
  if (!hadBirthday) age -= 1;
  return math.max(age, 0);
}

String _suggestedFinanceLevel(String birthDateIso) {
  final age = _calculateAge(birthDateIso);
  return age != null && age < 18 ? 'child' : 'beginner';
}

String _latestTransactionText(FamilyMemberFinance member) {
  if (member.latestTransactionAt == null ||
      member.latestTransactionAt!.isEmpty) {
    return 'Bu ay hareket yok';
  }
  final merchant = member.latestTransactionMerchant ?? 'Son işlem';
  String amountStr = '';
  if (member.latestTransactionAmount != null &&
      member.latestTransactionType != null) {
    final sign = member.latestTransactionType == 'expense' ? -1 : 1;
    amountStr =
        ' / ${formatKurus(amountToKurus(member.latestTransactionAmount) * sign)}';
  }
  return '${formatDateTR(member.latestTransactionAt!)} / $merchant$amountStr';
}

FamilyMemberFinance? _topMember(
  List<FamilyMemberFinance> members,
  int Function(FamilyMemberFinance) metric,
) {
  if (members.isEmpty) return null;
  final sorted = List<FamilyMemberFinance>.of(members)
    ..sort((a, b) => metric(b).compareTo(metric(a)));
  final first = sorted.first;
  return metric(first) > 0 ? first : null;
}

class _FamilyHighlightData {
  const _FamilyHighlightData({
    required this.label,
    required this.name,
    required this.detail,
  });

  final String label;
  final String name;
  final String detail;
}

/// Family Mode screen (`/family`) matching `FamilyClient.tsx`.
class FamilyScreen extends ConsumerStatefulWidget {
  const FamilyScreen({super.key});

  @override
  ConsumerState<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends ConsumerState<FamilyScreen> {
  final _childNameCtrl = TextEditingController();
  String _childBirthDate = '2014-09-05';
  String _childFinanceLevel = 'child';
  bool _showMemberDetails = false;
  String? _localError;

  @override
  void dispose() {
    _childNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickNewChildBirthDate() async {
    final parsed = DateTime.tryParse(_childBirthDate) ?? DateTime(2014, 9, 5);
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: parsed.isAfter(now) ? now : parsed,
      firstDate: DateTime(1920, 1, 1),
      lastDate: now,
      locale: const Locale('tr', 'TR'),
    );
    if (picked != null && mounted) {
      final iso = formatIsoDateOnly(picked);
      setState(() {
        _childBirthDate = iso;
        _childFinanceLevel = _suggestedFinanceLevel(iso);
        _localError = null;
      });
    }
  }

  Future<void> _createChild() async {
    final name = _childNameCtrl.text.trim();
    if (name.isEmpty || _childBirthDate.isEmpty) {
      setState(() {
        _localError = 'Aile üyesinin adı ve doğum tarihi gerekli.';
      });
      return;
    }

    setState(() => _localError = null);
    try {
      await ref
          .read(familyProvider.notifier)
          .createChild(
            name: name,
            birthDate: _childBirthDate,
            financeLevel: _childFinanceLevel,
          );
      if (!mounted) return;
      _childNameCtrl.clear();
      setState(() {
        _childBirthDate = '2014-09-05';
        _childFinanceLevel = 'child';
      });
      showAppToast(context, 'Aile üyesi profili eklendi.');
    } on ApiError catch (err) {
      if (mounted) setState(() => _localError = err.detail);
    } catch (_) {
      if (mounted) {
        setState(() => _localError = 'Aile üyesi profili eklenemedi.');
      }
    }
  }

  Future<void> _switchToChild(FamilyMemberModel child) async {
    setState(() => _localError = null);
    try {
      await ref.read(familyProvider.notifier).switchToChild(child);
      if (!mounted) return;
      showAppToast(context, '${child.name} profiline geçildi.');
    } on ApiError catch (err) {
      if (mounted) setState(() => _localError = err.detail);
    } catch (_) {
      if (mounted) {
        setState(() => _localError = 'Çocuk profiline geçilemedi.');
      }
    }
  }

  Future<void> _returnToParent() async {
    await ref.read(authProvider.notifier).returnToParentProfile();
    if (!mounted) return;
    showAppToast(context, 'Ebeveyn profiline dönüldü.');
  }

  void _openEditChild(FamilyMemberModel child) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => ChildProfileSheet(child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final family = ref.watch(familyProvider);
    final c = context.colors;
    final isWide = MediaQuery.of(context).size.width >= 900;

    if (auth.sessionUser?.role == 'individual') {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: <Widget>[
          LedgerSheet(
            showBinderHoles: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const StampLabel(text: 'Aile modu'),
                const SizedBox(height: 14),
                Text(
                  'Bireysel hesap',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Aile modu ebeveyn ve çocuk hesapları için kullanılır. Bireysel hesabın kendi güvenli bütçe kapsamıyla çalışır.',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: c.mutedForeground, height: 1.5),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => context.go('/dashboard'),
                  icon: const Icon(LucideIcons.layoutDashboard, size: 16),
                  label: const Text('Panele dön'),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final error = _localError ?? family.error;
    final overview = family.overview;
    final activeChild = auth.activeChildProfile;
    final canManageChildren = auth.sessionUser?.role == 'parent';

    return RefreshIndicator(
      onRefresh: () => ref.read(familyProvider.notifier).load(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: <Widget>[
          // Hero + Data boundary receipt note
          if (isWide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(flex: 2, child: _buildHeroSheet(context)),
                const SizedBox(width: 14),
                Expanded(child: _buildBoundaryAside(context)),
              ],
            )
          else ...<Widget>[
            _buildHeroSheet(context),
            const SizedBox(height: 12),
            _buildBoundaryAside(context),
          ],

          if (error != null) ...<Widget>[
            const SizedBox(height: 16),
            ErrorCallout(message: error),
          ],

          // Parent-only Family Financial Overview
          if (overview != null) ...<Widget>[
            const SizedBox(height: 24),
            _buildOverviewSection(context, overview, isWide: isWide),
          ],

          const SizedBox(height: 24),

          // Add Child form + Profiles list
          if (isWide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (canManageChildren) ...<Widget>[
                  Expanded(
                    flex: 9,
                    child: _buildCreateChildCard(context, family),
                  ),
                  const SizedBox(width: 16),
                ],
                Expanded(
                  flex: 11,
                  child: _buildProfilesSection(
                    context,
                    family,
                    activeChildId: activeChild?.user.id,
                    isActingAsChild: auth.isActingAsChild,
                    canManageChildren: canManageChildren,
                  ),
                ),
              ],
            )
          else ...<Widget>[
            if (canManageChildren) ...<Widget>[
              _buildCreateChildCard(context, family),
              const SizedBox(height: 22),
            ],
            _buildProfilesSection(
              context,
              family,
              activeChildId: activeChild?.user.id,
              isActingAsChild: auth.isActingAsChild,
              canManageChildren: canManageChildren,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHeroSheet(BuildContext context) {
    final c = context.colors;
    return LedgerSheet(
      showBinderHoles: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const StampLabel(text: 'Aile modu'),
          const SizedBox(height: 14),
          Text(
            'Aynı evde farklı finans dili.',
            style: Theme.of(context).textTheme.displaySmall,
          ),
          const SizedBox(height: 10),
          Text(
            'Ebeveyn çocuk profillerini yönetir; çocuk moduna geçince panel ve sohbet o profilin güvenli veri kapsamıyla çalışır.',
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(color: c.foreground.withValues(alpha: 0.78)),
          ),
        ],
      ),
    );
  }

  Widget _buildBoundaryAside(BuildContext context) {
    final c = context.colors;
    return ReceiptTapeCard(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(LucideIcons.shieldCheck, size: 22, color: c.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Veri sınırı görünür',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  'Çocuk kendi kayıtlarını görür; ebeveyn aile toplamını yönetir.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: c.mutedForeground, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewSection(
    BuildContext context,
    FamilyOverviewModel overview, {
    required bool isWide,
  }) {
    final c = context.colors;
    final topIncome = _topMember(
      overview.members,
      (m) => amountToKurus(m.income),
    );
    final topExpense = _topMember(
      overview.members,
      (m) => amountToKurus(m.expense),
    );
    final topSaver = _topMember(
      overview.members,
      (m) => amountToKurus(m.balance),
    );

    final highlights = <_FamilyHighlightData>[
      _FamilyHighlightData(
        label: 'En yüksek gelir',
        name: topIncome?.name ?? 'Henüz veri yok',
        detail: topIncome != null
            ? '${formatKurus(amountToKurus(topIncome.income))} / en yüksek gelir'
            : 'Bu ay gelir kaydı yok.',
      ),
      _FamilyHighlightData(
        label: 'En yüksek gider',
        name: topExpense?.name ?? 'Henüz veri yok',
        detail: topExpense != null
            ? '${formatKurus(amountToKurus(topExpense.expense))} / en yüksek gider'
            : 'Bu ay gider kaydı yok.',
      ),
      _FamilyHighlightData(
        label: 'En çok biriktiren',
        name: topSaver?.name ?? 'Henüz veri yok',
        detail: topSaver != null
            ? '${formatKurus(amountToKurus(topSaver.balance))} / en çok biriktiren'
            : 'Bu ay pozitif net durum yok.',
      ),
    ];

    final kpis = <(String, String, String)>[
      ('Aile geliri', overview.totalIncome, 'Bu ay görünen toplam gelir'),
      ('Aile gideri', overview.totalExpense, 'Bu ay görünen toplam gider'),
      ('Net aile durumu', overview.totalBalance, 'Gelir eksi gider'),
      (
        'Aylık tekrar',
        overview.totalRecurringMonthly,
        'Aktif abonelik ve faturalar',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: 12,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: <Widget>[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'AİLE FİNANS ÖZETİ',
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(letterSpacing: 1.8, color: c.mutedForeground),
                ),
                const SizedBox(height: 4),
                Text(
                  'Ebeveyn görünümü',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                OutlinedButton(
                  onPressed: () =>
                      setState(() => _showMemberDetails = !_showMemberDetails),
                  child: Text(
                    _showMemberDetails
                        ? 'Kişi detayını gizle'
                        : 'Kişi detayını aç',
                  ),
                ),
                const StampLabel(text: 'Yalnızca ebeveyn'),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 4 KPI CashEnvelopeCards
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 900 ? 4 : 2;
            const gap = 10.0;
            final cardWidth = (constraints.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: kpis.map((item) {
                return SizedBox(
                  width: cardWidth,
                  child: CashEnvelopeCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          item.$1,
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: c.secondaryForeground.withValues(
                                  alpha: 0.82,
                                ),
                              ),
                        ),
                        const SizedBox(height: 10),
                        MoneyText(
                          formatKurus(amountToKurus(item.$2)),
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                              ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.$3,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: c.mutedForeground),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
        const SizedBox(height: 14),

        // 3 Family Highlights
        LayoutBuilder(
          builder: (context, constraints) {
            final horizontal = constraints.maxWidth >= 780;
            final cards = highlights.map((h) {
              return ReceiptTapeCard(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: c.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        LucideIcons.trophy,
                        size: 17,
                        color: c.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            h.label.toUpperCase(),
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  letterSpacing: 1.4,
                                  color: c.mutedForeground,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            h.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            h.detail,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: c.mutedForeground),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }).toList();

            if (horizontal) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: cards[0]),
                  const SizedBox(width: 10),
                  Expanded(child: cards[1]),
                  const SizedBox(width: 10),
                  Expanded(child: cards[2]),
                ],
              );
            }
            return Column(
              children: <Widget>[
                cards[0],
                const SizedBox(height: 10),
                cards[1],
                const SizedBox(height: 10),
                cards[2],
              ],
            );
          },
        ),
        const SizedBox(height: 14),

        // Per-member finance cards
        ...overview.members.map((member) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _MemberFinanceCard(
              member: member,
              showDetails: _showMemberDetails,
            ),
          );
        }),

        // Expanded Charts + Category Breakdown
        if (_showMemberDetails) ...<Widget>[
          const SizedBox(height: 8),
          if (isWide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  flex: 11,
                  child: _FamilyBarComparisonCard(members: overview.members),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 9,
                  child: _FamilyExpensePieCard(members: overview.members),
                ),
              ],
            )
          else ...<Widget>[
            _FamilyBarComparisonCard(members: overview.members),
            const SizedBox(height: 12),
            _FamilyExpensePieCard(members: overview.members),
          ],
          const SizedBox(height: 12),
          _MemberCategoryBreakdownCard(members: overview.members),
        ],
      ],
    );
  }

  Widget _buildCreateChildCard(BuildContext context, FamilyState family) {
    final c = context.colors;
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'ÇOCUK PROFİLİ',
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(letterSpacing: 1.8, color: c.mutedForeground),
          ),
          const SizedBox(height: 4),
          Text(
            'Yeni profil ekle',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 16),
          Text('Ad', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          TextField(
            controller: _childNameCtrl,
            enabled: !family.isSubmitting,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(hintText: 'Çocuğun adı'),
          ),
          const SizedBox(height: 12),
          Text('Doğum tarihi', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          InkWell(
            onTap: family.isSubmitting ? null : _pickNewChildBirthDate,
            borderRadius: BorderRadius.circular(18),
            child: InputDecorator(
              decoration: const InputDecoration(
                suffixIcon: Icon(LucideIcons.calendar, size: 18),
              ),
              child: Text(
                formatDateKeyTR(_childBirthDate),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text('Koç dili', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            initialValue: _childFinanceLevel,
            items: familyFinanceLevelLabels.entries
                .map(
                  (e) => DropdownMenuItem<String>(
                    value: e.key,
                    child: Text(e.value),
                  ),
                )
                .toList(),
            onChanged: family.isSubmitting
                ? null
                : (val) {
                    if (val != null) {
                      setState(() => _childFinanceLevel = val);
                    }
                  },
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: family.isSubmitting ? null : _createChild,
            icon: family.isSubmitting
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: c.primaryForeground,
                    ),
                  )
                : const Icon(LucideIcons.userPlus, size: 16),
            label: Text(
              family.isSubmitting ? 'Ekleniyor...' : 'Aile üyesi ekle',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfilesSection(
    BuildContext context,
    FamilyState family, {
    required String? activeChildId,
    required bool isActingAsChild,
    required bool canManageChildren,
  }) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'AİLE KAYITLARI',
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(letterSpacing: 1.8, color: c.mutedForeground),
                ),
                const SizedBox(height: 4),
                Text(
                  'Profiller',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ],
            ),
            Icon(LucideIcons.users, size: 24, color: c.primary),
          ],
        ),
        const SizedBox(height: 14),
        if (family.isLoading && family.members.isEmpty)
          ReceiptTapeCard(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: c.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Aile bilgileri yükleniyor...',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: c.mutedForeground),
                ),
              ],
            ),
          )
        else ...<Widget>[
          for (var i = 0; i < family.parents.length; i++) ...<Widget>[
            CashEnvelopeCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const StampLabel(text: 'Ebeveyn'),
                  const SizedBox(height: 10),
                  Text(
                    family.parents[i].name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Aile yöneticisi / ${formatMemberAgeText(family.parents[i].age, family.parents[i].ageStatus)}',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: c.mutedForeground),
                  ),
                  if (isActingAsChild && i == 0) ...<Widget>[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonal(
                        onPressed: _returnToParent,
                        child: const Text('Ebeveyne dön'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (family.children.isEmpty)
            ReceiptTapeCard(
              padding: const EdgeInsets.fromLTRB(18, 24, 18, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(LucideIcons.baby, size: 24, color: c.primary),
                  const SizedBox(height: 12),
                  Text(
                    'Henüz çocuk profili yok',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Bir çocuk profili eklediğinde panel ve sohbet için ayrı güvenli kapsam oluşur.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: c.mutedForeground, height: 1.5),
                  ),
                ],
              ),
            )
          else
            ...family.children.map((child) {
              final isActive = activeChildId == child.id;
              final isSwitching = family.switchingChildId == child.id;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ReceiptTapeCard(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  child.name,
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Aile çocuğu / ${formatMemberAgeText(child.age, child.ageStatus)} / ${familyFinanceLevelLabels[child.financeLevel] ?? child.financeLevel}',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: c.mutedForeground),
                                ),
                              ],
                            ),
                          ),
                          if (canManageChildren) ...<Widget>[
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                              ),
                              onPressed: isSwitching
                                  ? null
                                  : () => _openEditChild(child),
                              icon: const Icon(LucideIcons.pencil, size: 14),
                              label: const Text('Düzenle'),
                            ),
                          ],
                        ],
                      ),
                      if (isActive) ...<Widget>[
                        const SizedBox(height: 8),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: ActiveBadge(
                            text: 'Aktif profil',
                            icon: LucideIcons.baby,
                          ),
                        ),
                      ],
                      if (canManageChildren) ...<Widget>[
                        const SizedBox(height: 12),
                        isActive
                            ? FilledButton.tonal(
                                onPressed: null,
                                child: const Text('Bu profilde aktifsin'),
                              )
                            : FilledButton(
                                onPressed: isSwitching
                                    ? null
                                    : () => _switchToChild(child),
                                child: Text(
                                  isSwitching
                                      ? 'Geçiliyor...'
                                      : 'Bu profile geç',
                                ),
                              ),
                      ],
                    ],
                  ),
                ),
              );
            }),
        ],
      ],
    );
  }
}

class _MemberFinanceCard extends StatelessWidget {
  const _MemberFinanceCard({required this.member, required this.showDetails});

  final FamilyMemberFinance member;
  final bool showDetails;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final subtitleParts = <String>[
      if (member.age != null) '${member.age} yaş',
      if (member.ageStatus != null)
        familyAgeStatusLabels[member.ageStatus!] ?? member.ageStatus!,
      '${member.transactionCount} işlem',
    ];

    return ReceiptTapeCard(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    StampLabel(
                      text: member.role == 'parent' ? 'Ebeveyn' : 'Çocuk',
                    ),
                    const SizedBox(height: 8),
                    Text(
                      member.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitleParts.join(' / '),
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: c.mutedForeground),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    'NET',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      letterSpacing: 1.4,
                      color: c.mutedForeground,
                    ),
                  ),
                  const SizedBox(height: 2),
                  MoneyText(
                    formatKurus(amountToKurus(member.balance)),
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w900),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _MiniMetric(
                  label: 'Gelir',
                  value: formatKurus(amountToKurus(member.income)),
                ),
              ),
              Expanded(
                child: _MiniMetric(
                  label: 'Gider',
                  value: formatKurus(amountToKurus(member.expense)),
                ),
              ),
            ],
          ),
          if (showDetails) ...<Widget>[
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: _MiniMetric(
                    label: 'Gider payı',
                    value: formatPlainPercentTR(member.expenseSharePercent),
                  ),
                ),
                Expanded(
                  child: _MiniMetric(
                    label: 'Fiş işlemi',
                    value: '${member.receiptTransactionCount}',
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1, color: c.border),
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: _MiniMetric(
                    label: 'Aylık tekrar',
                    value: formatKurus(amountToKurus(member.recurringMonthly)),
                  ),
                ),
                Expanded(
                  child: _MiniMetric(
                    label: 'Aktif tekrar',
                    value: '${member.recurringCount}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: c.background.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.border.withValues(alpha: 0.7)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Son hareket',
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: c.mutedForeground),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _latestTransactionText(member),
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: c.mutedForeground),
        ),
        const SizedBox(height: 2),
        MoneyText(
          value,
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w900),
        ),
      ],
    );
  }
}

class _FamilyBarComparisonCard extends StatelessWidget {
  const _FamilyBarComparisonCard({required this.members});

  final List<FamilyMemberFinance> members;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (members.isEmpty) {
      return const _FamilyChartEmpty(
        title: 'Gelir/gider grafiği',
        detail: 'Bu ay grafik için kayıt yok.',
      );
    }

    var maxKurus = 100;
    for (final m in members) {
      maxKurus = math.max(maxKurus, amountToKurus(m.income).abs());
      maxKurus = math.max(maxKurus, amountToKurus(m.expense).abs());
    }
    final maxY = (maxKurus / 100.0) * 1.18;

    return LedgerCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Gelir/gider karşılaştırması',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Her profil için bu ayın hareketi.',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: c.mutedForeground),
                    ),
                  ],
                ),
              ),
              Icon(LucideIcons.chartBar, size: 20, color: c.primary),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 220,
            child: BarChart(
              BarChartData(
                maxY: maxY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: c.border.withValues(alpha: 0.5),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 32,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= members.length) {
                          return const SizedBox.shrink();
                        }
                        final firstName = members[idx].name.split(' ').first;
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            firstName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: c.mutedForeground),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => c.card,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final m = members[group.x];
                      final label = rodIndex == 0 ? 'Gelir' : 'Gider';
                      return BarTooltipItem(
                        '${m.name}\n$label: ${formatTryDouble(rod.toY)}',
                        Theme.of(context).textTheme.labelMedium!,
                      );
                    },
                  ),
                ),
                barGroups: List<BarChartGroupData>.generate(members.length, (
                  i,
                ) {
                  final m = members[i];
                  final inc = math.max(amountToKurus(m.income), 0) / 100.0;
                  final exp = math.max(amountToKurus(m.expense), 0) / 100.0;
                  return BarChartGroupData(
                    x: i,
                    barsSpace: 4,
                    barRods: <BarChartRodData>[
                      BarChartRodData(
                        toY: inc,
                        width: 14,
                        color: c.primary,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(6),
                        ),
                      ),
                      BarChartRodData(
                        toY: exp,
                        width: 14,
                        color: c.accent,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(6),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            children: <Widget>[
              _LegendDot(color: c.primary, label: 'Gelir'),
              _LegendDot(color: c.accent, label: 'Gider'),
            ],
          ),
        ],
      ),
    );
  }
}

class _FamilyExpensePieCard extends StatelessWidget {
  const _FamilyExpensePieCard({required this.members});

  final List<FamilyMemberFinance> members;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final palette = c.chartPalette;
    final slices = members
        .map(
          (m) => (name: m.name, kurus: math.max(amountToKurus(m.expense), 0)),
        )
        .where((s) => s.kurus > 0)
        .toList();
    final total = slices.fold<int>(0, (sum, s) => sum + s.kurus);

    if (total <= 0) {
      return const _FamilyChartEmpty(
        title: 'Gider dağılımı',
        detail: 'Bu ay dağılım çıkaracak gider yok.',
      );
    }

    return LedgerCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Gider dağılımı',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Aile giderinin kişi bazlı payı.',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: c.mutedForeground),
                    ),
                  ],
                ),
              ),
              Icon(LucideIcons.chartPie, size: 20, color: c.primary),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 180,
            child: PieChart(
              PieChartData(
                centerSpaceRadius: 42,
                sectionsSpace: 2,
                sections: List<PieChartSectionData>.generate(slices.length, (
                  i,
                ) {
                  return PieChartSectionData(
                    value: slices[i].kurus.toDouble(),
                    color: palette[i % palette.length],
                    radius: 40,
                    showTitle: false,
                  );
                }),
              ),
            ),
          ),
          const SizedBox(height: 14),
          ...List<Widget>.generate(slices.length, (i) {
            final slice = slices[i];
            final pct = ((slice.kurus / total) * 100).round();
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: palette[i % palette.length],
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      slice.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  MoneyText(
                    '${formatKurus(slice.kurus)} · %$pct',
                    style: Theme.of(context).textTheme.labelMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _MemberCategoryBreakdownCard extends StatelessWidget {
  const _MemberCategoryBreakdownCard({required this.members});

  final List<FamilyMemberFinance> members;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final palette = c.chartPalette;
    final withSpending = members
        .where((m) => m.categoryBreakdown.isNotEmpty)
        .toList();
    if (withSpending.isEmpty) {
      return const _FamilyChartEmpty(
        title: 'Aile kategori dağılımı',
        detail: 'Bu ay aileye ait gider olmadığı için kategori dağılımı henüz oluşmadı.',
      );
    }

    return LedgerCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(LucideIcons.chartBar, size: 18, color: c.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'ÜYE BAZINDA EN YÜKSEK KATEGORİLER',
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(letterSpacing: 1.4, color: c.mutedForeground),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Bu ay her üye için en yüksek dört gider kategorisi ve diğerleri.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: c.mutedForeground),
          ),
          const SizedBox(height: 14),
          ...withSpending.map((member) {
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.muted.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.border.withValues(alpha: 0.7)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          member.name,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      MoneyText(
                        '${formatKurus(amountToKurus(member.expense))} bu ay',
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(color: c.mutedForeground),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ...List<Widget>.generate(member.categoryBreakdown.length, (
                    i,
                  ) {
                    final slice = member.categoryBreakdown[i];
                    final rawPct =
                        double.tryParse(
                          slice.sharePercent.replaceAll(',', '.'),
                        ) ??
                        0;
                    final clamped = rawPct.clamp(0.0, 100.0) / 100.0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        children: <Widget>[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  slice.categoryName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                              MoneyText(
                                formatKurus(amountToKurus(slice.amount)),
                                style: Theme.of(context).textTheme.labelMedium
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: clamped,
                              minHeight: 6,
                              backgroundColor: c.background,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                palette[i % palette.length],
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _FamilyChartEmpty extends StatelessWidget {
  const _FamilyChartEmpty({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.card.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            detail,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: c.mutedForeground),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: c.mutedForeground),
        ),
      ],
    );
  }
}
