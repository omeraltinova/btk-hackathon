import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/api_client.dart';
import '../../data/local_state.dart';
import '../../data/models.dart';
import '../../data/services.dart';
import '../../data/session.dart';
import '../../shared/widgets.dart';

/// Hesap — profile edit, data export, mock weekly-email toggle, delete.
class AccountPage extends ConsumerStatefulWidget {
  const AccountPage({super.key});

  @override
  ConsumerState<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends ConsumerState<AccountPage> {
  late final TextEditingController _name;
  late final TextEditingController _email;
  DateTime? _birthDate;
  String _financeLevel = 'beginner';
  final _currentPwCtrl = TextEditingController();
  final _newPwCtrl = TextEditingController();
  String? _formError;
  bool _saving = false;
  bool _exporting = false;
  bool _signingOut = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(sessionProvider).user!;
    _name = TextEditingController(text: user.name);
    _email = TextEditingController(text: user.email);
    _birthDate = user.birthDate == null
        ? null
        : DateTime.tryParse(user.birthDate!);
    _financeLevel = user.financeLevel == 'child'
        ? 'beginner'
        : user.financeLevel;
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _currentPwCtrl.dispose();
    _newPwCtrl.dispose();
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
    return age < 0 ? null : age;
  }

  /// Account edits always target the main account, even when a child
  /// profile is active (web parity: useActiveProfile false).
  Future<void> _save() async {
    final changePwCurrent = _currentPwCtrl.text.isNotEmpty;
    final changePwNew = _newPwCtrl.text.isNotEmpty;
    if (changePwCurrent != changePwNew) {
      setState(
        () => _formError =
            'Şifre değiştirmek için mevcut ve yeni şifre birlikte gerekli.',
      );
      return;
    }
    if (_birthDate != null && _birthDate!.isAfter(DateTime.now())) {
      setState(() => _formError = 'Doğum tarihi gelecekte olamaz.');
      return;
    }
    if (_newPwCtrl.text.isNotEmpty && _newPwCtrl.text.length < 8) {
      setState(() => _formError = 'Yeni şifre en az 8 karakter olmalı.');
      return;
    }
    setState(() {
      _formError = null;
      _saving = true;
    });
    final session = ref.read(sessionProvider);
    final api = ApiClient(
      ref.read(sessionProvider.notifier),
      tokenOverride: session.token,
    );
    try {
      final data = await api.patch<Map<String, dynamic>>(
        '/api/auth/me',
        body: {
          'name': _name.text.trim(),
          'email': _email.text.trim(),
          'birth_date': _birthDate == null
              ? null
              : '${_birthDate!.year.toString().padLeft(4, '0')}-${_birthDate!.month.toString().padLeft(2, '0')}-${_birthDate!.day.toString().padLeft(2, '0')}',
          'finance_level': _financeLevel,
          if (changePwCurrent) 'current_password': _currentPwCtrl.text,
          if (changePwNew) 'new_password': _newPwCtrl.text,
        },
      );
      await ref
          .read(sessionProvider.notifier)
          .updateSessionUser(
            AuthUser.fromJson(data),
            expectedToken: session.token,
          );
      if (mounted && ref.read(sessionProvider).token == session.token) {
        _currentPwCtrl.clear();
        _newPwCtrl.clear();
        showAppToast(context, 'Hesap bilgileri güncellendi.');
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _formError = e is ApiException
              ? e.detail
              : 'Hesap bilgileri güncellenemedi.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _signOut() async {
    if (_signingOut) return;
    final router = GoRouter.of(context);
    setState(() => _signingOut = true);
    try {
      await ref.read(sessionProvider.notifier).logout();
      router.go('/login');
    } catch (_) {
      if (mounted) {
        showAppToast(context, 'Çıkış yapılamadı, tekrar dener misin?');
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  Future<void> _exportZip() async {
    setState(() => _exporting = true);
    try {
      final bytes = await ref.read(exportServiceProvider).downloadAllZip();
      if (!mounted) return;
      final now = DateTime.now();
      final stamp =
          '${now.year}'
          '${now.month.toString().padLeft(2, '0')}'
          '${now.day.toString().padLeft(2, '0')}';
      final filename = 'cuzdan-kocu-verim-$stamp.zip';
      final savedPath = await FilePicker.platform.saveFile(
        fileName: filename,
        bytes: bytes,
      );
      if (savedPath != null && mounted) {
        showAppToast(context, 'Verilerin indirildi.');
      }
    } catch (e) {
      if (mounted) {
        showAppToast(
          context,
          e is ApiException
              ? e.detail
              : 'Verilerin indirilemedi, biraz sonra tekrar dener misin?',
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _deleteAccount() async {
    final session = ref.read(sessionProvider);
    if (session.user!.isDemo) return;
    final pwCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hesabını silmek istediğine emin misin?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Bu işlem geri alınamaz. Tüm işlemlerin, fişlerin, hedeflerin, aboneliklerin ve hafıza notların silinecek.',
            ),
            if (session.user!.role == 'parent') ...[
              const SizedBox(height: 8),
              const Text(
                'Çocuk profilleri ve onlara ait tüm veriler de silinecek.',
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: pwCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Mevcut şifre'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hesabımı kalıcı olarak sil'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      pwCtrl.dispose();
      return;
    }
    final api = ApiClient(
      ref.read(sessionProvider.notifier),
      tokenOverride: session.token,
    );
    try {
      await api.delete('/api/auth/me', body: {'current_password': pwCtrl.text});
      await ref.read(sessionProvider.notifier).clearActiveProfile();
      await ref.read(sessionProvider.notifier).logout();
      if (mounted) {
        showAppToast(context, 'Hesabın silindi.');
        context.go('/login');
      }
    } catch (e) {
      if (mounted) {
        showAppToast(
          context,
          e is ApiException
              ? e.detail
              : 'Hesabın silinemedi, tekrar dener misin?',
        );
      }
    } finally {
      pwCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final session = ref.watch(sessionProvider);
    final user = session.user!;
    final emailEnabled = ref.watch(emailSummaryEnabledProvider);
    final age = _age;

    // Next Monday label for the mock weekly-email footer.
    final now = DateTime.now();
    final nextMonday = now.add(
      Duration(days: (8 - now.weekday) % 7 == 0 ? 7 : (8 - now.weekday) % 7),
    );
    const monthNames = [
      '',
      'Ocak',
      'Şubat',
      'Mart',
      'Nisan',
      'Mayıs',
      'Haziran',
      'Temmuz',
      'Ağustos',
      'Eylül',
      'Ekim',
      'Kasım',
      'Aralık',
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        // Profile edit.
        LedgerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StampChip('Hesap ayarları'),
              const SizedBox(height: 8),
              Text(
                'Profil bilgilerini güncelle.',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Ad, e-posta, doğum tarihi, finans seviyesi ve şifre bilgileri buradan değişir. Yaş doğum tarihinden otomatik hesaplanır.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: scheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.verified_user_outlined,
                      size: 16,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Şifre değiştirmek için mevcut şifre doğrulanır; yaş statüsü manuel değil doğum tarihinden hesaplanır.',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () => context.push('/account/memory'),
                icon: const Icon(Icons.psychology_outlined, size: 18),
                label: const Text('Koç hafızasını gör'),
              ),
              OutlinedButton.icon(
                onPressed: _saving || _exporting || _signingOut
                    ? null
                    : _signOut,
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: Text(_signingOut ? 'Çıkış yapılıyor...' : 'Çıkış yap'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Ad soyad'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'E-posta'),
              ),
              const SizedBox(height: 10),
              InkWell(
                onTap: () async {
                  final date = await showDatePicker(
                    context: context,
                    locale: const Locale('tr', 'TR'),
                    initialDate: _birthDate ?? DateTime(1995),
                    firstDate: DateTime(1930),
                    lastDate: DateTime.now(),
                  );
                  if (date != null && mounted) {
                    setState(() => _birthDate = date);
                  }
                },
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Doğum tarihi',
                    helperText: age != null
                        ? '$age yaş / ${age < 18 ? '18 yaş altı' : 'Yetişkin'}'
                        : 'Yaş otomatik hesaplanır.',
                    helperMaxLines: 2,
                  ),
                  child: Text(
                    _birthDate == null
                        ? 'İsteğe bağlı'
                        : '${_birthDate!.day.toString().padLeft(2, '0')}.${_birthDate!.month.toString().padLeft(2, '0')}.${_birthDate!.year}',
                  ),
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _financeLevel,
                decoration: const InputDecoration(labelText: 'Finans seviyesi'),
                items: const [
                  DropdownMenuItem(value: 'beginner', child: Text('Başlangıç')),
                  DropdownMenuItem(value: 'intermediate', child: Text('Orta')),
                  DropdownMenuItem(value: 'advanced', child: Text('İleri')),
                ],
                onChanged: (v) =>
                    setState(() => _financeLevel = v ?? 'beginner'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _currentPwCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Mevcut şifre',
                  hintText: 'Şifre değişecekse',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _newPwCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Yeni şifre',
                  hintText: 'En az 8 karakter',
                ),
              ),
              if (_formError != null) ...[
                const SizedBox(height: 10),
                ErrorBanner(message: _formError!),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving || _signingOut ? null : _save,
                  child: Text(_saving ? 'Kaydediliyor...' : 'Bilgileri kaydet'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // Data export.
        LedgerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StampChip('Verim benim'),
              const SizedBox(height: 8),
              Text(
                'Verilerimi indir',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Tüm işlemlerini, aboneliklerini ve hedeflerini tek ZIP içinde dışa aktarabilirsin. Excel uyumlu CSV, Türkçe karakterler korunur.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: scheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: _exporting || _signingOut ? null : _exportZip,
                icon: _exporting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.download_rounded, size: 18),
                label: Text(
                  _exporting ? 'Hazırlanıyor...' : 'Verilerimi indir (ZIP)',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // Weekly email (mock).
        LedgerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StampChip('Haftalık özet'),
              const SizedBox(height: 8),
              Text(
                'Pazartesi sabahı özet e-postası',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Açık olduğunda haftanın geliri, gideri, en yüksek üç kategorisi ve hedef ilerlemen pazartesi sabahı kısa bir e-posta olarak gelir. Gönderim adresi: ${user.email}.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: scheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              Material(
                color: Colors.transparent,
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(emailEnabled ? 'Açık' : 'Kapalı'),
                  value: emailEnabled,
                  onChanged: (_) {
                    ref.read(emailSummaryEnabledProvider.notifier).toggle();
                    showAppToast(
                      context,
                      emailEnabled
                          ? 'Haftalık özet e-postası kapatıldı.'
                          : 'Haftalık özet e-postası planlandı.',
                    );
                  },
                ),
              ),
              Text(
                emailEnabled
                    ? 'Sonraki gönderim yaklaşık Pazartesi, ${nextMonday.day} ${monthNames[nextMonday.month]}.'
                    : 'Demo aşamasında gerçek e-posta gönderilmez; bu tercih yalnızca uygulamaya kaydedilir.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: scheme.onSurface.withValues(alpha: 0.55),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // Danger zone.
        LedgerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Eyebrow('Tehlikeli bölge'),
              const SizedBox(height: 6),
              Text(
                'Hesabını sildiğinde tüm işlemlerin, fişlerin, hedeflerin, aboneliklerin ve hafıza notların kalıcı olarak silinir. Bu işlem geri alınamaz.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: scheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 12),
              if (user.isDemo) ...[
                Text(
                  'Demo hesabı silinemez. Demo hesaplar jüri ve sunum için korunur.',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ] else
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: scheme.error,
                      side: BorderSide(color: scheme.error),
                    ),
                    icon: const Icon(Icons.delete_forever_outlined, size: 18),
                    label: const Text('Hesabımı sil'),
                    onPressed: _signingOut ? null : _deleteAccount,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
