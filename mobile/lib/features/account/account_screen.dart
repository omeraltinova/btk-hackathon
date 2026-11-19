import 'package:cuzdan_kocu/core/config/app_config.dart';
import 'package:cuzdan_kocu/core/network/api_error.dart';
import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/widgets/app_toast.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/models/auth_models.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

const Map<String, String> _accountFinanceLevelLabels = <String, String>{
  'beginner': 'Başlangıç',
  'intermediate': 'Orta',
  'advanced': 'İleri',
};

const Map<String, String> _accountAgeStatusLabels = <String, String>{
  'minor': '18 yaş altı',
  'adult': 'Yetişkin',
};

/// Account Settings screen (`/account`) matching `AccountClient.tsx` +
/// mobile backend URL config card.
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _currentPasswordCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  final _apiUrlCtrl = TextEditingController();

  String _birthDate = '';
  String _financeLevel = 'beginner';
  bool _isSaving = false;
  bool _isDownloading = false;
  bool _emailSummaryEnabled = false;
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  String? _error;
  String? _syncedUserKey;

  @override
  void initState() {
    super.initState();
    final store = ref.read(localStoreProvider);
    _emailSummaryEnabled = store.readEmailSummaryEnabled();
    _apiUrlCtrl.text = ref.read(apiBaseUrlProvider);
    _syncFromUser(ref.read(authProvider).sessionUser);
  }

  void _syncFromUser(AuthUser? user) {
    if (user == null) return;
    final key =
        '${user.id}:${user.name}:${user.email}:${user.birthDate}:${user.financeLevel}';
    if (_syncedUserKey == key) return;
    _syncedUserKey = key;
    _nameCtrl.text = user.name;
    _emailCtrl.text = user.email;
    _birthDate = user.birthDate ?? '';
    _financeLevel = _accountFinanceLevelLabels.containsKey(user.financeLevel)
        ? user.financeLevel
        : 'beginner';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _currentPasswordCtrl.dispose();
    _newPasswordCtrl.dispose();
    _apiUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickBirthDate() async {
    final parsed = DateTime.tryParse(_birthDate) ?? DateTime(1992, 5, 15);
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: parsed.isAfter(now) ? now : parsed,
      firstDate: DateTime(1920, 1, 1),
      lastDate: now,
      locale: const Locale('tr', 'TR'),
    );
    if (picked != null && mounted) {
      setState(() {
        _birthDate = formatIsoDateOnly(picked);
        _error = null;
      });
    }
  }

  Future<void> _saveProfile() async {
    setState(() {
      _error = null;
      _isSaving = true;
    });

    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final curPass = _currentPasswordCtrl.text;
    final newPass = _newPasswordCtrl.text;

    if (name.length < 2) {
      setState(() {
        _error = 'Ad soyad en az iki karakter olmalı.';
        _isSaving = false;
      });
      return;
    }
    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        _error = 'Geçerli bir e-posta adresi gir.';
        _isSaving = false;
      });
      return;
    }
    if (_birthDate.isNotEmpty) {
      final parsed = DateTime.tryParse(_birthDate);
      if (parsed != null && parsed.isAfter(DateTime.now())) {
        setState(() {
          _error = 'Doğum tarihi gelecekte olamaz.';
          _isSaving = false;
        });
        return;
      }
    }
    if ((curPass.isNotEmpty && newPass.isEmpty) ||
        (curPass.isEmpty && newPass.isNotEmpty)) {
      setState(() {
        _error =
            'Şifre değiştirmek için mevcut ve yeni şifre birlikte gerekli.';
        _isSaving = false;
      });
      return;
    }
    if (newPass.isNotEmpty && newPass.length < 8) {
      setState(() {
        _error = 'Yeni şifre en az 8 karakter olmalı.';
        _isSaving = false;
      });
      return;
    }

    try {
      await ref
          .read(authProvider.notifier)
          .updateAccount(
            name: name,
            email: email,
            birthDate: _birthDate.isEmpty ? null : _birthDate,
            financeLevel: _financeLevel,
            currentPassword: curPass.isEmpty ? null : curPass,
            newPassword: newPass.isEmpty ? null : newPass,
          );
      if (!mounted) return;
      _currentPasswordCtrl.clear();
      _newPasswordCtrl.clear();
      showAppToast(context, 'Hesap bilgileri güncellendi.');
    } on ApiError catch (err) {
      if (mounted) setState(() => _error = err.detail);
    } catch (_) {
      if (mounted) setState(() => _error = 'Hesap bilgileri güncellenemedi.');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _downloadZip() async {
    setState(() => _isDownloading = true);
    try {
      final filename = 'cuzdan-kocu-verim-${istanbulFileDateStamp()}.zip';
      final bytes = await ref
          .read(apiClientProvider)
          .getBytes('/api/exports/all.zip');
      await saveAndShareBytes(
        bytes: bytes,
        filename: filename,
        mimeType: 'application/zip',
        subject: 'Cüzdan Koçu — Verilerim (ZIP)',
      );
      if (!mounted) return;
      showAppToast(context, 'Verilerin indirildi.');
    } on ApiError catch (err) {
      if (mounted) showAppToast(context, err.detail, isError: true);
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          'Verilerin indirilemedi, biraz sonra tekrar dener misin?',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isDownloading = false);
    }
  }

  Future<void> _toggleEmailSummary() async {
    final next = !_emailSummaryEnabled;
    setState(() => _emailSummaryEnabled = next);
    await ref.read(localStoreProvider).writeEmailSummaryEnabled(next);
    if (!mounted) return;
    showAppToast(
      context,
      next
          ? 'Haftalık özet e-postası planlandı.'
          : 'Haftalık özet e-postası kapatıldı.',
    );
  }

  Future<void> _saveApiBaseUrl() async {
    final raw = _apiUrlCtrl.text.trim();
    await ref.read(apiBaseUrlProvider.notifier).setBaseUrl(raw);
    _apiUrlCtrl.text = ref.read(apiBaseUrlProvider);
    if (!mounted) return;
    showAppToast(context, 'Sunucu adresi güncellendi.');
  }

  Future<void> _resetApiBaseUrl() async {
    await ref.read(apiBaseUrlProvider.notifier).resetToDefault();
    _apiUrlCtrl.text = ref.read(apiBaseUrlProvider);
    if (!mounted) return;
    showAppToast(context, 'Varsayılan sunucu adresi yüklendi.');
  }

  Future<void> _openDeleteDialog(AuthUser user) async {
    final deleted = await showDialog<bool>(
      context: context,
      builder: (_) => _DeleteAccountDialog(isParent: user.isParent),
    );
    if (deleted == true && mounted) {
      showAppToast(context, 'Hesabın silindi.');
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final user = auth.sessionUser;
    _syncFromUser(user);

    final c = context.colors;
    final isWide = MediaQuery.of(context).size.width >= 960;
    final isDemo = user?.isDemo ?? false;

    final formCard = LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('Ad soyad', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          TextField(
            controller: _nameCtrl,
            enabled: !_isSaving,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(hintText: 'Ad soyad'),
          ),
          const SizedBox(height: 14),
          Text('E-posta', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          TextField(
            controller: _emailCtrl,
            enabled: !_isSaving,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(hintText: 'ornek@eposta.com'),
          ),
          const SizedBox(height: 14),
          Text('Doğum tarihi', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          InkWell(
            onTap: _isSaving ? null : _pickBirthDate,
            borderRadius: BorderRadius.circular(18),
            child: InputDecorator(
              decoration: InputDecoration(
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (_birthDate.isNotEmpty)
                      IconButton(
                        tooltip: 'Temizle',
                        onPressed: _isSaving
                            ? null
                            : () => setState(() => _birthDate = ''),
                        icon: const Icon(LucideIcons.x, size: 16),
                      ),
                    const Padding(
                      padding: EdgeInsets.only(right: 12),
                      child: Icon(LucideIcons.calendar, size: 18),
                    ),
                  ],
                ),
              ),
              child: Text(
                _birthDate.isEmpty
                    ? 'İsteğe bağlı'
                    : formatDateKeyTR(_birthDate),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: _birthDate.isEmpty ? c.mutedForeground : c.foreground,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            user?.age != null
                ? '${user!.age} yaş / ${user.ageStatus != null ? (_accountAgeStatusLabels[user.ageStatus!] ?? 'Statü hesaplanıyor') : 'Statü hesaplanıyor'}'
                : 'Yaş otomatik hesaplanır.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: c.mutedForeground),
          ),
          const SizedBox(height: 14),
          Text(
            'Finans seviyesi',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            initialValue: _financeLevel,
            items: _accountFinanceLevelLabels.entries
                .map(
                  (e) => DropdownMenuItem<String>(
                    value: e.key,
                    child: Text(e.value),
                  ),
                )
                .toList(),
            onChanged: _isSaving
                ? null
                : (val) {
                    if (val != null) setState(() => _financeLevel = val);
                  },
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.background.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.primary.withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Mevcut şifre',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _currentPasswordCtrl,
                  enabled: !_isSaving,
                  obscureText: _obscureCurrent,
                  decoration: InputDecoration(
                    hintText: 'Şifre değişecekse',
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _obscureCurrent = !_obscureCurrent),
                      icon: Icon(
                        _obscureCurrent ? LucideIcons.eye : LucideIcons.eyeOff,
                        size: 18,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Yeni şifre',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _newPasswordCtrl,
                  enabled: !_isSaving,
                  obscureText: _obscureNew,
                  decoration: InputDecoration(
                    hintText: 'En az 8 karakter',
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _obscureNew = !_obscureNew),
                      icon: Icon(
                        _obscureNew ? LucideIcons.eye : LucideIcons.eyeOff,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _isSaving ? null : _saveProfile,
            icon: _isSaving
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: c.primaryForeground,
                    ),
                  )
                : const Icon(LucideIcons.save, size: 16),
            label: Text(_isSaving ? 'Kaydediliyor...' : 'Bilgileri kaydet'),
          ),
        ],
      ),
    );

    final sideCards = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Data export
        LedgerSheet(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const StampLabel(text: 'Verim benim'),
              const SizedBox(height: 12),
              Text(
                'Verilerimi indir',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                'Tüm işlemlerini, aboneliklerini ve hedeflerini tek ZIP içinde dışa aktarabilirsin. Excel uyumlu CSV, Türkçe karakterler korunur.',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: c.mutedForeground, height: 1.5),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _isDownloading ? null : _downloadZip,
                icon: _isDownloading
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: c.primaryForeground,
                        ),
                      )
                    : const Icon(LucideIcons.download, size: 16),
                label: Text(
                  _isDownloading ? 'Hazırlanıyor...' : 'Verilerimi indir (ZIP)',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Weekly email summary mock preference
        LedgerSheet(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const StampLabel(text: 'Haftalık özet'),
              const SizedBox(height: 12),
              Text(
                'Pazartesi sabahı özet e-postası',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                'Açık olduğunda haftanın geliri, gideri, en yüksek üç kategorisi ve hedef ilerlemen pazartesi sabahı kısa bir e-posta olarak gelir.${user?.email != null ? ' Gönderim adresi: ${user!.email}.' : ''}',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: c.mutedForeground, height: 1.5),
              ),
              const SizedBox(height: 8),
              Text(
                _emailSummaryEnabled
                    ? 'Sonraki gönderim yaklaşık ${nextMondayLabelTR()}.'
                    : 'Demo aşamasında gerçek e-posta gönderilmez; bu tercih yalnızca cihazına kaydedilir.',
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: c.mutedForeground),
              ),
              const SizedBox(height: 14),
              _emailSummaryEnabled
                  ? FilledButton.icon(
                      onPressed: _toggleEmailSummary,
                      icon: const Icon(LucideIcons.mail, size: 16),
                      label: const Text('Açık'),
                    )
                  : OutlinedButton.icon(
                      onPressed: _toggleEmailSummary,
                      icon: const Icon(LucideIcons.mail, size: 16),
                      label: const Text('Kapalı'),
                    ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Mobile API Server Address
        LedgerCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(LucideIcons.server, size: 18, color: c.primary),
                  const SizedBox(width: 8),
                  Text(
                    'Sunucu adresi',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Yerel FastAPI sunucusunu veya ağ IP adresini buradan değiştirebilirsin. Varsayılan: ${AppConfig.defaultApiUrl}',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: c.mutedForeground),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _apiUrlCtrl,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(hintText: AppConfig.defaultApiUrl),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  OutlinedButton(
                    onPressed: _resetApiBaseUrl,
                    child: const Text('Varsayılan'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: _saveApiBaseUrl,
                      child: const Text('Adresi kaydet'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Danger zone
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: c.destructive.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: c.destructive.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: c.destructive.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      LucideIcons.shieldAlert,
                      size: 20,
                      color: c.destructive,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Tehlikeli bölge',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Hesabını sildiğinde tüm işlemlerin, fişlerin, hedeflerin, aboneliklerin ve hafıza notların kalıcı olarak silinir. Bu işlem geri alınamaz.',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: c.mutedForeground, height: 1.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (isDemo) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.background.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: c.destructive.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    'Demo hesabı silinemez. Demo hesaplar jüri ve sunum için korunur.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: c.destructive,
                  foregroundColor: c.destructiveForeground,
                ),
                onPressed: (isDemo || user == null)
                    ? null
                    : () => _openDeleteDialog(user),
                icon: const Icon(LucideIcons.trash2, size: 16),
                label: const Text('Hesabımı sil'),
              ),
            ],
          ),
        ),
      ],
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: <Widget>[
        // Hero + Security / Memory receipt card
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(flex: 2, child: _buildHero(context)),
              const SizedBox(width: 14),
              Expanded(child: _buildSecurityAside(context)),
            ],
          )
        else ...<Widget>[
          _buildHero(context),
          const SizedBox(height: 12),
          _buildSecurityAside(context),
        ],

        if (_error != null) ...<Widget>[
          const SizedBox(height: 16),
          ErrorCallout(message: _error!),
        ],

        const SizedBox(height: 20),
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(flex: 12, child: formCard),
              const SizedBox(width: 16),
              Expanded(flex: 8, child: sideCards),
            ],
          )
        else ...<Widget>[formCard, const SizedBox(height: 16), sideCards],
      ],
    );
  }

  Widget _buildHero(BuildContext context) {
    final c = context.colors;
    return LedgerSheet(
      showBinderHoles: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const StampLabel(text: 'Hesap ayarları'),
          const SizedBox(height: 14),
          Text(
            'Profil bilgilerini güncelle.',
            style: Theme.of(context).textTheme.displaySmall,
          ),
          const SizedBox(height: 10),
          Text(
            'Ad, e-posta, doğum tarihi, finans seviyesi ve şifre bilgileri buradan değişir. Yaş doğum tarihinden otomatik hesaplanır.',
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(color: c.foreground.withValues(alpha: 0.78)),
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityAside(BuildContext context) {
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
                  'Güvenli güncelleme',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  'Şifre değiştirmek için mevcut şifre doğrulanır; yaş statüsü manuel değil doğum tarihinden hesaplanır.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: c.mutedForeground, height: 1.5),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => context.go('/account/memory'),
                  icon: const Icon(LucideIcons.brainCircuit, size: 16),
                  label: const Text('Koç hafızasını gör'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog({required this.isParent});

  final bool isParent;

  @override
  ConsumerState<_DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  final _passwordCtrl = TextEditingController();
  bool _isSubmitting = false;
  String? _error;

  @override
  void dispose() {
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pass = _passwordCtrl.text;
    if (pass.isEmpty) {
      setState(() => _error = 'Mevcut şifre gerekli.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      await ref.read(authProvider.notifier).deleteAccount(pass);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiError catch (err) {
      if (mounted) setState(() => _error = err.detail);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Hesap silinemedi, tekrar dener misin?');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AlertDialog(
      title: const Text('Hesabını silmek istediğine emin misin?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Bu işlem geri alınamaz. Tüm işlemlerin, fişlerin, hedeflerin, aboneliklerin ve hafıza notların silinecek.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: c.mutedForeground, height: 1.5),
            ),
            if (widget.isParent) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.destructive.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: c.destructive.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  'Çocuk profilleri ve onlara ait tüm veriler de silinecek.',
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
            const SizedBox(height: 14),
            Text('Mevcut şifre', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            TextField(
              controller: _passwordCtrl,
              enabled: !_isSubmitting,
              obscureText: true,
              decoration: const InputDecoration(hintText: 'Şifreni gir'),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 12),
              ErrorCallout(message: _error!),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _isSubmitting
              ? null
              : () => Navigator.of(context).pop(false),
          child: const Text('Vazgeç'),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: c.destructive,
            foregroundColor: c.destructiveForeground,
          ),
          onPressed: _isSubmitting ? null : _submit,
          icon: _isSubmitting
              ? SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: c.destructiveForeground,
                  ),
                )
              : const Icon(LucideIcons.trash2, size: 15),
          label: const Text('Hesabımı kalıcı olarak sil'),
        ),
      ],
    );
  }
}
