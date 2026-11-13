// ignore_for_file: use_build_context_synchronously

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/format/tl_format.dart';
import '../../core/theme/app_palette.dart';
import '../../models/family.dart';
import '../../state/app_state.dart';
import '../../widgets/charts.dart';
import '../../widgets/forms.dart';
import '../../widgets/ledger.dart';

class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  bool _loading = true;
  String? _error;
  List<FamilyMember> _members = const [];
  FamilyOverview? _overview;
  bool _detailsOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    final state = context.read<AppState>();
    if (!state.canManageFamily) {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final membersFuture = state.api.family();
      final overviewFuture = state.api.familyOverview();
      final members = await membersFuture;
      final overview = await overviewFuture;
      if (!mounted) return;
      setState(() {
        _members = members;
        _overview = overview;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Aile bilgileri yüklenemedi.';
        _loading = false;
      });
    }
  }

  Future<void> _addChild() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: const _ChildFormSheet(),
      ),
    );
    if (created == true && mounted) {
      showAppSnack(context, 'Aile üyesi profili eklendi.');
      context.read<RefreshBus>().bump();
      await _load();
    }
  }

  Future<void> _editChild(FamilyMember member) async {
    final updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: _ChildFormSheet(member: member),
      ),
    );
    if (updated == true && mounted) {
      showAppSnack(context, 'Profil güncellendi.');
      context.read<RefreshBus>().bump();
      await _load();
    }
  }

  Future<void> _deleteChild(FamilyMember member) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Aileden kaldır',
      message:
          '${member.user.name} profilini aileden kaldırmak istiyor musun? Bu profile bağlı kayıtlar da silinir.',
      confirmLabel: 'Kaldır',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      final state = context.read<AppState>();
      await state.api.deleteChild(member.user.id);
      if (state.activeUser?.id == member.user.id) {
        await state.clearActiveProfile();
      }
      if (!mounted) return;
      showAppSnack(context, 'Profil aileden kaldırıldı.');
      context.read<RefreshBus>().bump();
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message);
    }
  }

  Future<void> _switchTo(FamilyMember member) async {
    try {
      await context.read<AppState>().switchProfile(member.user.id);
      if (!mounted) return;
      showAppSnack(context, '${member.user.name} profiline geçildi.');
      Navigator.of(context).maybePop();
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final palette = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Aile'),
        actions: [
          if (state.canManageFamily)
            IconButton(
              tooltip: 'Yenile',
              onPressed: _load,
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: LedgerBackground(
        child: !state.canManageFamily
            ? const EmptyState(
                title: 'Aile modu kapalı',
                message: 'Aile yönetimi için ebeveyn hesabı gerekir. Bireysel ve çocuk hesaplar yalnızca kendi verisini görür.',
                icon: Icons.lock_outline,
              )
            : _loading
            ? const LoadingBlock(label: 'Aile defteri açılıyor...')
            : _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: ErrorNote(_error!, onRetry: _load),
                ),
              )
            : RefreshIndicator(
                onRefresh: _load,
                color: palette.primary,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
                  children: [
                    const StampLabel('Aile modu', icon: Icons.groups_outlined),
                    const SizedBox(height: 8),
                    Text(
                      'Aynı evde farklı finans dili.',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Çocuk kendi kayıtlarını görür; ebeveyn aile toplamını yönetir.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    if (_overview != null) _buildOverview(),
                    const SizedBox(height: 12),
                    _buildAddChild(),
                    const SizedBox(height: 14),
                    SectionHeader(
                      eyebrow: 'Profiller',
                      title: 'Aile üyeleri',
                      trailing: StatusPill(
                        label: '${_members.length}',
                        color: palette.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ..._members.map((member) => _buildMember(member, state)),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildOverview() {
    final overview = _overview!;
    final palette = AppPalette.of(context);
    final members = overview.members;
    final topIncome = members.isEmpty
        ? null
        : members.reduce(
            (a, b) =>
                TlFormat.parseKurus(a.income) >= TlFormat.parseKurus(b.income)
                ? a
                : b,
          );
    final topExpense = members.isEmpty
        ? null
        : members.reduce(
            (a, b) =>
                TlFormat.parseKurus(a.expense) >= TlFormat.parseKurus(b.expense)
                ? a
                : b,
          );
    final topSaver = members.isEmpty
        ? null
        : members.reduce(
            (a, b) =>
                TlFormat.parseKurus(a.balance) >= TlFormat.parseKurus(b.balance)
                ? a
                : b,
          );
    final totalExpense = TlFormat.parseKurus(overview.totalExpense);
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            eyebrow: 'Ebeveyn görünümü',
            title: 'Aile finans özeti',
            trailing: OutlinedButton(
              onPressed: () => setState(() => _detailsOpen = !_detailsOpen),
              child: Text(_detailsOpen ? 'Detayı gizle' : 'Kişi detayını aç'),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: EnvelopeCard(
                  label: 'Aile geliri',
                  value: TlFormat.money(overview.totalIncome),
                  icon: Icons.south_west,
                  tone: EnvelopeTone.savings,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: EnvelopeCard(
                  label: 'Aile gideri',
                  value: TlFormat.money(overview.totalExpense),
                  icon: Icons.north_east,
                  tone: EnvelopeTone.accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: EnvelopeCard(
                  label: 'Net aile durumu',
                  value: TlFormat.money(overview.totalBalance),
                  icon: Icons.account_balance_wallet_outlined,
                  tone: EnvelopeTone.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: EnvelopeCard(
                  label: 'Aylık tekrar',
                  value: TlFormat.money(overview.totalRecurringMonthly),
                  icon: Icons.repeat,
                  tone: EnvelopeTone.neutral,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _Highlight(
                  label: 'En yüksek gelir',
                  name: topIncome?.name,
                  amount: topIncome?.income,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Highlight(
                  label: 'En yüksek gider',
                  name: topExpense?.name,
                  amount: topExpense?.expense,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Highlight(
                  label: 'En çok biriktiren',
                  name: topSaver?.name,
                  amount: topSaver?.balance,
                ),
              ),
            ],
          ),
          if (_detailsOpen) ...[
            const SizedBox(height: 12),
            Text(
              'Gelir/gider karşılaştırması',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            ...members.map(
              (member) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      member.name,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const SizedBox(height: 3),
                    ComparisonBars(
                      leftLabel: 'Gelir',
                      leftValue: double.tryParse(member.income) ?? 0,
                      rightLabel: 'Gider',
                      rightValue: double.tryParse(member.expense) ?? 0,
                      leftColor: palette.savings,
                      rightColor: palette.warning,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Gider dağılımı',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            DonutChart(
              slices: members
                  .map(
                    (member) => ChartSlice(
                      label: member.name,
                      value: double.tryParse(member.expense) ?? 0,
                      formatted: TlFormat.money(member.expense),
                    ),
                  )
                  .toList(),
              centerLabel: 'Aile gideri',
              centerValue: TlFormat.moneyFromKurus(totalExpense),
              height: 170,
            ),
            const SizedBox(height: 8),
            Text(
              'Üye bazında en yüksek kategoriler',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 4),
            ...members.map(
              (member) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      member.name,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const SizedBox(height: 3),
                    SimpleBarChart(
                      horizontal: true,
                      slices: member.categoryBreakdown
                          .map(
                            (category) => ChartSlice(
                              label: category.categoryName,
                              value: double.tryParse(category.amount) ?? 0,
                              formatted: TlFormat.money(category.amount),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAddChild() {
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            eyebrow: 'Çocuk profili',
            title: 'Yeni profil ekle',
            subtitle:
                'Doğum tarihi yaşı ve çocuk lite modunu otomatik belirler.',
          ),
          const SizedBox(height: 10),
          PrimaryButton(
            label: 'Aile üyesi ekle',
            icon: Icons.person_add_alt_1,
            onPressed: _addChild,
          ),
        ],
      ),
    );
  }

  Widget _buildMember(FamilyMember member, AppState state) {
    final palette = AppPalette.of(context);
    final overviewMember = _overview?.members
        .where((m) => m.userId == member.user.id)
        .firstOrNull;
    final isActive = state.activeUser?.id == member.user.id;
    final isParent = member.user.role == 'parent';
    final color = isParent ? palette.primary : palette.accent;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isActive
            ? palette.secondary.withValues(alpha: 0.5)
            : palette.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isActive ? palette.primary : palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StatusPill(label: isParent ? 'Ebeveyn' : 'Çocuk', color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  member.user.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              if (isActive)
                const StatusPill(label: 'Aktif profil', color: Colors.green),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${member.user.age == null ? 'Yaş bilinmiyor' : '${member.user.age} yaş'} · '
            '${member.user.ageStatus == 'minor' ? '18 yaş altı' : 'Yetişkin'} · '
            '${member.user.financeLevelLabel}',
            style: Theme.of(context).textTheme.labelSmall,
          ),
          if (overviewMember != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: _Metric(
                    label: 'Gelir',
                    value: TlFormat.money(overviewMember.income),
                    color: palette.savings,
                  ),
                ),
                Expanded(
                  child: _Metric(
                    label: 'Gider',
                    value: TlFormat.money(overviewMember.expense),
                    color: palette.warning,
                  ),
                ),
                Expanded(
                  child: _Metric(
                    label: 'Net',
                    value: TlFormat.money(overviewMember.balance),
                    color: palette.foreground,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${overviewMember.transactionCount} işlem · '
              '${overviewMember.recurringCount} aktif tekrar · '
              '${overviewMember.receiptTransactionCount} fiş · '
              'gider payı %${overviewMember.expenseSharePercent.replaceAll('.', ',')}',
              style: Theme.of(context).textTheme.labelSmall,
            ),
            if (overviewMember.latestTransactionAt != null)
              Text(
                'Son hareket: ${overviewMember.latestTransactionMerchant ?? 'İsimsiz'} · '
                '${TlFormat.date(overviewMember.latestTransactionAt)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall,
              ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              if (!isParent) ...[
                TextButton.icon(
                  onPressed: () => _editChild(member),
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: const Text('Düzenle'),
                ),
                TextButton.icon(
                  onPressed: () => _deleteChild(member),
                  icon: Icon(
                    Icons.person_remove_outlined,
                    size: 15,
                    color: palette.destructive,
                  ),
                  label: Text(
                    'Kaldır',
                    style: TextStyle(color: palette.destructive),
                  ),
                ),
              ],
              const Spacer(),
              if (isParent)
                state.hasActiveChildProfile
                    ? FilledButton(
                        onPressed: () async {
                          await state.clearActiveProfile();
                          if (context.mounted) {
                            showAppSnack(context, 'Ebeveyn profiline dönüldü.');
                            await _load();
                          }
                        },
                        child: const Text('Ebeveyne dön'),
                      )
                    : Text(
                        'Bu profilde aktifsin',
                        style: Theme.of(context).textTheme.labelSmall,
                      )
              else if (!isActive)
                FilledButton(
                  onPressed: () => _switchTo(member),
                  child: const Text('Bu profile geç'),
                )
              else
                Text(
                  'Bu profilde aktifsin',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Highlight extends StatelessWidget {
  const _Highlight({required this.label, this.name, this.amount});

  final String label;
  final String? name;
  final String? amount;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: palette.muted.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 2),
          Text(
            name ?? 'Veri yok',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontSize: 12),
          ),
          if (amount != null)
            Text(
              TlFormat.money(amount),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall,
            ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelSmall),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(color: color, fontSize: 12),
          ),
        ),
      ],
    );
  }
}

class _ChildFormSheet extends StatefulWidget {
  const _ChildFormSheet({this.member});

  final FamilyMember? member;

  @override
  State<_ChildFormSheet> createState() => _ChildFormSheetState();
}

class _ChildFormSheetState extends State<_ChildFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  DateTime _birthDate = DateTime(2014, 9, 5);
  String _financeLevel = 'child';
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.member?.user.name ?? '');
    final birth = TlFormat.parseDateTime(widget.member?.user.birthDate);
    if (birth != null) _birthDate = birth;
    _financeLevel = widget.member?.user.financeLevel ?? 'child';
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  int get _age {
    final now = TlFormat.nowIstanbul();
    var age = now.year - _birthDate.year;
    if (now.month < _birthDate.month ||
        (now.month == _birthDate.month && now.day < _birthDate.day)) {
      age--;
    }
    return age;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final state = context.read<AppState>();
      if (widget.member == null) {
        await state.api.createChild(
          ChildCreateInput(
            name: _name.text.trim(),
            birthDate: TlFormat.toApiDate(_birthDate),
            financeLevel: _financeLevel,
          ),
        );
      } else {
        await state.api.updateChild(widget.member!.user.id, {
          'name': _name.text.trim(),
          'birth_date': TlFormat.toApiDate(_birthDate),
          'finance_level': _financeLevel,
        });
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _saving = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Profil kaydedilemedi, tekrar dener misin?';
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 22),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.member == null ? 'Yeni aile üyesi' : 'Profili düzenle',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 2),
              Text(
                'Çocuk profilleri kendi şifresiyle giriş yapmaz; ebeveyn aile ekranından yönetir.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _name,
                label: 'Ad',
                prefixIcon: Icons.person_outline,
                validator: (value) => (value == null || value.trim().length < 2)
                    ? 'Aile üyesinin adı gerekli.'
                    : null,
              ),
              const FieldGap(),
              DateField(
                value: _birthDate,
                label: 'Doğum tarihi',
                lastDate: TlFormat.nowIstanbul(),
                onChanged: (value) => setState(() {
                  _birthDate = value;
                  _financeLevel = _age < 18 ? 'child' : 'beginner';
                }),
              ),
              const SizedBox(height: 4),
              Text(
                '$_age yaş · ${_age < 18 ? '18 yaş altı — çocuk lite mod' : 'Yetişkin çocuk — klasik arayüz'}',
                style: Theme.of(context).textTheme.labelSmall,
              ),
              const FieldGap(),
              DropdownButtonFormField<String>(
                initialValue: _financeLevel,
                decoration: const InputDecoration(labelText: 'Koç dili'),
                items: const [
                  DropdownMenuItem(
                    value: 'child',
                    child: Text('Çocuk koç dili'),
                  ),
                  DropdownMenuItem(value: 'beginner', child: Text('Başlangıç')),
                  DropdownMenuItem(value: 'intermediate', child: Text('Orta')),
                  DropdownMenuItem(value: 'advanced', child: Text('İleri')),
                ],
                onChanged: (value) =>
                    setState(() => _financeLevel = value ?? 'child'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                ErrorNote(_error!),
              ],
              const SizedBox(height: 14),
              PrimaryButton(
                label: _saving
                    ? 'Kaydediliyor...'
                    : widget.member == null
                    ? 'Aile üyesi ekle'
                    : 'Değişiklikleri kaydet',
                loading: _saving,
                icon: Icons.save_outlined,
                onPressed: _submit,
              ),
              if (widget.member != null) ...[
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    'Aileden kaldırmak için profil kartındaki Kaldır’ı kullan.',
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: palette.mutedForeground),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
