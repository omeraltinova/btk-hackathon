import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../widgets/ledger_widgets.dart';

class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  final _childNameCtrl = TextEditingController();
  DateTime? _childBirthDate;
  FinanceLevel _childFinanceLevel = FinanceLevel.child;
  bool _submittingChild = false;
  String? _switchingChildId;
  bool _showDetailedBreakdown = false;
  String? _localError;
  String? _localSuccess;

  @override
  void dispose() {
    _childNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _childBirthDate ?? DateTime(now.year - 12, 1, 1),
      firstDate: DateTime(now.year - 25, 1, 1),
      lastDate: now,
      helpText: 'Çocuğun doğum tarihini seçin',
      cancelText: 'Vazgeç',
      confirmText: 'Seç',
    );
    if (picked != null) {
      setState(() => _childBirthDate = picked);
    }
  }

  Future<void> _createChild(AppState state) async {
    final name = _childNameCtrl.text.trim();
    if (name.length < 2) {
      setState(() => _localError = 'Çocuk adı en az 2 karakter olmalıdır.');
      return;
    }
    if (_childBirthDate == null) {
      setState(() => _localError = 'Lütfen çocuğun doğum tarihini seçin.');
      return;
    }
    setState(() {
      _submittingChild = true;
      _localError = null;
      _localSuccess = null;
    });
    try {
      await state.createChildProfile(
        name: name,
        birthDate: toDateInputString(_childBirthDate!),
        financeLevel: _childFinanceLevel,
      );
      _childNameCtrl.clear();
      setState(() {
        _childBirthDate = null;
        _localSuccess = 'Çocuk profili eklendi.';
      });
    } catch (err) {
      setState(() => _localError = err.toString());
    } finally {
      if (mounted) {
        setState(() => _submittingChild = false);
      }
    }
  }

  Future<void> _openEditChildDialog(
    BuildContext context,
    AppState state,
    FamilyMember child,
  ) async {
    final nameCtrl = TextEditingController(text: child.name);
    DateTime birthDate = (child.birthDate != null
            ? DateTime.tryParse(child.birthDate!)
            : null) ??
        DateTime(DateTime.now().year - 12, 1, 1);
    FinanceLevel financeLevel = child.financeLevel;
    bool saving = false;
    bool confirmDelete = false;
    String? dialogError;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final palette = LedgerPalette.of(ctx);
          return AlertDialog(
            title: const Text('Çocuk profilini düzenle'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (dialogError != null) ...<Widget>[
                    ErrorBanner(message: dialogError!),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Ad Soyad',
                    ),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: () async {
                      final now = DateTime.now();
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: birthDate,
                        firstDate: DateTime(now.year - 25, 1, 1),
                        lastDate: now,
                      );
                      if (picked != null) {
                        setDialogState(() => birthDate = picked);
                      }
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Doğum tarihi',
                        suffixIcon:
                            Icon(Icons.calendar_today_outlined, size: 18),
                      ),
                      child: Text(formatDateTR(toDateInputString(birthDate))),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<FinanceLevel>(
                    initialValue: financeLevel,
                    decoration: const InputDecoration(
                      labelText: 'Finans seviyesi',
                    ),
                    items: FinanceLevel.values
                        .map(
                          (level) => DropdownMenuItem<FinanceLevel>(
                            value: level,
                            child: Text(level.labelTR),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => financeLevel = val);
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 8),
                  if (!confirmDelete)
                    TextButton.icon(
                      onPressed: saving
                          ? null
                          : () => setDialogState(() => confirmDelete = true),
                      icon: Icon(
                        Icons.delete_outline,
                        color: palette.destructive,
                      ),
                      label: Text(
                        'Çocuk profilini sil',
                        style: TextStyle(color: palette.destructive),
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: palette.destructive.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: palette.destructive.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '${child.name} profilini ve tüm işlemlerini kalıcı olarak silmek istediğinize emin misiniz?',
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.destructive,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: <Widget>[
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: palette.destructive,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: saving
                                    ? null
                                    : () async {
                                        setDialogState(() => saving = true);
                                        try {
                                          await state
                                              .deleteChildProfile(child.id);
                                          if (ctx.mounted) {
                                            Navigator.of(ctx).pop();
                                          }
                                        } catch (err) {
                                          setDialogState(() {
                                            saving = false;
                                            dialogError = err.toString();
                                          });
                                        }
                                      },
                                child: const Text('Evet, sil'),
                              ),
                              const SizedBox(width: 8),
                              TextButton(
                                onPressed: saving
                                    ? null
                                    : () => setDialogState(
                                          () => confirmDelete = false,
                                        ),
                                child: const Text('İptal'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Vazgeç'),
              ),
              ElevatedButton(
                onPressed: saving
                    ? null
                    : () async {
                        final trimmed = nameCtrl.text.trim();
                        if (trimmed.length < 2) {
                          setDialogState(() {
                            dialogError = 'Ad en az 2 karakter olmalıdır.';
                          });
                          return;
                        }
                        setDialogState(() => saving = true);
                        try {
                          await state.updateChildProfile(
                            child.id,
                            name: trimmed,
                            birthDate: toDateInputString(birthDate),
                            financeLevel: financeLevel,
                          );
                          if (ctx.mounted) {
                            Navigator.of(ctx).pop();
                          }
                        } catch (err) {
                          setDialogState(() {
                            saving = false;
                            dialogError = err.toString();
                          });
                        }
                      },
                child: Text(saving ? 'Kaydediliyor…' : 'Kaydet'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final palette = LedgerPalette.of(context);

    if (!state.isParent) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: LedgerSheet(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.family_restroom,
                  size: 42,
                  color: palette.mutedForeground,
                ),
                const SizedBox(height: 12),
                Text(
                  'Bu bölüm yalnızca ebeveyn profilleri için açıktır.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final overview = state.familyOverview;
    final children = state.familyMembers
        .where((m) => m.role == UserRole.child)
        .toList();

    return RefreshIndicator(
      onRefresh: state.reloadAllData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
        children: <Widget>[
          if (_localError != null) ...<Widget>[
            ErrorBanner(
              message: _localError!,
              onDismiss: () => setState(() => _localError = null),
            ),
            const SizedBox(height: 12),
          ],
          if (_localSuccess != null) ...<Widget>[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: palette.primary.withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                _localSuccess!,
                style: TextStyle(
                  color: palette.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Family Summary Header
          LedgerSheet(
            showBinderHoles: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    const SectionEyebrow('Aile özeti'),
                    StampLabel(
                      text:
                          '${overview?.members.length ?? (children.length + 1)} Birey',
                      color: palette.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Hane halkı gelir-gider dengesi',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  'Ebeveyn ve çocuk profillerinin aylık gelir-gider dengesini birlikte görebilir, çocuk profiline geçerek o profilde işlem ve hedef ekleyebilirsiniz.',
                  style: TextStyle(
                    fontSize: 13,
                    color: palette.mutedForeground,
                  ),
                ),
                if (overview != null) ...<Widget>[
                  const SizedBox(height: 16),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.75,
                    children: <Widget>[
                      _FamilyMetricBox(
                        label: 'Aile geliri (bu ay)',
                        value: formatMoneyTR(overview.totalIncome),
                        color: palette.primary,
                      ),
                      _FamilyMetricBox(
                        label: 'Aile gideri (bu ay)',
                        value: formatMoneyTR(overview.totalExpense),
                        color: palette.destructive,
                      ),
                      _FamilyMetricBox(
                        label: 'Net aile durumu',
                        value: formatMoneyTR(overview.totalBalance),
                        color: amountToKurus(overview.totalBalance) >= 0
                            ? palette.primary
                            : palette.destructive,
                      ),
                      _FamilyMetricBox(
                        label: 'Aylık tekrar yükü',
                        value: formatMoneyTR(overview.totalRecurringMonthly),
                        color: palette.accentForeground,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _buildHighlightsRow(overview, palette),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: () => setState(
                        () => _showDetailedBreakdown = !_showDetailedBreakdown,
                      ),
                      icon: Icon(
                        _showDetailedBreakdown
                            ? Icons.expand_less
                            : Icons.expand_more,
                        size: 18,
                      ),
                      label: Text(
                        _showDetailedBreakdown
                            ? 'Detayı gizle'
                            : 'Kişi detayını aç',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          if (overview != null && _showDetailedBreakdown) ...<Widget>[
            const SizedBox(height: 16),
            _buildDetailedBreakdown(context, overview, palette),
          ],

          const SizedBox(height: 18),

          // Child profiles management
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    const SectionEyebrow('Çocuk profilleri'),
                    if (state.activeProfile != null)
                      TextButton.icon(
                        onPressed: state.clearChildProfileSwitch,
                        icon: const Icon(Icons.undo, size: 16),
                        label: const Text('Ebeveyne dön'),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Aile bireyleri ve profil geçişi',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                if (children.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Henüz çocuk profili eklenmemiş. Aşağıdaki formdan yeni bir çocuk profili oluşturabilirsiniz.',
                      style: TextStyle(
                        fontSize: 13,
                        color: palette.mutedForeground,
                      ),
                    ),
                  )
                else
                  ...children.map((child) {
                    final isCurrentChild =
                        state.activeProfile?.user.id == child.id;
                    final isSwitching = _switchingChildId == child.id;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isCurrentChild
                            ? palette.accent.withValues(alpha: 0.14)
                            : palette.muted.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isCurrentChild
                              ? palette.accent
                              : palette.border,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              CircleAvatar(
                                radius: 18,
                                backgroundColor:
                                    palette.primary.withValues(alpha: 0.15),
                                child: Text(
                                  child.name.characters.first.toUpperCase(),
                                  style: TextStyle(
                                    color: palette.primary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: <Widget>[
                                        Text(
                                          child.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15,
                                          ),
                                        ),
                                        StampLabel(
                                          text: child.age != null
                                              ? '${child.age} yaş · ${child.ageStatus == AgeStatus.minor ? 'Çocuk Modu' : 'Yetişkin'}'
                                              : 'Çocuk',
                                          color:
                                              child.ageStatus == AgeStatus.minor
                                                  ? palette.accentForeground
                                                  : palette.primary,
                                        ),
                                      ],
                                    ),
                                    if (child.birthDate != null)
                                      Text(
                                        'Doğum tarihi: ${formatDateTR(child.birthDate)}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: palette.mutedForeground,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (isCurrentChild) ...<Widget>[
                            const SizedBox(height: 8),
                            Text(
                              'Şu an bu profilde işlem yapıyorsunuz.',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: palette.primary,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              ElevatedButton.icon(
                                onPressed: isSwitching
                                    ? null
                                    : () async {
                                        if (isCurrentChild) {
                                          await state.clearChildProfileSwitch();
                                          return;
                                        }
                                        setState(
                                          () => _switchingChildId = child.id,
                                        );
                                        try {
                                          await state.switchToChildProfile(
                                            child.id,
                                          );
                                        } catch (err) {
                                          setState(
                                            () => _localError = err.toString(),
                                          );
                                        } finally {
                                          if (mounted) {
                                            setState(
                                              () => _switchingChildId = null,
                                            );
                                          }
                                        }
                                      },
                                icon: Icon(
                                  isCurrentChild
                                      ? Icons.undo
                                      : Icons.switch_account_outlined,
                                  size: 16,
                                ),
                                label: Text(
                                  isSwitching
                                      ? 'Geçiliyor…'
                                      : isCurrentChild
                                          ? 'Ebeveyne dön'
                                          : 'Bu profile geç',
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    _openEditChildDialog(context, state, child),
                                icon: const Icon(Icons.edit_outlined, size: 16),
                                label: const Text('Düzenle'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                const Divider(height: 28),
                const SectionEyebrow('Yeni çocuk profili ekle'),
                const SizedBox(height: 10),
                TextField(
                  controller: _childNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Çocuğun adı',
                    hintText: 'Örn. Elif Yılmaz',
                  ),
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: _pickBirthDate,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Doğum tarihi (18 yaş altı Çocuk Modu açar)',
                      suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                    ),
                    child: Text(
                      _childBirthDate != null
                          ? formatDateTR(toDateInputString(_childBirthDate!))
                          : 'Doğum tarihi seçin',
                      style: TextStyle(
                        color: _childBirthDate != null
                            ? palette.foreground
                            : palette.mutedForeground,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<FinanceLevel>(
                  initialValue: _childFinanceLevel,
                  decoration: const InputDecoration(
                    labelText: 'Finans anlatım seviyesi',
                  ),
                  items: FinanceLevel.values
                      .map(
                        (lvl) => DropdownMenuItem<FinanceLevel>(
                          value: lvl,
                          child: Text(lvl.labelTR),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _childFinanceLevel = val);
                    }
                  },
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed:
                        _submittingChild ? null : () => _createChild(state),
                    icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                    label: Text(
                      _submittingChild
                          ? 'Oluşturuluyor…'
                          : 'Çocuk profili oluştur',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHighlightsRow(
    FamilyOverview overview,
    LedgerPalette palette,
  ) {
    if (overview.members.isEmpty) return const SizedBox.shrink();

    FamilyMemberFinance? topEarner;
    FamilyMemberFinance? topSpender;
    FamilyMemberFinance? topSaver;

    for (final m in overview.members) {
      if (topEarner == null ||
          amountToKurus(m.income) > amountToKurus(topEarner.income)) {
        topEarner = m;
      }
      if (topSpender == null ||
          amountToKurus(m.expense) > amountToKurus(topSpender.expense)) {
        topSpender = m;
      }
      if (topSaver == null ||
          amountToKurus(m.balance) > amountToKurus(topSaver.balance)) {
        topSaver = m;
      }
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        if (topEarner != null && amountToKurus(topEarner.income) > 0)
          StampLabel(
            text:
                'En yüksek gelir: ${topEarner.name} (${formatMoneyTR(topEarner.income)})',
            color: palette.primary,
          ),
        if (topSpender != null && amountToKurus(topSpender.expense) > 0)
          StampLabel(
            text:
                'En yüksek gider: ${topSpender.name} (${formatMoneyTR(topSpender.expense)})',
            color: palette.destructive,
          ),
        if (topSaver != null && amountToKurus(topSaver.balance) > 0)
          StampLabel(
            text:
                'En çok biriktiren: ${topSaver.name} (${formatMoneyTR(topSaver.balance)})',
            color: palette.accentForeground,
          ),
      ],
    );
  }

  Widget _buildDetailedBreakdown(
    BuildContext context,
    FamilyOverview overview,
    LedgerPalette palette,
  ) {
    final slices = <DonutChartSlice>[];
    for (int i = 0; i < overview.members.length; i++) {
      final m = overview.members[i];
      final val = amountToKurus(m.expense).toDouble() / 100.0;
      if (val > 0) {
        slices.add(
          DonutChartSlice(
            label: m.name,
            value: val,
            color: palette.chartPalette[i % palette.chartPalette.length],
            formattedValue: formatMoneyTR(m.expense),
          ),
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (slices.isNotEmpty)
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const SectionEyebrow('Aile gider payı (bu ay)'),
                const SizedBox(height: 12),
                InteractiveDonutChart(
                  slices: slices,
                  centerTitle: 'Aile gideri',
                  centerValue: formatMoneyTR(overview.totalExpense),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        ...overview.members.map((member) {
          final netKurus = amountToKurus(member.balance);
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: LedgerSheet(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        member.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      StampLabel(
                        text: member.role == UserRole.parent
                            ? 'Ebeveyn'
                            : 'Çocuk',
                        color: member.role == UserRole.parent
                            ? palette.primary
                            : palette.accentForeground,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 14,
                    runSpacing: 8,
                    children: <Widget>[
                      _MiniStat(
                        label: 'Gelir',
                        value: formatMoneyTR(member.income),
                        color: palette.primary,
                      ),
                      _MiniStat(
                        label: 'Gider',
                        value: formatMoneyTR(member.expense),
                        color: palette.destructive,
                      ),
                      _MiniStat(
                        label: 'Net',
                        value: formatKurus(netKurus),
                        color: netKurus >= 0
                            ? palette.primary
                            : palette.destructive,
                      ),
                      _MiniStat(
                        label: 'Aylık tekrar',
                        value: formatMoneyTR(member.recurringMonthly),
                        color: palette.accentForeground,
                      ),
                    ],
                  ),
                  if (member.categoryBreakdown.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(
                      'Bu ay en çok harcanan kategoriler:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: palette.mutedForeground,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: member.categoryBreakdown
                          .take(3)
                          .map(
                            (cat) => StampLabel(
                              text:
                                  '${cat.categoryName}: ${formatMoneyTR(cat.amount)}',
                              color: palette.foreground,
                            ),
                          )
                          .toList(),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(
                    'Toplam işlem: ${member.transactionCount} · Fiş tarama: ${member.receiptTransactionCount} · Tekrarlayan: ${member.recurringCount}',
                    style: TextStyle(
                      fontSize: 11,
                      color: palette.mutedForeground,
                    ),
                  ),
                  if (member.latestTransactionMerchant != null &&
                      member.latestTransactionAmount != null) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      'Son hareket: ${member.latestTransactionMerchant} (${formatMoneyTR(member.latestTransactionAmount)} · ${formatDateTR(member.latestTransactionAt)})',
                      style: TextStyle(
                        fontSize: 11,
                        color: palette.mutedForeground,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _FamilyMetricBox extends StatelessWidget {
  const _FamilyMetricBox({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: palette.muted.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(fontSize: 11, color: palette.mutedForeground),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontFamily: 'monospace',
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(fontSize: 11, color: palette.mutedForeground),
        ),
        Text(
          value,
          style: TextStyle(
            fontFamily: 'monospace',
            fontWeight: FontWeight.w800,
            fontSize: 13,
            color: color,
          ),
        ),
      ],
    );
  }
}
