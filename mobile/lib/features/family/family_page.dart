/// Family page — mobile adaptation of web `components/FamilyClient.tsx`.
///
/// Parent-only area: family finance overview (parent token regardless of the
/// active child profile), member cards, income/expense charts, child profile
/// create/edit/remove and parent ↔ child profile switching.
library;

import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app_theme.dart';
import '../../core/format.dart';
import '../../data/api_client.dart';
import '../../data/models.dart';
import '../../data/services.dart';
import '../../data/session.dart';
import '../../shared/widgets.dart';

const Map<String, String> _financeLevelLabels = {
  'child': 'Çocuk koç dili',
  'beginner': 'Başlangıç',
  'intermediate': 'Orta',
  'advanced': 'İleri',
};

const Map<String, String> _ageStatusLabels = {
  'minor': '18 yaş altı',
  'adult': 'Yetişkin',
};

String _friendlyError(Object error, String fallback) =>
    error is ApiException && error.detail.isNotEmpty ? error.detail : fallback;

/// yyyy-MM-dd for backend payloads.
String _toIso(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// gg.aa.yyyy display format.
String _formatTrDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}.'
    '${date.month.toString().padLeft(2, '0')}.'
    '${date.year}';

int _calculateAge(DateTime birth) {
  final today = DateTime.now();
  var age = today.year - birth.year;
  final hadBirthday =
      today.month > birth.month ||
      (today.month == birth.month && today.day >= birth.day);
  if (!hadBirthday) age -= 1;
  return math.max(age, 0);
}

String _suggestedFinanceLevel(DateTime birth) =>
    _calculateAge(birth) < 18 ? 'child' : 'beginner';

String _memberAgeText(AuthUser member) {
  if (member.age == null) return 'Doğum tarihi yok';
  final status = member.ageStatus == null
      ? 'Statü hesaplanıyor'
      : (_ageStatusLabels[member.ageStatus!] ?? 'Statü hesaplanıyor');
  return '${member.age} yaş / $status';
}

String _formatExpenseShare(String value) {
  final numeric = double.tryParse(value.replaceAll(',', '.')) ?? 0;
  return '%${NumberFormat('0.#', 'tr_TR').format(numeric)}';
}

class FamilyPage extends ConsumerStatefulWidget {
  const FamilyPage({super.key});

  @override
  ConsumerState<FamilyPage> createState() => _FamilyPageState();
}

class _FamilyPageState extends ConsumerState<FamilyPage> {
  List<FamilyMember> _members = [];
  FamilyOverview? _overview;
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  bool _showMemberDetails = false;
  String? _updatingChildId;
  String? _removingChildId;

  final _childNameController = TextEditingController();
  DateTime? _childBirthDate = DateTime(2014, 9, 5);
  String _childFinanceLevel = 'child';

  @override
  void initState() {
    super.initState();
    _loadFamily();
  }

  @override
  void dispose() {
    _childNameController.dispose();
    super.dispose();
  }

  Future<void> _loadFamily() async {
    setState(() => _error = null);
    try {
      final results = await Future.wait([
        ref.read(familyServiceProvider).members(),
        ref.read(familyServiceProvider).overview(),
      ]);
      if (!mounted) return;
      setState(() {
        _members = results[0] as List<FamilyMember>;
        _overview = results[1] as FamilyOverview;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _friendlyError(error, 'Aile bilgileri yüklenemedi.');
      });
    }
  }

  // ------------------------------------------------------------------
  // Child CRUD + profile switching
  // ------------------------------------------------------------------

  Future<void> _pickChildBirthDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _childBirthDate ?? DateTime(2014, 9, 5),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );
    if (picked == null || !mounted) return;
    // Auto-suggest the coach language from the picked birth date (web parity).
    setState(() {
      _childBirthDate = picked;
      _childFinanceLevel = _suggestedFinanceLevel(picked);
    });
  }

  Future<void> _createChild() async {
    final name = _childNameController.text.trim();
    if (name.isEmpty || _childBirthDate == null) {
      setState(() => _error = 'Aile üyesinin adı ve doğum tarihi gerekli.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref
          .read(familyServiceProvider)
          .createChild(
            name: name,
            birthDate: _toIso(_childBirthDate!),
            financeLevel: _childFinanceLevel,
          );
      if (!mounted) return;
      _childNameController.clear();
      setState(() {
        _childBirthDate = DateTime(2014, 9, 5);
        _childFinanceLevel = 'child';
      });
      showAppToast(context, 'Aile üyesi profili eklendi.');
      await _loadFamily();
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = _friendlyError(error, 'Aile üyesi profili eklenemedi.'),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _switchToChild(FamilyMember child) async {
    if (_updatingChildId != null) return;
    final token = ref.read(sessionProvider).token;
    if (token == null) {
      setState(() => _error = 'Çocuk profiline geçilemedi.');
      return;
    }
    setState(() {
      _updatingChildId = child.user.id;
      _error = null;
    });
    try {
      final response = await ref
          .read(authService)
          .switchToChild(child.user.id, token);
      if (!mounted || ref.read(sessionProvider).token != token) return;
      await ref
          .read(sessionProvider.notifier)
          .setActiveProfile(response, expectedParentToken: token);
      if (!mounted ||
          ref.read(sessionProvider).activeProfileToken !=
              response.accessToken) {
        return;
      }
      showAppToast(context, '${child.user.name} profiline geçildi.');
      context.go('/dashboard');
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = _friendlyError(error, 'Çocuk profiline geçilemedi.'),
      );
    } finally {
      if (mounted) setState(() => _updatingChildId = null);
    }
  }

  Future<void> _returnToParent() async {
    await ref.read(sessionProvider.notifier).clearActiveProfile();
    if (!mounted) return;
    showAppToast(context, 'Ebeveyn profiline dönüldü.');
    context.go('/dashboard');
  }

  // ------------------------------------------------------------------
  // Build
  // ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // Watch so "Aktif profil" badges and the parent-return button stay fresh.
    ref.watch(sessionProvider);
    final session = ref.read(sessionProvider);
    final parents = _members
        .where((member) => member.user.role == 'parent')
        .toList();
    final children = _members
        .where((member) => member.user.role == 'child')
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        _buildHero(context),
        if (_error != null) ...[
          const SizedBox(height: 12),
          ErrorBanner(message: _error!, onRetry: _loadFamily),
        ],
        if (_overview != null) ...[
          const SizedBox(height: 20),
          _buildFinanceSummary(context),
        ],
        const SizedBox(height: 24),
        _buildCreateChildForm(context),
        const SizedBox(height: 24),
        _buildProfilesSection(
          context,
          session: session,
          parents: parents,
          children: children,
        ),
      ],
    );
  }

  Widget _buildHero(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LedgerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const StampChip('Aile modu'),
              const SizedBox(height: 12),
              Text(
                'Aynı evde farklı finans dili.',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Ebeveyn çocuk profillerini yönetir; çocuk moduna geçince panel '
                've sohbet o profilin güvenli veri kapsamıyla çalışır.',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.55,
                  color: scheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        LedgerCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.verified_user_rounded,
                color: scheme.primary,
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Veri sınırı görünür',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Çocuk kendi kayıtlarını görür; ebeveyn aile toplamını yönetir.',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.5,
                        color: scheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------------
  // Finance summary (parent-only view)
  // ------------------------------------------------------------------

  Widget _buildFinanceSummary(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final overview = _overview!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow('Aile finans özeti'),
                const SizedBox(height: 4),
                Text(
                  'Ebeveyn görünümü',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: () =>
                      setState(() => _showMemberDetails = !_showMemberDetails),
                  child: Text(
                    _showMemberDetails
                        ? 'Kişi detayını gizle'
                        : 'Kişi detayını aç',
                  ),
                ),
                StampChip(
                  'Yalnızca ebeveyn',
                  color: scheme.onSurface.withValues(alpha: 0.55),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final tiles = <Widget>[
              StatTile(
                label: 'Aile geliri',
                value: formatAmount(overview.totalIncome),
                sub: 'Bu ay görünen toplam gelir',
                icon: Icons.trending_up_rounded,
              ),
              StatTile(
                label: 'Aile gideri',
                value: formatAmount(overview.totalExpense),
                sub: 'Bu ay görünen toplam gider',
                icon: Icons.trending_down_rounded,
              ),
              StatTile(
                label: 'Net aile durumu',
                value: formatAmount(overview.totalBalance),
                sub: 'Gelir eksi gider',
                icon: Icons.account_balance_rounded,
              ),
              StatTile(
                label: 'Aylık tekrar',
                value: formatAmount(overview.totalRecurringMonthly),
                sub: 'Aktif abonelik ve faturalar',
                icon: Icons.event_repeat_rounded,
              ),
            ];
            final width = constraints.maxWidth >= 440
                ? (constraints.maxWidth - 12) / 2
                : constraints.maxWidth;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final tile in tiles) SizedBox(width: width, child: tile),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        ..._buildHighlights(context, overview),
        const SizedBox(height: 12),
        ...overview.members.map(
          (member) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _buildMemberCard(context, member),
          ),
        ),
        if (_showMemberDetails) ...[
          const SizedBox(height: 4),
          _buildBarComparisonCard(context, overview),
          const SizedBox(height: 12),
          _buildExpensePieCard(context, overview),
          const SizedBox(height: 12),
          _buildCategoryBreakdownCard(context, overview),
        ],
      ],
    );
  }

  List<Widget> _buildHighlights(BuildContext context, FamilyOverview overview) {
    final members = overview.members;
    FamilyMemberFinance? topIncome = _topMember(
      members,
      (m) => amountToKurus(m.income),
    );
    FamilyMemberFinance? topExpense = _topMember(
      members,
      (m) => amountToKurus(m.expense),
    );
    FamilyMemberFinance? topSaver = _topMember(
      members,
      (m) => amountToKurus(m.balance),
    );

    return [
      _highlightCard(
        context,
        label: 'En yüksek gelir',
        member: topIncome,
        amount: topIncome?.income,
        empty: 'Bu ay gelir kaydı yok.',
      ),
      const SizedBox(height: 12),
      _highlightCard(
        context,
        label: 'En yüksek gider',
        member: topExpense,
        amount: topExpense?.expense,
        empty: 'Bu ay gider kaydı yok.',
      ),
      const SizedBox(height: 12),
      _highlightCard(
        context,
        label: 'En çok biriktiren',
        member: topSaver,
        amount: topSaver?.balance,
        empty: 'Bu ay pozitif net durum yok.',
      ),
    ];
  }

  FamilyMemberFinance? _topMember(
    List<FamilyMemberFinance> members,
    int Function(FamilyMemberFinance) amount,
  ) {
    FamilyMemberFinance? best;
    var bestValue = 0;
    for (final member in members) {
      final value = amount(member);
      if (value > bestValue) {
        bestValue = value;
        best = member;
      }
    }
    return best;
  }

  Widget _highlightCard(
    BuildContext context, {
    required String label,
    required FamilyMemberFinance? member,
    required String? amount,
    required String empty,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return LedgerCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: scheme.primary.withValues(alpha: 0.12),
            ),
            child: Icon(
              Icons.emoji_events_rounded,
              size: 18,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Eyebrow(label),
                const SizedBox(height: 6),
                Text(
                  member?.name ?? 'Henüz veri yok',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  amount != null
                      ? '${formatAmount(amount)} / ${label.toLowerCase()}'
                      : empty,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: scheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMemberCard(BuildContext context, FamilyMemberFinance member) {
    final scheme = Theme.of(context).colorScheme;

    String ageLine() {
      final buffer = StringBuffer();
      if (member.age != null) buffer.write('${member.age} yaş / ');
      if (member.ageStatus != null) {
        buffer.write(
          '${_ageStatusLabels[member.ageStatus] ?? 'Statü hesaplanıyor'} / ',
        );
      }
      buffer.write('${member.transactionCount} işlem');
      return buffer.toString();
    }

    String latestAmountText() {
      if (member.latestTransactionAmount == null ||
          member.latestTransactionType == null) {
        return '';
      }
      final value = amountToKurus(member.latestTransactionAmount);
      return formatKurus(
        member.latestTransactionType == 'expense' ? -value : value,
      );
    }

    String latestMovementText() {
      if (member.latestTransactionAt == null) return 'Bu ay hareket yok';
      final merchant = member.latestTransactionMerchant ?? 'Son işlem';
      final amount = latestAmountText();
      return '${formatDateTr(member.latestTransactionAt)} / $merchant'
          '${amount.isEmpty ? '' : ' / $amount'}';
    }

    Widget statPair(String label, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface.withValues(alpha: 0.55),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
      ],
    );

    return LedgerCard(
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
                    StampChip(member.role == 'parent' ? 'Ebeveyn' : 'Çocuk'),
                    const SizedBox(height: 10),
                    Text(
                      member.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ageLine(),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: scheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Eyebrow('Net'),
                  const SizedBox(height: 4),
                  Text(
                    formatAmount(member.balance),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: statPair('Gelir', formatAmount(member.income))),
              Expanded(child: statPair('Gider', formatAmount(member.expense))),
            ],
          ),
          if (_showMemberDetails) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: statPair(
                    'Gider payı',
                    _formatExpenseShare(member.expenseSharePercent),
                  ),
                ),
                Expanded(
                  child: statPair(
                    'Fiş işlemi',
                    '${member.receiptTransactionCount}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: statPair(
                    'Aylık tekrar',
                    formatAmount(member.recurringMonthly),
                  ),
                ),
                Expanded(
                  child: statPair('Aktif tekrar', '${member.recurringCount}'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: scheme.outline.withValues(alpha: 0.7),
                ),
                color: scheme.onSurface.withValues(alpha: 0.03),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Son hareket',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    latestMovementText(),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // Charts (fl_chart)
  // ------------------------------------------------------------------

  Widget _chartEmptyBox(String title, String detail) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outline),
        color: scheme.onSurface.withValues(alpha: 0.03),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            detail,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.5,
              color: scheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chartHeader(
    BuildContext context,
    String title,
    String description,
    IconData icon,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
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
                description,
                style: TextStyle(
                  fontSize: 12.5,
                  color: scheme.onSurface.withValues(alpha: 0.55),
                ),
              ),
            ],
          ),
        ),
        Icon(icon, size: 20, color: scheme.primary),
      ],
    );
  }

  String _shortName(String name) {
    final first = name.trim().split(RegExp(r'\s+')).first;
    return first.length <= 10 ? first : '${first.substring(0, 9)}…';
  }

  Widget _buildBarComparisonCard(
    BuildContext context,
    FamilyOverview overview,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final data = overview.members
        .map(
          (member) => (
            name: member.name,
            income: math.max(amountToKurus(member.income), 0).toDouble(),
            expense: math.max(amountToKurus(member.expense), 0).toDouble(),
          ),
        )
        .toList();

    if (data.isEmpty) {
      return _chartEmptyBox(
        'Gelir/gider karşılaştırması',
        'Bu ay grafik için kayıt yok.',
      );
    }

    final maxValue = data.fold<double>(
      0,
      (current, point) =>
          math.max(current, math.max(point.income, point.expense)),
    );

    Widget legend(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
      ],
    );

    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _chartHeader(
            context,
            'Gelir/gider karşılaştırması',
            'Her profil için bu ayın hareketi.',
            Icons.bar_chart_rounded,
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 230,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: maxValue <= 0 ? 1 : maxValue * 1.15 + 1,
                barGroups: [
                  for (var i = 0; i < data.length; i++)
                    BarChartGroupData(
                      x: i,
                      barsSpace: 4,
                      barRods: [
                        BarChartRodData(
                          toY: data[i].income,
                          color: scheme.primary,
                          width: 10,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        BarChartRodData(
                          toY: data[i].expense,
                          color: scheme.tertiary,
                          width: 10,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                ],
                titlesData: FlTitlesData(
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 32,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        final index = value.toInt();
                        if (index < 0 || index >= data.length) {
                          return const SizedBox.shrink();
                        }
                        return SideTitleWidget(
                          meta: meta,
                          child: SizedBox(
                            width: 64,
                            child: Text(
                              _shortName(data[index].name),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurface.withValues(alpha: 0.6),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                gridData: const FlGridData(show: true, drawVerticalLine: false),
                borderData: FlBorderData(show: false),
                barTouchData: BarTouchData(enabled: false),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            children: [
              legend(scheme.primary, 'Gelir'),
              legend(scheme.tertiary, 'Gider'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildExpensePieCard(BuildContext context, FamilyOverview overview) {
    final scheme = Theme.of(context).colorScheme;
    final data = overview.members
        .map(
          (member) => (
            name: member.name,
            value: math.max(amountToKurus(member.expense), 0).toDouble(),
            formatted: formatAmount(member.expense),
          ),
        )
        .where((point) => point.value > 0)
        .toList();
    final total = data.fold<double>(0, (sum, point) => sum + point.value);

    if (total <= 0) {
      return _chartEmptyBox(
        'Gider dağılımı',
        'Bu ay dağılım çıkaracak gider yok.',
      );
    }

    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _chartHeader(
            context,
            'Gider dağılımı',
            'Aile giderinin kişi bazlı payı.',
            Icons.pie_chart_rounded,
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 170,
            child: PieChart(
              PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 42,
                sections: [
                  for (var i = 0; i < data.length; i++)
                    PieChartSectionData(
                      value: data[i].value,
                      color: AppPalette
                          .chartPalette[i % AppPalette.chartPalette.length],
                      radius: 58,
                      showTitle: false,
                      borderSide: BorderSide(color: scheme.surface, width: 2),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < data.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: AppPalette
                          .chartPalette[i % AppPalette.chartPalette.length],
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      data[i].name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                  Text(
                    '${data[i].formatted} · %${((data[i].value / total) * 100).round()}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCategoryBreakdownCard(
    BuildContext context,
    FamilyOverview overview,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final withSpending = overview.members
        .where((member) => member.categoryBreakdown.isNotEmpty)
        .toList();

    if (withSpending.isEmpty) {
      return _chartEmptyBox(
        'Üye bazında en yüksek kategoriler',
        'Bu ay aileye ait gider olmadığı için kategori dağılımı henüz oluşmadı.',
      );
    }

    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _chartHeader(
            context,
            'Üye bazında en yüksek kategoriler',
            'Bu ay her üye için en yüksek dört gider kategorisi ve diğerleri.',
            Icons.insights_rounded,
          ),
          const SizedBox(height: 16),
          for (final member in withSpending)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: scheme.outline.withValues(alpha: 0.7),
                ),
                color: scheme.onSurface.withValues(alpha: 0.03),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          member.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      Text(
                        '${formatAmount(member.expense)} bu ay',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: scheme.onSurface.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (var i = 0; i < member.categoryBreakdown.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  member.categoryBreakdown[i].categoryName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: scheme.onSurface.withValues(
                                      alpha: 0.75,
                                    ),
                                  ),
                                ),
                              ),
                              Text(
                                formatAmount(
                                  member.categoryBreakdown[i].amount,
                                ),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: scheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          UsageBar(
                            percent:
                                (double.tryParse(
                                      member.categoryBreakdown[i].sharePercent
                                          .replaceAll(',', '.'),
                                    ) ??
                                    0) /
                                100,
                            color:
                                AppPalette.chartPalette[i %
                                    AppPalette.chartPalette.length],
                            height: 6,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // Create child form + profiles list
  // ------------------------------------------------------------------

  Widget _buildCreateChildForm(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Çocuk profili'),
          const SizedBox(height: 4),
          Text(
            'Yeni profil ekle',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _childNameController,
            decoration: const InputDecoration(
              labelText: 'Ad',
              hintText: 'Çocuğun adı',
            ),
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 14),
          TextFormField(
            key: ValueKey<DateTime?>(_childBirthDate),
            initialValue: _childBirthDate == null
                ? ''
                : _formatTrDate(_childBirthDate!),
            readOnly: true,
            onTap: _pickChildBirthDate,
            decoration: const InputDecoration(
              labelText: 'Doğum tarihi',
              suffixIcon: Icon(Icons.calendar_month_rounded),
            ),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _childFinanceLevel,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Koç dili'),
            items: [
              for (final entry in _financeLevelLabels.entries)
                DropdownMenuItem(value: entry.key, child: Text(entry.value)),
            ],
            onChanged: (value) =>
                setState(() => _childFinanceLevel = value ?? 'child'),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _submitting ? null : _createChild,
              child: Text(_submitting ? 'Ekleniyor...' : 'Aile üyesi ekle'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfilesSection(
    BuildContext context, {
    required SessionState session,
    required List<FamilyMember> parents,
    required List<FamilyMember> children,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Eyebrow('Aile kayıtları'),
                  const SizedBox(height: 4),
                  Text(
                    'Profiller',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.group_rounded, color: scheme.primary, size: 24),
          ],
        ),
        const SizedBox(height: 12),
        if (_loading)
          Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
              Text(
                'Aile bilgileri yükleniyor...',
                style: TextStyle(
                  fontSize: 13,
                  color: scheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          )
        else ...[
          for (final parent in parents)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildParentCard(
                context,
                parent: parent,
                hasActiveProfile: session.hasActiveProfile,
              ),
            ),
          if (children.isEmpty)
            EmptyState(
              icon: Icons.child_care_rounded,
              title: 'Henüz çocuk profili yok',
              description:
                  'Bir çocuk profili eklediğinde panel ve sohbet için ayrı güvenli kapsam oluşur.',
            )
          else
            for (final child in children)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildChildCard(context, child: child, session: session),
              ),
        ],
      ],
    );
  }

  Widget _buildParentCard(
    BuildContext context, {
    required FamilyMember parent,
    required bool hasActiveProfile,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return LedgerCard(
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
                    const StampChip('Ebeveyn'),
                    const SizedBox(height: 10),
                    Text(
                      parent.user.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Aile yöneticisi / ${_memberAgeText(parent.user)}',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: scheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (hasActiveProfile) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: _returnToParent,
                icon: const Icon(Icons.family_restroom_rounded, size: 17),
                label: const Text('Ebeveyne dön'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildChildCard(
    BuildContext context, {
    required FamilyMember child,
    required SessionState session,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final isActive = session.activeProfileUser?.id == child.user.id;
    final isUpdating = _updatingChildId == child.user.id;
    final isRemoving = _removingChildId == child.user.id;

    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      child.user.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Aile çocuğu / ${_memberAgeText(child.user)} / '
                      '${_financeLevelLabels[child.user.financeLevel] ?? child.user.financeLevel}',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (isActive) const StampChip('Aktif profil'),
              const SizedBox(width: 6),
              OutlinedButton(
                onPressed: isUpdating || isRemoving
                    ? null
                    : () => _openEditDialog(child),
                child: const Text('Düzenle'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: isActive || _updatingChildId != null
                  ? null
                  : () => _switchToChild(child),
              child: Text(
                isUpdating
                    ? 'Geçiliyor...'
                    : isActive
                    ? 'Bu profilde aktifsin'
                    : 'Bu profile geç',
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // Edit dialog
  // ------------------------------------------------------------------

  Future<void> _pickDialogBirthDate(
    StateSetter setDialogState, {
    required DateTime? current,
    required void Function(DateTime?) onChanged,
  }) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime(2014, 9, 5),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    setDialogState(() => onChanged(picked));
  }

  Future<void> _openEditDialog(FamilyMember child) async {
    final nameController = TextEditingController(text: child.user.name);
    DateTime? birthDate = child.user.birthDate == null
        ? null
        : DateTime.tryParse(child.user.birthDate!);
    String financeLevel = child.user.financeLevel;
    bool saving = false;
    bool removing = false;
    String? dialogError;

    Future<void> save(
      DialogContext dialogContext,
      StateSetter setDialogState,
    ) async {
      if (nameController.text.trim().length < 2) {
        setDialogState(() => dialogError = 'Ad en az iki karakter olmalı.');
        return;
      }
      if (birthDate == null) {
        setDialogState(() => dialogError = 'Doğum tarihi boş olamaz.');
        return;
      }
      setDialogState(() {
        saving = true;
        dialogError = null;
      });
      try {
        await ref.read(familyServiceProvider).updateChild(child.user.id, {
          'name': nameController.text.trim(),
          'birth_date': _toIso(birthDate!),
          'finance_level': financeLevel,
        });
        if (!mounted || !dialogContext.mounted) return;
        Navigator.of(dialogContext).pop();
        showAppToast(context, 'Profil güncellendi.');
        await _loadFamily();
      } catch (error) {
        if (!dialogContext.mounted) return;
        setDialogState(() {
          saving = false;
          dialogError = _friendlyError(error, 'Çocuk profili güncellenemedi.');
        });
      }
    }

    Future<void> remove(
      DialogContext dialogContext,
      StateSetter setDialogState,
    ) async {
      final confirmed = await showDialog<bool>(
        context: dialogContext,
        builder: (confirmContext) => AlertDialog(
          title: Text(
            '${child.user.name} profilini aileden kaldırmak istiyor musun?',
          ),
          content: const Text('Bu profile bağlı kayıtlar da silinir.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(confirmContext).pop(false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(confirmContext).colorScheme.error,
                foregroundColor: Theme.of(confirmContext).colorScheme.onError,
              ),
              onPressed: () => Navigator.of(confirmContext).pop(true),
              child: const Text('Aileden kaldır'),
            ),
          ],
        ),
      );
      if (confirmed != true || !dialogContext.mounted) return;
      setDialogState(() {
        removing = true;
        dialogError = null;
      });
      try {
        await ref.read(familyServiceProvider).deleteChild(child.user.id);
        final active = ref.read(sessionProvider).activeProfileUser;
        if (active?.id == child.user.id) {
          await ref.read(sessionProvider.notifier).clearActiveProfile();
        }
        if (!mounted || !dialogContext.mounted) return;
        Navigator.of(dialogContext).pop();
        showAppToast(context, 'Profil aileden kaldırıldı.');
        await _loadFamily();
      } catch (error) {
        if (!dialogContext.mounted) return;
        setDialogState(() {
          removing = false;
          dialogError = _friendlyError(
            error,
            'Profil kaldırılamadı, tekrar dener misin?',
          );
        });
      }
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Profili düzenle'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${child.user.name} için doğum tarihi, koç dili ve aile kaydı ayarları.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: Theme.of(
                      dialogContext,
                    ).colorScheme.onSurface.withValues(alpha: 0.65),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Ad'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: ValueKey<DateTime?>(birthDate),
                  initialValue: birthDate == null
                      ? ''
                      : _formatTrDate(birthDate!),
                  readOnly: true,
                  onTap: () => _pickDialogBirthDate(
                    setDialogState,
                    current: birthDate,
                    onChanged: (value) => birthDate = value,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Doğum tarihi',
                    suffixIcon: Icon(Icons.calendar_month_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: financeLevel,
                  decoration: const InputDecoration(labelText: 'Koç dili'),
                  items: [
                    for (final entry in _financeLevelLabels.entries)
                      DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                  ],
                  onChanged: (value) => setDialogState(
                    () => financeLevel = value ?? financeLevel,
                  ),
                ),
                if (dialogError != null) ...[
                  const SizedBox(height: 12),
                  ErrorBanner(message: dialogError!),
                ],
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: Theme.of(
                      dialogContext,
                    ).colorScheme.error.withValues(alpha: 0.06),
                    border: Border.all(
                      color: Theme.of(
                        dialogContext,
                      ).colorScheme.error.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Aile kaydı',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Theme.of(dialogContext).colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Profili aileden kaldırırsan bu profile bağlı kayıtlar da silinir. Demo dışında bu işlemi dikkatli kullan.',
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.5,
                          color: Theme.of(
                            dialogContext,
                          ).colorScheme.onSurface.withValues(alpha: 0.65),
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Theme.of(
                            dialogContext,
                          ).colorScheme.error,
                          side: BorderSide(
                            color: Theme.of(
                              dialogContext,
                            ).colorScheme.error.withValues(alpha: 0.6),
                          ),
                        ),
                        onPressed: saving || removing
                            ? null
                            : () => remove(dialogContext, setDialogState),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 17,
                        ),
                        label: Text(
                          removing ? 'Kaldırılıyor...' : 'Aileden kaldır',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving || removing
                  ? null
                  : () => Navigator.of(dialogContext).pop(),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: saving || removing
                  ? null
                  : () => save(dialogContext, setDialogState),
              child: Text(saving ? 'Kaydediliyor...' : 'Değişiklikleri kaydet'),
            ),
          ],
        ),
      ),
    );

    nameController.dispose();
  }
}

/// Lightweight alias so nested dialog closures read clearly.
typedef DialogContext = BuildContext;
