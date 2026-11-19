import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format/datetime_tr.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/file_export.dart';
import '../../state/app_state.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _currentPassCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  final _serverUrlCtrl = TextEditingController();

  DateTime? _birthDate;
  String _financeLevel = 'beginner';
  bool _saving = false;
  bool _exporting = false;
  bool _deleting = false;
  String? _error;
  String? _success;
  String? _loadedUserId;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _currentPassCtrl.dispose();
    _newPassCtrl.dispose();
    _serverUrlCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = context.watch<AppState>();
    final user = appState.parentUser;
    if (user != null && _loadedUserId != user.id) {
      _loadedUserId = user.id;
      _nameCtrl.text = user.name;
      _emailCtrl.text = user.email;
      _financeLevel = user.financeLevel;
      _birthDate = user.birthDate != null ? DateTime.tryParse(user.birthDate!) : null;
    }
    if (_serverUrlCtrl.text.isEmpty) {
      _serverUrlCtrl.text = appState.apiBaseUrl;
    }
  }

  Future<void> _saveProfile() async {
    final appState = context.read<AppState>();
    final user = appState.parentUser;
    if (user == null) return;

    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Ad soyad en az 2 karakter olmalı.');
      return;
    }
    if (!email.contains('@')) {
      setState(() => _error = 'Geçerli bir e-posta adresi girin.');
      return;
    }

    final wantsPassChange = _currentPassCtrl.text.isNotEmpty || _newPassCtrl.text.isNotEmpty;
    if (wantsPassChange && (_currentPassCtrl.text.isEmpty || _newPassCtrl.text.length < 8)) {
      setState(() => _error = 'Şifre değiştirmek için mevcut şifre ve en az 8 karakterli yeni şifre gerekli.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
      _success = null;
    });

    try {
      final body = <String, dynamic>{
        'name': name,
        'email': email,
        if (_birthDate != null) 'birth_date': formatIsoDateOnly(_birthDate!),
        if (user.financeLevel != 'child' && _financeLevel != 'child') 'finance_level': _financeLevel,
        if (wantsPassChange) ...{
          'current_password': _currentPassCtrl.text,
          'new_password': _newPassCtrl.text,
        },
      };

      final updated = await appState.api.patch<AuthUser>(
        '/api/auth/me',
        (json) => AuthUser.fromJson(Map<String, dynamic>.from(json as Map)),
        body: body,
        useActiveProfile: false,
      );
      await appState.applyUpdatedParentUser(updated);
      if (!mounted) return;
      _currentPassCtrl.clear();
      _newPassCtrl.clear();
      setState(() {
        _saving = false;
        _success = 'Profil bilgileri güncellendi.';
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err is ApiError ? err.detail : 'Bilgiler kaydedilemedi.';
        _saving = false;
      });
    }
  }

  Future<void> _exportAllZip() async {
    final appState = context.read<AppState>();
    setState(() {
      _exporting = true;
      _error = null;
    });
    try {
      final bytes = await appState.api.downloadBytes('/api/exports/all.zip');
      await saveAndShareBytes(
        bytes: bytes,
        filename: 'cuzdan-kocu-veriler-${formatTodayFileStamp()}.zip',
        mimeType: 'application/zip',
        subject: 'Cüzdan Koçu Veri Dışa Aktarımı',
      );
      if (mounted) {
        setState(() {
          _exporting = false;
          _success = 'Veri paketi hazırlandı.';
        });
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _exporting = false;
          _error = err is ApiError ? err.detail : 'Dışa aktarım indirilemedi.';
        });
      }
    }
  }

  Future<void> _deleteAccount() async {
    final appState = context.read<AppState>();
    final passCtrl = TextEditingController();
    final password = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hesabı kalıcı olarak sil'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Bu işlem geri alınamaz. Tüm işlemlerin, fişlerin, hedeflerin ve sohbet geçmişin kalıcı olarak silinir.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Mevcut şifreniz *'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () {
              if (passCtrl.text.isEmpty) return;
              Navigator.of(ctx).pop(passCtrl.text);
            },
            child: const Text('Kalıcı olarak sil'),
          ),
        ],
      ),
    );
    passCtrl.dispose();
    if (password == null || !mounted) return;

    setState(() => _deleting = true);
    try {
      await appState.api.delete(
        '/api/auth/me',
        body: <String, dynamic>{'current_password': password},
        useActiveProfile: false,
      );
      await appState.logout();
    } catch (err) {
      if (mounted) {
        setState(() {
          _deleting = false;
          _error = err is ApiError ? err.detail : 'Hesap silinemedi.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final palette = context.ledger;
    final parent = appState.parentUser;
    final isDemo = parent?.isDemo ?? false;
    final isChildSession = parent?.role == 'child';
    final weeklyDigestMock = appState.store.readEmailSummaryEnabled();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        if (_error != null) ...[
          ErrorBanner(message: _error!, onDismiss: () => setState(() => _error = null)),
          const SizedBox(height: 12),
        ],
        if (_success != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: palette.primary.withValues(alpha: 0.45)),
            ),
            child: Text(
              _success!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: palette.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        LedgerSheet(
          showBinderHoles: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(child: Eyebrow('Hesap bilgileri')),
                  if (isDemo) const StampLabel(text: 'Demo Hesap'),
                ],
              ),
              const SizedBox(height: 4),
              Text(parent?.name ?? 'Hesabım', style: context.displayStyle(size: 22)),
              const SizedBox(height: 12),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Ad soyad *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'E-posta *'),
              ),
              const SizedBox(height: 10),
              if (!isChildSession)
                DropdownButtonFormField<String>(
                  initialValue: _financeLevel == 'child' ? 'beginner' : _financeLevel,
                  decoration: const InputDecoration(labelText: 'Finans seviyesi'),
                  items: const [
                    DropdownMenuItem(value: 'beginner', child: Text('Başlangıç')),
                    DropdownMenuItem(value: 'intermediate', child: Text('Orta')),
                    DropdownMenuItem(value: 'advanced', child: Text('İleri')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _financeLevel = v);
                  },
                ),
              const SizedBox(height: 10),
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _birthDate ?? DateTime(istanbulNow().year - 28, 1, 1),
                    firstDate: DateTime(1910),
                    lastDate: istanbulNow(),
                  );
                  if (picked != null && mounted) setState(() => _birthDate = picked);
                },
                borderRadius: BorderRadius.circular(16),
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Doğum tarihi'),
                  child: Text(
                    _birthDate != null ? formatDateFromDateTimeTR(_birthDate!) : 'Seçilmedi',
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Eyebrow('Şifre değiştir (isteğe bağlı)'),
              const SizedBox(height: 8),
              TextField(
                controller: _currentPassCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Mevcut şifre'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _newPassCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Yeni şifre (min 8 karakter)'),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _saving ? null : _saveProfile,
                  icon: _saving
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.save_outlined, size: 18),
                  label: Text(_saving ? 'Kaydediliyor...' : 'Değişiklikleri kaydet'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        LedgerSheet(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('Tercihler ve veri'),
              const SizedBox(height: 4),
              Text('Görünüm, bellek ve yedekleme', style: context.displayStyle(size: 20)),
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Koyu tema'),
                subtitle: const Text('Gece okuma için sıcak espresso paleti'),
                value: appState.themeMode == ThemeMode.dark,
                onChanged: (_) => appState.toggleTheme(),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Haftalık özet e-posta önizlemesi'),
                subtitle: Text('Sonraki gönderim: ${nextMondayLabelTR()}'),
                value: weeklyDigestMock,
                onChanged: (v) async {
                  await appState.store.writeEmailSummaryEnabled(v);
                  if (mounted) setState(() {});
                },
              ),
              const Divider(height: 20),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.psychology_outlined),
                title: const Text('Koç hafızası'),
                subtitle: const Text('Koçun senin hakkında hatırladığı tercihleri gör veya sil'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => appState.navigateTo(AppRoute.memory),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: _exporting
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.archive_outlined),
                title: const Text('Tüm verilerimi indir (ZIP)'),
                subtitle: const Text('İşlemler, hedefler, abonelikler ve özetler'),
                trailing: const Icon(Icons.download_rounded),
                onTap: _exporting ? null : _exportAllZip,
              ),
              const Divider(height: 20),
              TextField(
                controller: _serverUrlCtrl,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  labelText: 'Sunucu API Adresi',
                  suffixIcon: TextButton(
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      await appState.setApiBaseUrl(_serverUrlCtrl.text);
                      if (mounted) {
                        messenger.showSnackBar(
                          SnackBar(content: Text('Sunucu adresi güncellendi: ${appState.apiBaseUrl}')),
                        );
                      }
                    },
                    child: const Text('Kaydet'),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        LedgerSheet(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('Oturum'),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => appState.logout(),
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: const Text('Çıkış yap'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: (isDemo || _deleting) ? null : _deleteAccount,
                  style: TextButton.styleFrom(foregroundColor: palette.destructive),
                  icon: const Icon(Icons.delete_forever_outlined, size: 18),
                  label: Text(
                    isDemo
                        ? 'Demo hesap silinemez'
                        : (_deleting ? 'Hesap siliniyor...' : 'Hesabı kalıcı olarak sil'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
