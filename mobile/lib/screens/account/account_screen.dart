// Account, Privacy, ZIP Data Export, Weekly Digest, and Demo-Protected Account
// Deletion screen mirroring `AccountSettingsClient.tsx`.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_state.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/ledger_primitives.dart';
import 'memory_sheet.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _currentPwdCtrl = TextEditingController();
  final TextEditingController _newPwdCtrl = TextEditingController();
  DateTime? _birthDate;
  FinanceLevel _financeLevel = FinanceLevel.beginner;
  String? _populatedUserId;

  bool _savingProfile = false;
  bool _exportingZip = false;
  String? _profileError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final sessionUser = AppStateScope.of(context).sessionUser;
    if (sessionUser != null && _populatedUserId != sessionUser.id) {
      _populatedUserId = sessionUser.id;
      _nameCtrl.text = sessionUser.name;
      _emailCtrl.text = sessionUser.email;
      _birthDate = tryParseIstanbul(sessionUser.birthDate);
      _financeLevel = sessionUser.financeLevel == FinanceLevel.child
          ? FinanceLevel.beginner
          : sessionUser.financeLevel;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _currentPwdCtrl.dispose();
    _newPwdCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    final state = AppStateScope.of(context);
    final user = state.sessionUser;
    if (user == null) return;

    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    if (name.length < 2 || !email.contains('@')) {
      setState(() {
        _profileError = 'Geçerli ad soyad ve e-posta girer misin?';
      });
      return;
    }

    setState(() {
      _savingProfile = true;
      _profileError = null;
    });

    try {
      final updated = await state.api.updateMe(
        name: name,
        email: email,
        birthDate: _birthDate == null ? null : toApiDateString(_birthDate!),
        financeLevel: user.role == UserRole.child ? null : _financeLevel,
        currentPassword: _currentPwdCtrl.text.isEmpty
            ? null
            : _currentPwdCtrl.text,
        newPassword: _newPwdCtrl.text.isEmpty ? null : _newPwdCtrl.text,
      );
      if (!mounted) return;
      _currentPwdCtrl.clear();
      _newPwdCtrl.clear();
      await state.updateSessionUser(updated);
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Hesap bilgileri güncellendi.')),
      );
    } catch (err) {
      if (!mounted) return;
      setState(() => _profileError = err.toString());
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _downloadExportZip() async {
    final state = AppStateScope.of(context);
    setState(() => _exportingZip = true);
    try {
      final bytes = await state.api.downloadExportZip();
      if (!mounted) return;
      if (!kIsWeb) {
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/cuzdan-kocu-verilerim.zip');
        await file.writeAsBytes(bytes, flush: true);
        await SharePlus.instance.share(
          ShareParams(
            files: <XFile>[XFile(file.path)],
            title: 'Cüzdan Koçu veri arşivi (ZIP)',
          ),
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Veri arşivi (ZIP) hazırlandı.')),
      );
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(err.toString())));
    } finally {
      if (mounted) setState(() => _exportingZip = false);
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final pwdCtrl = TextEditingController();
    final confirmedPwd = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: const Text('Hesabı kalıcı olarak sil'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Tüm işlemlerin, hedeflerin ve sohbet geçmişin geri alınamaz biçimde silinecek. Onaylamak için mevcut şifreni gir:',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: pwdCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Mevcut şifre'),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: ctx.ledger.destructive,
                foregroundColor: ctx.ledger.destructiveForeground,
              ),
              onPressed: () => Navigator.of(ctx).pop(pwdCtrl.text),
              child: const Text('Kalıcı olarak sil'),
            ),
          ],
        );
      },
    );

    if (confirmedPwd == null || confirmedPwd.isEmpty || !mounted) return;
    final state = AppStateScope.of(context);
    try {
      await state.api.deleteMe(currentPassword: confirmedPwd);
      if (!mounted) return;
      await state.signOut();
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
    final sessionUser = state.sessionUser;
    final effectiveUser = state.effectiveUser;

    if (sessionUser == null || effectiveUser == null) {
      return const SizedBox.shrink();
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: <Widget>[
        LedgerSheet(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              StampBadge(
                label: sessionUser.isDemo
                    ? 'Demo Hesap · ${sessionUser.role.labelTr}'
                    : sessionUser.role.labelTr,
                icon: Icons.verified_user_outlined,
              ),
              const SizedBox(height: 8),
              Text(
                state.isKidMode ? 'Profilim' : 'Hesap ve gizlilik',
                style: context.displayStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                state.hasActiveChildProfile
                    ? 'Şu an "${effectiveUser.name}" çocuk profilini görüntülüyorsun. Hesap ayarları ana oturum (${sessionUser.email}) içindir.'
                    : 'Profil bilgilerini, koç hafızasını, veri dışa aktarımını ve sunucu ayarlarını buradan yönet.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: tokens.mutedForeground,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ReceiptTapeCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('PROFİL BİLGİLERİ', style: context.eyebrowStyle()),
              const SizedBox(height: 10),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Ad soyad'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'E-posta adresi'),
              ),
              const SizedBox(height: 10),
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _birthDate != null
                        ? DateTime(
                            _birthDate!.year,
                            _birthDate!.month,
                            _birthDate!.day,
                          )
                        : DateTime(1992, 6, 15),
                    firstDate: DateTime(1930),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null && mounted) {
                    setState(() => _birthDate = picked);
                  }
                },
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Doğum tarihi'),
                  child: Text(
                    _birthDate == null
                        ? 'Seçilmedi'
                        : formatDateObjectTR(_birthDate!),
                  ),
                ),
              ),
              if (sessionUser.role != UserRole.child) ...<Widget>[
                const SizedBox(height: 10),
                DropdownButtonFormField<FinanceLevel>(
                  initialValue: _financeLevel,
                  decoration: const InputDecoration(
                    labelText: 'Finansal okuryazarlık seviyesi',
                  ),
                  items:
                      const <FinanceLevel>[
                            FinanceLevel.beginner,
                            FinanceLevel.intermediate,
                            FinanceLevel.advanced,
                          ]
                          .map(
                            (FinanceLevel l) => DropdownMenuItem<FinanceLevel>(
                              value: l,
                              child: Text(l.labelTr),
                            ),
                          )
                          .toList(),
                  onChanged: (FinanceLevel? v) {
                    if (v != null) setState(() => _financeLevel = v);
                  },
                ),
              ],
              const SizedBox(height: 12),
              Text(
                'ŞİFRE DEĞİŞTİR (İSTEĞE BAĞLI)',
                style: context.eyebrowStyle(),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _currentPwdCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Mevcut şifre'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _newPwdCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Yeni şifre (en az 8 karakter)',
                ),
              ),
              if (_profileError != null) ...<Widget>[
                const SizedBox(height: 10),
                ErrorBanner(message: _profileError!),
              ],
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _savingProfile ? null : _saveProfile,
                icon: const Icon(Icons.save_outlined, size: 18),
                label: Text(
                  _savingProfile ? 'Kaydediliyor...' : 'Değişiklikleri kaydet',
                ),
              ),
            ],
          ),
        ),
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
              Text('VERİ, HAFIZA VE ÖZET', style: context.eyebrowStyle()),
              const SizedBox(height: 8),
              Material(
                type: MaterialType.transparency,
                child: SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Pazartesi sabahı özet e-postası',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                  ),
                  subtitle: Text(
                    state.emailSummaryEnabled
                        ? 'Aktif · Sonraki gönderim: ${nextMondayLabelTR()}'
                        : 'Haftalık bütçe ve zarf özetini her pazartesi al.',
                  ),
                  value: state.emailSummaryEnabled,
                  onChanged: state.setEmailSummaryEnabled,
                ),
              ),
              Divider(color: tokens.border),
              OutlinedButton.icon(
                onPressed: () => showCoachMemorySheet(context),
                icon: const Icon(Icons.psychology_outlined, size: 18),
                label: const Text('Koç hafızasını gör ve yönet'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _exportingZip ? null : _downloadExportZip,
                icon: const Icon(Icons.folder_zip_outlined, size: 18),
                label: Text(
                  _exportingZip
                      ? 'ZIP hazırlanıyor...'
                      : 'Verilerimi indir (ZIP)',
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => showServerConfigSheet(context),
                icon: const Icon(Icons.dns_outlined, size: 18),
                label: Text('Sunucu bağlantısı (${state.api.baseUrl})'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: tokens.destructive.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: tokens.destructive.withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'TEHLİKELİ BÖLGE',
                style: context.eyebrowStyle(color: tokens.destructive),
              ),
              const SizedBox(height: 4),
              Text(
                'Hesabımı sil',
                style: context.displayStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                sessionUser.isDemo
                    ? 'Bu bir ortak demo profilidir; demo bütünlüğünü korumak için hesap silme kapalıdır.'
                    : 'Hesabını sildiğinde tüm işlemler, zarflar, hedefler ve sohbet kayıtları kalıcı olarak kaldırılır.',
                style: TextStyle(fontSize: 13, color: tokens.mutedForeground),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: state.signOut,
                      icon: const Icon(Icons.logout_rounded, size: 17),
                      label: const Text('Oturumu kapat'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('delete-account-button'),
                      style: FilledButton.styleFrom(
                        backgroundColor: tokens.destructive,
                        foregroundColor: tokens.destructiveForeground,
                      ),
                      onPressed: sessionUser.isDemo
                          ? null
                          : _confirmDeleteAccount,
                      icon: const Icon(Icons.delete_forever_rounded, size: 18),
                      label: const Text('Hesabımı sil'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
