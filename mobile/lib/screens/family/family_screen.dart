// Parent-only Family Overview & Child Profile Management screen mirroring
// `FamilyClient.tsx`:
// - Uses parent session token (`useActiveProfile: false`) even while viewing a
//   child profile
// - 4 CashEnvelope KPIs, 3 Trophy highlights, member receipt cards, expandable
//   comparison charts & per-member category breakdowns
// - Add/Edit/Delete child profiles + 1-tap `Bu profile geç` / `Ebeveyne dön`.

import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/ledger_charts.dart';
import '../../widgets/ledger_primitives.dart';

class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  FamilyOverview? _overview;
  List<FamilyMember> _members = <FamilyMember>[];
  bool _loading = true;
  bool _showDetails = false;
  bool _submittingChild = false;
  String? _switchingUserId;
  String? _error;

  final TextEditingController _childNameCtrl = TextEditingController();
  DateTime _childBirthDate = DateTime(2014, 5, 10);
  FinanceLevel _childLevel = FinanceLevel.child;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadFamily());
  }

  @override
  void dispose() {
    _childNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadFamily() async {
    final state = AppStateScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Future.wait<Object?>(<Future<Object?>>[
        state.api.getFamilyOverview(),
        state.api.listFamilyMembers(),
      ]);
      if (!mounted) return;
      setState(() {
        _overview = res[0] as FamilyOverview;
        _members = res[1] as List<FamilyMember>;
        _loading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = err.toString();
      });
    }
  }

  Future<void> _addChild() async {
    final name = _childNameCtrl.text.trim();
    if (name.length < 2) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Çocuk adı en az 2 karakter olmalıdır.')),
      );
      return;
    }
    final state = AppStateScope.of(context);
    setState(() => _submittingChild = true);
    try {
      await state.api.createChild(
        name: name,
        birthDate: toApiDateString(_childBirthDate),
        financeLevel: _childLevel,
      );
      if (!mounted) return;
      _childNameCtrl.clear();
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text('"$name" aileye eklendi.')));
      await _loadFamily();
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(err.toString())));
    } finally {
      if (mounted) setState(() => _submittingChild = false);
    }
  }

  Future<void> _switchToMember(FamilyMemberFinance member) async {
    final state = AppStateScope.of(context);
    if (member.role == UserRole.parent) {
      await state.clearActiveChildProfile();
      return;
    }
    setState(() => _switchingUserId = member.userId);
    try {
      final childToken = await state.api.switchToChild(member.userId);
      if (!mounted) return;
      await state.switchActiveChildProfile(childToken);
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('${member.name} profiline geçildi.')),
      );
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(err.toString())));
    } finally {
      if (mounted) setState(() => _switchingUserId = null);
    }
  }

  Future<void> _editOrDeleteChild(FamilyMemberFinance member) async {
    FamilyMember? fullMember;
    for (final m in _members) {
      if (m.user.id == member.userId) {
        fullMember = m;
        break;
      }
    }
    final nameCtrl = TextEditingController(text: member.name);
    var birth = tryParseIstanbul(member.birthDate) ?? DateTime(2014, 5, 10);
    var level =
        fullMember?.user.financeLevel ??
        suggestedChildFinanceLevel(toApiDateString(birth));

    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            final inset = MediaQuery.viewInsetsOf(context).bottom;
            return Padding(
              padding: EdgeInsets.fromLTRB(20, 18, 20, 24 + inset),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'Çocuk profilini düzenle',
                          style: context.displayStyle(fontSize: 22),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Profili sil',
                        onPressed: () => Navigator.of(ctx).pop('delete'),
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: context.ledger.destructive,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Ad soyad'),
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: DateTime(
                          birth.year,
                          birth.month,
                          birth.day,
                        ),
                        firstDate: DateTime(1990),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) {
                        setSheetState(() {
                          birth = picked;
                          level = suggestedChildFinanceLevel(
                            toApiDateString(picked),
                          );
                        });
                      }
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Doğum tarihi',
                      ),
                      child: Text(formatDateObjectTR(birth)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<FinanceLevel>(
                    initialValue: level,
                    decoration: const InputDecoration(
                      labelText: 'Finans seviyesi',
                    ),
                    items: FinanceLevel.values
                        .map(
                          (FinanceLevel f) => DropdownMenuItem<FinanceLevel>(
                            value: f,
                            child: Text(f.labelTr),
                          ),
                        )
                        .toList(),
                    onChanged: (FinanceLevel? v) {
                      if (v != null) setSheetState(() => level = v);
                    },
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.of(ctx).pop('save'),
                    child: const Text('Kaydet'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (action == null || !mounted) return;
    final state = AppStateScope.of(context);

    try {
      if (action == 'delete') {
        if (state.activeChildUser?.id == member.userId) {
          await state.clearActiveChildProfile();
        }
        await state.api.deleteChild(member.userId);
        if (!mounted) return;
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text('${member.name} profili kaldırıldı.')),
        );
      } else if (action == 'save') {
        await state.api.updateChild(
          childId: member.userId,
          name: nameCtrl.text.trim(),
          birthDate: toApiDateString(birth),
          financeLevel: level,
        );
        if (!mounted) return;
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('Çocuk profili güncellendi.')),
        );
      }
      await _loadFamily();
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(err.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final tokens = context.ledger;

    if (!state.canAccessFamily) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(
          child: EmptyStateCard(
            icon: Icons.lock_outline_rounded,
            title: 'Aile yönetimi yalnızca ebeveyn hesaplarındadır',
            description:
                'Bireysel veya çocuk profillerinde bu bölüm kapalıdır.',
          ),
        ),
      );
    }

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(18),
        child: ErrorBanner(message: _error!, onRetry: _loadFamily),
      );
    }

    final overview = _overview!;
    final members = overview.members;

    // Compute 3 trophy highlights.
    FamilyMemberFinance? bestSaver;
    FamilyMemberFinance? topReceiptHero;
    FamilyMemberFinance? mostActive;
    if (members.isNotEmpty) {
      final byBalance = List<FamilyMemberFinance>.from(members)
        ..sort(
          (FamilyMemberFinance a, FamilyMemberFinance b) =>
              amountToKurus(b.balance).compareTo(amountToKurus(a.balance)),
        );
      final byReceipts = List<FamilyMemberFinance>.from(members)
        ..sort(
          (FamilyMemberFinance a, FamilyMemberFinance b) =>
              b.receiptTransactionCount.compareTo(a.receiptTransactionCount),
        );
      final byActivity = List<FamilyMemberFinance>.from(members)
        ..sort(
          (FamilyMemberFinance a, FamilyMemberFinance b) =>
              b.transactionCount.compareTo(a.transactionCount),
        );
      bestSaver = byBalance.first;
      topReceiptHero = byReceipts.first;
      mostActive = byActivity.first;
    }

    final memberPieSlices = List<LedgerSliceData>.generate(members.length, (
      int i,
    ) {
      final m = members[i];
      final exp = amountToKurus(m.expense);
      return LedgerSliceData(
        label: m.name,
        value: exp.toDouble(),
        formattedAmount: formatKurus(exp),
        formattedShare: formatPlainPercentTR(m.expenseSharePercent),
        color: tokens.chartColor(i),
      );
    });

    return RefreshIndicator(
      onRefresh: _loadFamily,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: <Widget>[
          LedgerSheet(
            showBinderHoles: true,
            padding: const EdgeInsets.fromLTRB(22, 18, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                StampBadge(
                  label: formatMonthYearTR(overview.periodStart),
                  icon: Icons.family_restroom_rounded,
                ),
                const SizedBox(height: 8),
                Text(
                  'Aile bütçesi ve profiller',
                  style: context.displayStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tüm aile bireylerinin aylık dengesini izle, çocuk profillerine tek dokunuşla geç.',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: tokens.mutedForeground,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: CashEnvelopeCard(
                  eyebrow: 'Aile toplam gelir',
                  value: formatAmountString(overview.totalIncome),
                  valueColor: tokens.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CashEnvelopeCard(
                  eyebrow: 'Aile toplam gider',
                  value: formatAmountString(overview.totalExpense),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: CashEnvelopeCard(
                  eyebrow: 'Aile net bakiye',
                  value: formatAmountString(overview.totalBalance),
                  valueColor: amountToKurus(overview.totalBalance) >= 0
                      ? tokens.primary
                      : tokens.destructive,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CashEnvelopeCard(
                  eyebrow: 'Aylık tekrarlayan',
                  value: formatAmountString(overview.totalRecurringMonthly),
                ),
              ),
            ],
          ),
          if (bestSaver != null &&
              topReceiptHero != null &&
              mostActive != null) ...<Widget>[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: tokens.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: tokens.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'BU AYIN AİLE ÖNE ÇIKANLARI',
                    style: context.eyebrowStyle(),
                  ),
                  const SizedBox(height: 8),
                  _TrophyRow(
                    icon: Icons.emoji_events_rounded,
                    label: 'En güçlü net bakiye',
                    winner:
                        '${bestSaver.name} (${formatAmountString(bestSaver.balance)})',
                  ),
                  _TrophyRow(
                    icon: Icons.receipt_long_rounded,
                    label: 'En çok fiş tarayan',
                    winner:
                        '${topReceiptHero.name} (${topReceiptHero.receiptTransactionCount} fiş)',
                  ),
                  _TrophyRow(
                    icon: Icons.bolt_rounded,
                    label: 'En düzenli kayıt',
                    winner:
                        '${mostActive.name} (${mostActive.transactionCount} işlem)',
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Aile bireyleri (${members.length})',
                  style: context.displayStyle(fontSize: 21),
                ),
              ),
              TextButton.icon(
                onPressed: () => setState(() => _showDetails = !_showDetails),
                icon: Icon(
                  _showDetails
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                ),
                label: Text(
                  _showDetails ? 'Kişi detayını gizle' : 'Kişi detayını aç',
                ),
              ),
            ],
          ),
          if (_showDetails) ...<Widget>[
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: tokens.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: tokens.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('GİDER PAYI DAĞILIMI', style: context.eyebrowStyle()),
                  const SizedBox(height: 8),
                  LedgerDonutChart(slices: memberPieSlices, size: 176),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          ...members.map((FamilyMemberFinance m) {
            final isActiveChild = state.activeChildUser?.id == m.userId;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ReceiptTapeCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        StampBadge(
                          label: m.role == UserRole.parent
                              ? 'Ebeveyn'
                              : (m.ageStatus == AgeStatus.minor
                                    ? 'Çocuk · Mini Cüzdan'
                                    : 'Genç · 18+'),
                          tilted: false,
                        ),
                        const Spacer(),
                        if (m.age != null)
                          Text(
                            '${m.age} yaş',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: tokens.mutedForeground,
                            ),
                          ),
                        if (m.role == UserRole.child)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Düzenle',
                            onPressed: () => _editOrDeleteChild(m),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      m.name,
                      style: context.displayStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: <Widget>[
                        Text(
                          'Gelir: ${formatAmountString(m.income)}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: tokens.primary,
                          ),
                        ),
                        Text(
                          'Gider: ${formatAmountString(m.expense)} (${formatPlainPercentTR(m.expenseSharePercent)})',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Net: ${formatAmountString(m.balance)}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: amountToKurus(m.balance) >= 0
                                ? tokens.primary
                                : tokens.destructive,
                          ),
                        ),
                      ],
                    ),
                    if (_showDetails &&
                        m.categoryBreakdown.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 10),
                      ...m.categoryBreakdown
                          .take(4)
                          .map(
                            (FamilyMemberCategoryBreakdown c) => Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Text(
                                    c.categoryName,
                                    style: const TextStyle(fontSize: 12.5),
                                  ),
                                  Text(
                                    '${formatAmountString(c.amount)} (${formatPlainPercentTR(c.sharePercent)})',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: tokens.mutedForeground,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                    ],
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: m.role == UserRole.parent
                          ? (state.hasActiveChildProfile
                                ? OutlinedButton.icon(
                                    onPressed: state.clearActiveChildProfile,
                                    icon: const Icon(
                                      Icons.undo_rounded,
                                      size: 16,
                                    ),
                                    label: const Text('Ebeveyne dön'),
                                  )
                                : const StampBadge(
                                    label: 'Aktif ebeveyn',
                                    tilted: false,
                                  ))
                          : FilledButton.tonalIcon(
                              onPressed: _switchingUserId == m.userId
                                  ? null
                                  : () => isActiveChild
                                        ? state.clearActiveChildProfile()
                                        : _switchToMember(m),
                              icon: Icon(
                                isActiveChild
                                    ? Icons.undo_rounded
                                    : Icons.swap_horiz_rounded,
                                size: 17,
                              ),
                              label: Text(
                                isActiveChild
                                    ? 'Ebeveyne dön'
                                    : 'Bu profile geç',
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: tokens.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: tokens.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('YENİ ÇOCUK PROFİLİ', style: context.eyebrowStyle()),
                const SizedBox(height: 2),
                Text(
                  'Aileye çocuk ekle',
                  style: context.displayStyle(fontSize: 21),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _childNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Çocuğun adı',
                    hintText: 'Örn. Deniz Yılmaz',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _childBirthDate,
                            firstDate: DateTime(1995),
                            lastDate: DateTime.now(),
                          );
                          if (picked != null && mounted) {
                            setState(() {
                              _childBirthDate = picked;
                              _childLevel = suggestedChildFinanceLevel(
                                toApiDateString(picked),
                              );
                            });
                          }
                        },
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Doğum tarihi',
                          ),
                          child: Text(formatDateObjectTR(_childBirthDate)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<FinanceLevel>(
                        initialValue: _childLevel,
                        decoration: const InputDecoration(
                          labelText: 'Koç dili',
                        ),
                        items: FinanceLevel.values
                            .map(
                              (FinanceLevel f) =>
                                  DropdownMenuItem<FinanceLevel>(
                                    value: f,
                                    child: Text(f.labelTr),
                                  ),
                            )
                            .toList(),
                        onChanged: (FinanceLevel? v) {
                          if (v != null) setState(() => _childLevel = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _submittingChild ? null : _addChild,
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                  label: Text(
                    _submittingChild
                        ? 'Ekleniyor...'
                        : 'Çocuk profilini oluştur',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TrophyRow extends StatelessWidget {
  const _TrophyRow({
    required this.icon,
    required this.label,
    required this.winner,
  });

  final IconData icon;
  final String label;
  final String winner;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: tokens.accentForeground),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: TextStyle(fontSize: 13, color: tokens.mutedForeground),
          ),
          Expanded(
            child: Text(
              winner,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}
