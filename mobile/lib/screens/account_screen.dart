import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../widgets/ledger_widgets.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _currentPasswordCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  DateTime? _birthDate;
  FinanceLevel _financeLevel = FinanceLevel.beginner;

  bool _initializedForUser = false;
  String? _initializedUserId;
  bool _savingProfile = false;
  bool _exportingZip = false;
  String? _forgettingKey;
  String? _errorMsg;
  String? _successMsg;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppStateScope.of(context);
    if (state.memoryEntries.isEmpty) {
      state.loadMemoryEntries();
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _currentPasswordCtrl.dispose();
    _newPasswordCtrl.dispose();
    super.dispose();
  }

  void _syncWithUser(AuthUser? user) {
    if (user == null) return;
    if (_initializedForUser && _initializedUserId == user.id) return;
    _initializedForUser = true;
    _initializedUserId = user.id;
    _nameCtrl.text = user.name;
    _emailCtrl.text = user.email;
    _birthDate = user.birthDate != null
        ? DateTime.tryParse(user.birthDate!)
        : null;
    _financeLevel = user.financeLevel;
  }

  Future<void> _saveProfile(AppState state) async {
    final name = _nameCtrl.text.trim();
    if (name.length < 2) {
      setState(() => _errorMsg = 'Ad Soyad en az 2 karakter olmalıdır.');
      return;
    }
    setState(() {
      _savingProfile = true;
      _errorMsg = null;
      _successMsg = null;
    });
    try {
      final payload = <String, dynamic>{
        'name': name,
        if (_emailCtrl.text.trim().isNotEmpty) 'email': _emailCtrl.text.trim(),
        if (_birthDate != null) 'birth_date': toDateInputString(_birthDate!),
        'finance_level': _financeLevel.value,
        if (_currentPasswordCtrl.text.isNotEmpty)
          'current_password': _currentPasswordCtrl.text,
        if (_newPasswordCtrl.text.isNotEmpty)
          'new_password': _newPasswordCtrl.text,
      };
      await state.updateMyAccount(payload);
      _currentPasswordCtrl.clear();
      _newPasswordCtrl.clear();
      setState(() => _successMsg = 'Profil bilgileriniz güncellendi.');
    } catch (err) {
      setState(() => _errorMsg = err.toString());
    } finally {
      if (mounted) {
        setState(() => _savingProfile = false);
      }
    }
  }

  Future<void> _exportAllData(AppState state) async {
    setState(() {
      _exportingZip = true;
      _errorMsg = null;
      _successMsg = null;
    });
    try {
      final bytes = await state.api.downloadBytes('/api/exports/all.zip');
      final kb = (bytes.length / 1024).toStringAsFixed(1);
      setState(() {
        _successMsg =
            'cuzdan_kocu_verilerim.zip hazırlandı ($kb KB). Tüm işlem, hedef ve hafıza kayıtlarınız dışa aktarıldı.';
      });
    } catch (err) {
      setState(() => _errorMsg = err.toString());
    } finally {
      if (mounted) {
        setState(() => _exportingZip = false);
      }
    }
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    AppState state,
  ) async {
    final pwdCtrl = TextEditingController();
    bool deleting = false;
    String? dialogErr;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final palette = LedgerPalette.of(ctx);
          return AlertDialog(
            title: const Text('Hesabı kalıcı olarak sil'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (dialogErr != null) ...<Widget>[
                  ErrorBanner(message: dialogErr!),
                  const SizedBox(height: 10),
                ],
                const Text(
                  'Hesabınızı, bağlı çocuk profillerinizi, tüm gelir-gider kayıtlarınızı ve koç hafızasını kalıcı olarak silmek istediğinize emin misiniz? Bu işlem geri alınamaz.',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: pwdCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Onay için mevcut şifreniz',
                  ),
                ),
              ],
            ),
            actions: <Widget>[
              TextButton(
                onPressed: deleting ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Vazgeç'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: palette.destructive,
                  foregroundColor: Colors.white,
                ),
                onPressed: deleting
                    ? null
                    : () async {
                        setDialogState(() => deleting = true);
                        try {
                          await state.deleteMyAccount(
                            currentPassword: pwdCtrl.text,
                          );
                          if (ctx.mounted) {
                            Navigator.of(ctx).pop();
                          }
                        } catch (err) {
                          setDialogState(() {
                            deleting = false;
                            dialogErr = err.toString();
                          });
                        }
                      },
                child: Text(deleting ? 'Siliniyor…' : 'Evet, hesabımı sil'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openApiUrlDialog(BuildContext context, AppState state) async {
    final ctrl = TextEditingController(text: state.api.baseUrl);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sunucu adresi (API)'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Backend URL',
            hintText: 'http://127.0.0.1:8000',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Vazgeç'),
          ),
          ElevatedButton(
            onPressed: () async {
              await state.updateApiBaseUrl(ctrl.text);
              if (ctx.mounted) {
                Navigator.of(ctx).pop();
              }
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final palette = LedgerPalette.of(context);
    final authUser = state.currentUser;
    final activeUser = state.effectiveUser;
    final isChildView = state.activeProfile != null;

    _syncWithUser(authUser);

    if (authUser == null) {
      return const SizedBox.shrink();
    }

    return RefreshIndicator(
      onRefresh: () async {
        await state.reloadAllData();
        await state.loadMemoryEntries();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
        children: <Widget>[
          if (isChildView && activeUser != null) ...<Widget>[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: palette.accent),
              ),
              child: Row(
                children: <Widget>[
                  Icon(Icons.child_care, color: palette.accentForeground),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Şu an çocuk profili üzerinde işlem yapıyorsunuz: ${activeUser.name}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: state.clearChildProfileSwitch,
                    child: const Text('Ebeveyne dön'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          if (_errorMsg != null) ...<Widget>[
            ErrorBanner(
              message: _errorMsg!,
              onDismiss: () => setState(() => _errorMsg = null),
            ),
            const SizedBox(height: 12),
          ],
          if (_successMsg != null) ...<Widget>[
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
                _successMsg!,
                style: TextStyle(
                  color: palette.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Profile Form
          LedgerSheet(
            showBinderHoles: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    const SectionEyebrow('Hesap bilgileri'),
                    StampLabel(
                      text: authUser.isDemo ? 'Demo Hesap' : 'Kişisel Hesap',
                      color: authUser.isDemo
                          ? palette.accentForeground
                          : palette.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  authUser.name,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  'Kişisel bilgilerinizi, finans okuryazarlığı seviyenizi ve şifrenizi buradan güncelleyebilirsiniz.',
                  style: TextStyle(
                    fontSize: 13,
                    color: palette.mutedForeground,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Ad Soyad'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'E-posta'),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _birthDate ?? DateTime(now.year - 30, 1, 1),
                      firstDate: DateTime(1930, 1, 1),
                      lastDate: now,
                    );
                    if (picked != null) {
                      setState(() => _birthDate = picked);
                    }
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Doğum tarihi',
                      suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                    ),
                    child: Text(
                      _birthDate != null
                          ? formatDateTR(toDateInputString(_birthDate!))
                          : 'Seçilmedi',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<FinanceLevel>(
                  initialValue: _financeLevel,
                  decoration: const InputDecoration(
                    labelText: 'Finans bilgisi seviyesi',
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
                      setState(() => _financeLevel = val);
                    }
                  },
                ),
                const SizedBox(height: 16),
                const SectionEyebrow('Şifre değiştir (isteğe bağlı)'),
                const SizedBox(height: 8),
                TextField(
                  controller: _currentPasswordCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Mevcut şifre',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _newPasswordCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Yeni şifre (en az 8 karakter)',
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed:
                        _savingProfile ? null : () => _saveProfile(state),
                    icon: const Icon(Icons.save_outlined, size: 18),
                    label: Text(
                      _savingProfile ? 'Kaydediliyor…' : 'Profili kaydet',
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Weekly Summary & Data Export
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const SectionEyebrow('Bildirim ve veri dışa aktarma'),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Pazartesi haftalık e-posta özeti',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  subtitle: Text(
                    'Haftanın harcama, birikim ve koç tavsiyelerini her pazartesi e-posta olarak al (Demo).',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.mutedForeground,
                    ),
                  ),
                  value: state.emailSummaryEnabled,
                  onChanged: (_) => state.toggleEmailSummary(),
                ),
                const Divider(height: 20),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed:
                            _exportingZip ? null : () => _exportAllData(state),
                        icon: const Icon(Icons.folder_zip_outlined, size: 18),
                        label: Text(
                          _exportingZip
                              ? 'Hazırlanıyor…'
                              : 'Verilerimi indir (ZIP)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => _openApiUrlDialog(context, state),
                      icon: const Icon(Icons.dns_outlined, size: 18),
                      label: const Text('Sunucu'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Coach Memory Viewer
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    const SectionEyebrow('Koç hafızası (Şeffaf AI)'),
                    TextButton.icon(
                      onPressed: state.loadMemoryEntries,
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text('Yenile'),
                    ),
                  ],
                ),
                Text(
                  'Cüzdan Koçu’nun sizin hakkınızda hatırladığı finansal tercih ve notlar',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'İstemediğiniz herhangi bir bilgiyi tek dokunuşla koçun hafızasından silebilirsiniz.',
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.mutedForeground,
                  ),
                ),
                const SizedBox(height: 12),
                if (state.memoryEntries.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: palette.muted.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: palette.border),
                    ),
                    child: Text(
                      'Henüz kayıtlı bir hafıza notu bulunmuyor. Sohbette koça finansal alışkanlıklarınızdan bahsettiğinizde burada listelenir.',
                      style: TextStyle(
                        fontSize: 13,
                        color: palette.mutedForeground,
                      ),
                    ),
                  )
                else
                  ...state.memoryEntries.map((fact) {
                    final forgetting = _forgettingKey == fact.key;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: palette.muted.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: palette.border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: <Widget>[
                                    Text(
                                      fact.key,
                                      style: const TextStyle(
                                        fontFamily: 'monospace',
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                      ),
                                    ),
                                    Text(
                                      formatDateTR(fact.updatedAt),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: palette.mutedForeground,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  fact.formattedJson,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton.icon(
                            onPressed: forgetting
                                ? null
                                : () async {
                                    setState(() => _forgettingKey = fact.key);
                                    try {
                                      await state.deleteMemoryEntry(fact.key);
                                    } catch (err) {
                                      setState(
                                        () => _errorMsg = err.toString(),
                                      );
                                    } finally {
                                      if (mounted) {
                                        setState(() => _forgettingKey = null);
                                      }
                                    }
                                  },
                            icon: Icon(
                              Icons.delete_outline,
                              size: 16,
                              color: palette.destructive,
                            ),
                            label: Text(
                              forgetting ? 'Siliniyor…' : 'Unut',
                              style: TextStyle(
                                color: palette.destructive,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Danger Zone & Logout
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const SectionEyebrow('Oturum ve tehlikeli bölge'),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: state.logout,
                    icon: const Icon(Icons.logout, size: 18),
                    label: const Text('Oturumu kapat'),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: palette.destructive,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: authUser.isDemo
                        ? null
                        : () => _confirmDeleteAccount(context, state),
                    icon: const Icon(Icons.warning_amber_outlined, size: 18),
                    label: const Text('Hesabımı kalıcı olarak sil'),
                  ),
                ),
                if (authUser.isDemo) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    'Demo hesapları jüri değerlendirmesi için korunmaktadır ve silinemez.',
                    style: TextStyle(
                      fontSize: 11,
                      color: palette.mutedForeground,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
