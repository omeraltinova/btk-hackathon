import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/auth_store.dart';
import '../core/formatters.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import 'shell.dart';

/// Child-profile management + family finance overview.
/// Web parity: `FamilyClient`. All calls use the parent token.
class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  bool _loading = true;
  String? _error;
  List<FamilyMember> _members = [];
  FamilyOverview? _overview;
  final Set<String> _detailsOpen = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final auth = context.read<AuthStore>();
    try {
      final results = await Future.wait<dynamic>([
        auth.guard(() => auth.parentApi.family()),
        auth.guard(() => auth.parentApi.familyOverview()),
      ]);
      if (!mounted) return;
      setState(() {
        _members = results[0] as List<FamilyMember>;
        _overview = results[1] as FamilyOverview;
        _loading = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _switchTo(FamilyMember child) async {
    try {
      await context.read<AuthStore>().switchToChild(child.id);
      if (mounted) {
        showSnack(context, '${child.name} profiline geçildi.');
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } on ApiError catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _deleteChild(FamilyMember child) async {
    final auth = context.read<AuthStore>();
    final confirmed = await confirmDelete(
      context,
      title: 'Çocuk profili silinsin mi?',
      body: '${child.name} ve tüm verileri silinecek.',
    );
    if (!confirmed || !mounted) return;
    try {
      await auth.parentApi.deleteChild(child.id);
      await auth.clearActiveProfileIf(child.id);
      await _load();
    } on ApiError catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const CkAppBar(title: 'Aile'),
      body: _loading
          ? const LoadingView(label: 'Aile yükleniyor…')
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      LedgerCard(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            const StampLabel(
                                text: 'Aile',
                                icon: Icons
                                    .family_restroom_outlined),
                            const SizedBox(height: 8),
                            Text(
                              'Herkes kendi verisini görür',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                      fontWeight:
                                          FontWeight.w800),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Ebeveyn ailenin tümünü görür; çocuk yalnız kendi harcamalarını, hedeflerini ve sohbetlerini görür. Koç da bu sınıra uyar.',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_overview != null)
                        _OverviewCard(
                          overview: _overview!,
                          detailsOpen: _detailsOpen,
                          onToggleDetails: (id) => setState(() {
                            if (_detailsOpen.contains(id)) {
                              _detailsOpen.remove(id);
                            } else {
                              _detailsOpen.add(id);
                            }
                          }),
                        ),
                      const SizedBox(height: 12),
                      _AddChildCard(onSaved: _load),
                      const SizedBox(height: 12),
                      SectionTitle(
                        eyebrow: 'Profiller',
                        title: '${_members.length} üye',
                      ),
                      const SizedBox(height: 8),
                      for (final member in _members)
                        _MemberTile(
                          member: member,
                          onSwitch: member.role == 'child'
                              ? () => _switchTo(member)
                              : null,
                          onEdit: member.role == 'child'
                              ? () => showDialog<void>(
                                    context: context,
                                    builder: (_) =>
                                        _EditChildDialog(
                                      child: member,
                                      onSaved: _load,
                                    ),
                                  )
                              : null,
                          onDelete: member.role == 'child'
                              ? () => _deleteChild(member)
                              : null,
                        ),
                    ],
                  ),
                ),
    );
  }
}

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({
    required this.overview,
    required this.detailsOpen,
    required this.onToggleDetails,
  });

  final FamilyOverview overview;
  final Set<String> detailsOpen;
  final void Function(String userId) onToggleDetails;

  @override
  Widget build(BuildContext context) {
    final members = overview.members;
    FamilyMemberFinance? topIncome;
    FamilyMemberFinance? topExpense;
    FamilyMemberFinance? topSaver;
    for (final member in members) {
      if (topIncome == null ||
          amountToKurus(member.income) >
              amountToKurus(topIncome.income)) {
        topIncome = member;
      }
      if (topExpense == null ||
          amountToKurus(member.expense) >
              amountToKurus(topExpense.expense)) {
        topExpense = member;
      }
      if (topSaver == null ||
          amountToKurus(member.balance) >
              amountToKurus(topSaver.balance)) {
        topSaver = member;
      }
    }
    final maxExpense = members.isEmpty
        ? 1
        : members
            .map((m) => amountToKurus(m.expense))
            .reduce((a, b) => a > b ? a : b)
            .clamp(1, 1 << 62);
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle(
              eyebrow: 'Bu ay', title: 'Aile özeti'),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.6,
            children: [
              StatTile(
                  label: 'Toplam gelir',
                  value: formatAmount(overview.totalIncome)),
              StatTile(
                  label: 'Toplam gider',
                  value: formatAmount(overview.totalExpense)),
              StatTile(
                  label: 'Toplam bakiye',
                  value: formatAmount(overview.totalBalance),
                  accent: true),
              StatTile(
                  label: 'Tekrarlayan (aylık)',
                  value: formatAmount(
                      overview.totalRecurringMonthly)),
            ],
          ),
          if (topIncome != null) ...[
            const SizedBox(height: 8),
            Text('En çok gelir: ${topIncome.name} — ${formatAmount(topIncome.income)}'),
            Text(
                'En çok gider: ${topExpense!.name} — ${formatAmount(topExpense.expense)}'),
            Text(
                'En çok biriktiren: ${topSaver!.name} — ${formatAmount(topSaver.balance)}'),
          ],
          const SizedBox(height: 12),
          for (final member in members) ...[
            InkWell(
              onTap: () => onToggleDetails(member.userId),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(member.name,
                              style: const TextStyle(
                                  fontWeight:
                                      FontWeight.w700)),
                        ),
                        Text(
                          formatAmount(member.balance),
                          style: const TextStyle(
                              fontWeight:
                                  FontWeight.w800),
                        ),
                        Icon(
                          detailsOpen
                                  .contains(member.userId)
                              ? Icons.expand_less
                              : Icons.expand_more,
                          size: 18,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    RoundedProgressBar(
                      value: amountToKurus(member.expense) /
                          maxExpense,
                      height: 8,
                    ),
                    if (detailsOpen
                        .contains(member.userId)) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Gelir: ${formatAmount(member.income)} · Gider: ${formatAmount(member.expense)}',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall,
                      ),
                      Text(
                        'Gider payı: %${member.expenseSharePercent.replaceAll('.', ',')} · ${member.transactionCount} işlem (${member.receiptTransactionCount} fiş)',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall,
                      ),
                      Text(
                        'Tekrarlayan: ${formatAmount(member.recurringMonthly)} (${member.recurringCount} kayıt)',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall,
                      ),
                      if (member.latestTransactionAt !=
                          null)
                        Text(
                          'Son işlem: ${member.latestTransactionMerchant ?? ''} ${member.latestTransactionAmount == null ? '' : formatAmount(member.latestTransactionAmount!)} · ${formatDateTR(member.latestTransactionAt!)}',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall,
                        ),
                      for (final entry
                          in member.categoryBreakdown)
                        Text(
                          '• ${entry.categoryName}: ${formatAmount(entry.amount)}',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall,
                        ),
                    ],
                  ],
                ),
              ),
            ),
            const Divider(height: 8),
          ],
        ],
      ),
    );
  }
}

class _AddChildCard extends StatefulWidget {
  const _AddChildCard({required this.onSaved});

  final Future<void> Function() onSaved;

  @override
  State<_AddChildCard> createState() => _AddChildCardState();
}

class _AddChildCardState extends State<_AddChildCard> {
  final _name = TextEditingController();
  DateTime? _birthDate;
  String _level = 'child';
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  int? get _age {
    final birth = _birthDate;
    if (birth == null) return null;
    final now = DateTime.now();
    var age = now.year - birth.year;
    if (now.month < birth.month ||
        (now.month == birth.month && now.day < birth.day)) {
      age--;
    }
    return age;
  }

  Future<void> _submit() async {
    if (_name.text.trim().length < 2) {
      showSnack(context, 'Adı yaz (en az 2 harf).',
          error: true);
      return;
    }
    if (_birthDate == null) {
      showSnack(context, 'Doğum tarihini seç.',
          error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await context.read<AuthStore>().parentApi.createChild({
        'name': _name.text.trim(),
        'birth_date':
            '${_birthDate!.year}-${_birthDate!.month.toString().padLeft(2, '0')}-${_birthDate!.day.toString().padLeft(2, '0')}',
        'finance_level': _level,
      });
      if (mounted) {
        showSnack(context, 'Çocuk profili oluşturuldu.');
        _name.clear();
        setState(() => _birthDate = null);
      }
      await widget.onSaved();
    } on ApiError catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final age = _age;
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle(
              eyebrow: 'Yeni profil',
              title: 'Çocuk ekle'),
          const SizedBox(height: 10),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Ad soyad',
              prefixIcon: Icon(Icons.face_outlined),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: DateTime.now().subtract(
                    const Duration(days: 365 * 12)),
                firstDate: DateTime(1950),
                lastDate: DateTime.now(),
                helpText: 'Doğum tarihi',
              );
              if (picked == null) return;
              setState(() {
                _birthDate = picked;
                // Auto-suggest finance level by age (web behavior).
                final now = DateTime.now();
                var computed = now.year - picked.year;
                if (now.month < picked.month ||
                    (now.month == picked.month &&
                        now.day < picked.day)) {
                  computed--;
                }
                _level = computed < 13
                    ? 'child'
                    : computed < 18
                        ? 'beginner'
                        : 'intermediate';
              });
            },
            icon: const Icon(Icons.cake_outlined),
            label: Text(_birthDate == null
                ? 'Doğum tarihi seç'
                : 'Doğum: ${formatPickedDate(_birthDate!)}${age != null ? ' ($age yaş)' : ''}'),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _level,
            decoration: const InputDecoration(
              labelText: 'Finans seviyesi',
              prefixIcon: Icon(Icons.school_outlined),
            ),
            items: const [
              DropdownMenuItem(
                  value: 'child', child: Text('Çocuk')),
              DropdownMenuItem(
                  value: 'beginner',
                  child: Text('Başlangıç')),
              DropdownMenuItem(
                  value: 'intermediate',
                  child: Text('Orta')),
              DropdownMenuItem(
                  value: 'advanced', child: Text('İleri')),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _level = value);
            },
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2))
                : const Text('Çocuğu ekle'),
          ),
        ],
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({
    required this.member,
    required this.onSwitch,
    required this.onEdit,
    required this.onDelete,
  });

  final FamilyMember member;
  final VoidCallback? onSwitch;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthStore>();
    final active = auth.activeProfile?.id == member.id;
    final isParent = member.role == 'parent';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: active
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.secondary,
          child: Text(
            member.name.isNotEmpty
                ? member.name[0].toUpperCase()
                : '?',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: active
                  ? Theme.of(context).colorScheme.onPrimary
                  : Theme.of(context)
                      .colorScheme
                      .onSecondary,
            ),
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(member.name,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700)),
            ),
            if (active)
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .tertiary
                      .withValues(alpha: 0.3),
                  borderRadius:
                      BorderRadius.circular(999),
                ),
                child: const Text('Aktif',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800)),
              ),
          ],
        ),
        subtitle: Text(
          '${isParent ? 'Ebeveyn' : 'Çocuk'}${member.age != null ? ' · ${member.age} yaş' : ''}',
        ),
        trailing: isParent
            ? (active
                ? null
                : TextButton(
                    onPressed: () =>
                        auth.clearActiveProfile(),
                    child: const Text('Ebeveyne dön'),
                  ))
            : PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'switch') onSwitch?.call();
                  if (value == 'back') {
                    auth.clearActiveProfile();
                  }
                  if (value == 'edit') onEdit?.call();
                  if (value == 'delete') onDelete?.call();
                },
                itemBuilder: (_) => [
                  if (!active)
                    const PopupMenuItem(
                        value: 'switch',
                        child: Text('Bu profile geç')),
                  if (active)
                    const PopupMenuItem(
                        value: 'back',
                        child: Text('Ebeveyne dön')),
                  const PopupMenuItem(
                      value: 'edit',
                      child: Text('Düzenle')),
                  const PopupMenuItem(
                      value: 'delete',
                      child: Text('Sil')),
                ],
              ),
      ),
    );
  }
}

class _EditChildDialog extends StatefulWidget {
  const _EditChildDialog({required this.child, required this.onSaved});

  final FamilyMember child;
  final Future<void> Function() onSaved;

  @override
  State<_EditChildDialog> createState() => _EditChildDialogState();
}

class _EditChildDialogState extends State<_EditChildDialog> {
  late final TextEditingController _name;
  late String _level;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.child.name);
    _level = widget.child.financeLevel;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().length < 2) {
      showSnack(context, 'Adı kontrol eder misin?',
          error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await context
          .read<AuthStore>()
          .parentApi
          .updateChild(widget.child.id, {
        'name': _name.text.trim(),
        'finance_level': _level,
      });
      await widget.onSaved();
      if (mounted) Navigator.of(context).pop();
    } on ApiError catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Çocuğu düzenle'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            decoration:
                const InputDecoration(labelText: 'Ad soyad'),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _level,
            decoration: const InputDecoration(
                labelText: 'Finans seviyesi'),
            items: const [
              DropdownMenuItem(
                  value: 'child', child: Text('Çocuk')),
              DropdownMenuItem(
                  value: 'beginner',
                  child: Text('Başlangıç')),
              DropdownMenuItem(
                  value: 'intermediate',
                  child: Text('Orta')),
              DropdownMenuItem(
                  value: 'advanced', child: Text('İleri')),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _level = value);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: const Text('Kaydet'),
        ),
      ],
    );
  }
}
