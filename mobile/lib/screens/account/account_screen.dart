// ignore_for_file: use_build_context_synchronously

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/api_exception.dart';
import '../../core/format/tl_format.dart';
import '../../core/theme/app_palette.dart';
import '../../models/auth.dart';
import '../../state/app_state.dart';
import '../../widgets/forms.dart';
import '../../widgets/ledger.dart';
import 'memory_screen.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _name;
  late TextEditingController _email;
  final _currentPassword = TextEditingController();
  final _newPassword = TextEditingController();
  DateTime? _birthDate;
  String _financeLevel = 'beginner';
  bool _saving = false;
  String? _error;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController();
    _email = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    final user = context.read<AppState>().user;
    if (user != null) {
      _name.text = user.name;
      _email.text = user.email;
      _birthDate = TlFormat.parseDateTime(user.birthDate);
      _financeLevel = user.financeLevel == 'child'
          ? 'beginner'
          : user.financeLevel;
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _currentPassword.dispose();
    _newPassword.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_currentPassword.text.isNotEmpty && _newPassword.text.isEmpty) {
      setState(
        () => _error =
            'Şifre değiştirmek için mevcut ve yeni şifre birlikte gerekli.',
      );
      return;
    }
    if (_currentPassword.text.isEmpty && _newPassword.text.isNotEmpty) {
      setState(
        () => _error =
            'Şifre değiştirmek için mevcut ve yeni şifre birlikte gerekli.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final state = context.read<AppState>();
      final updated = await state.api.updateMe(
        AccountUpdateInput(
          name: _name.text.trim(),
          email: _email.text.trim(),
          birthDate: _birthDate == null
              ? null
              : TlFormat.toApiDate(_birthDate!),
          financeLevel: state.user?.role == 'child' ? null : _financeLevel,
          currentPassword: _currentPassword.text.isEmpty
              ? null
              : _currentPassword.text,
          newPassword: _newPassword.text.isEmpty ? null : _newPassword.text,
        ),
      );
      await state.updateUser(updated);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _currentPassword.clear();
        _newPassword.clear();
      });
      showAppSnack(context, 'Hesap bilgileri güncellendi.');
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _saving = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Hesap bilgileri güncellenemedi.';
        _saving = false;
      });
    }
  }

  Future<void> _export() async {
    try {
      final bytes = await context.read<AppState>().api.exportZip();
      final directory = await getTemporaryDirectory();
      final date = TlFormat.toApiDate(TlFormat.nowIstanbul())
          .replaceAll('-', '');
      final file = File('${directory.path}/cuzdan-kocu-verim-$date.zip');
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: 'Cüzdan Koçu verilerim',
        ),
      );
      if (mounted) showAppSnack(context, 'Verilerin indirildi.');
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message);
    } catch (_) {
      if (mounted) showAppSnack(context, 'Veriler indirilemedi.');
    }
  }

  Future<void> _deleteAccount() async {
    final state = context.read<AppState>();
    if (state.user?.isDemo ?? false) {
      showAppSnack(
        context,
        'Demo hesabı silinemez. Demo hesaplar jüri ve sunum için korunur.',
      );
      return;
    }
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hesabını silmek istediğine emin misin?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              state.isParent
                  ? 'Çocuk profilleri ve onlara ait tüm veriler de silinecek. Bu işlem geri alınamaz.'
                  : 'Tüm verilerin silinecek. Bu işlem geri alınamaz.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Mevcut şifre'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppPalette.of(context).destructive,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hesabımı kalıcı olarak sil'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      controller.dispose();
      return;
    }
    if (controller.text.trim().isEmpty) {
      controller.dispose();
      if (mounted) showAppSnack(context, 'Mevcut şifreni girer misin?');
      return;
    }
    try {
      await state.api.deleteMe(controller.text);
      await state.logout();
      if (mounted) showAppSnack(context, 'Hesabın silindi.');
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message);
    } finally {
      controller.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final palette = AppPalette.of(context);
    final user = state.user;
    if (user == null) return const SizedBox.shrink();
    return RefreshIndicator(
      onRefresh: () async {},
      color: palette.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
        children: [
          const StampLabel('Hesap', icon: Icons.person_outline),
          const SizedBox(height: 8),
          Text(
            state.isKid ? 'Profilim' : 'Hesabım',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Bilgilerini düzenle, verini indir veya koç hafızasını yönet.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          _ProfileHeader(user: user),
          const SizedBox(height: 12),
          LedgerSheet(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader(
                    eyebrow: 'Profil',
                    title: 'Hesap bilgileri',
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    controller: _name,
                    label: 'Ad soyad',
                    prefixIcon: Icons.badge_outlined,
                    validator: (value) =>
                        (value == null || value.trim().length < 2)
                        ? 'Adını en az iki karakter yazar mısın?'
                        : null,
                  ),
                  const FieldGap(),
                  AppTextField(
                    controller: _email,
                    label: 'E-posta',
                    keyboardType: TextInputType.emailAddress,
                    prefixIcon: Icons.alternate_email,
                    validator: (value) {
                      final text = value?.trim() ?? '';
                      if (!text.contains('@') || !text.contains('.')) {
                        return 'Geçerli bir e-posta girer misin?';
                      }
                      return null;
                    },
                  ),
                  const FieldGap(),
                  DateField(
                    value: _birthDate,
                    label: 'Doğum tarihi',
                    lastDate: TlFormat.nowIstanbul(),
                    onChanged: (value) => setState(() => _birthDate = value),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    user.age == null
                        ? 'Yaş otomatik hesaplanır.'
                        : '${user.age} yaş · ${user.ageStatus == 'minor' ? '18 yaş altı' : 'Yetişkin'}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  const FieldGap(),
                  DropdownButtonFormField<String>(
                    initialValue: _financeLevel,
                    decoration: const InputDecoration(
                      labelText: 'Finans seviyesi',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'beginner',
                        child: Text('Başlangıç'),
                      ),
                      DropdownMenuItem(
                        value: 'intermediate',
                        child: Text('Orta'),
                      ),
                      DropdownMenuItem(value: 'advanced', child: Text('İleri')),
                    ],
                    onChanged: user.financeLevel == 'child'
                        ? null
                        : (value) => setState(
                            () => _financeLevel = value ?? 'beginner',
                          ),
                  ),
                  if (user.role == 'child')
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Çocuk profili finans seviyesi aile ekranından yönetilir.',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                  const SizedBox(height: 12),
                  Text(
                    'Şifre değiştir',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 6),
                  AppTextField(
                    controller: _currentPassword,
                    label: 'Mevcut şifre',
                    obscureText: true,
                    prefixIcon: Icons.lock_outline,
                  ),
                  const FieldGap(),
                  AppTextField(
                    controller: _newPassword,
                    label: 'Yeni şifre',
                    hint: 'En az 8 karakter',
                    obscureText: true,
                    prefixIcon: Icons.lock_reset,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    ErrorNote(_error!),
                  ],
                  const SizedBox(height: 14),
                  PrimaryButton(
                    label: _saving ? 'Kaydediliyor...' : 'Bilgileri kaydet',
                    loading: _saving,
                    icon: Icons.save_outlined,
                    onPressed: _save,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  eyebrow: 'Tercihler',
                  title: 'Uygulama ayarları',
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Karanlık tema'),
                  subtitle: const Text('Aydınlık defter veya karanlık defter.'),
                  value: state.isDark,
                  onChanged: (value) => state.setThemeMode(
                    value ? ThemeMode.dark : ThemeMode.light,
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Haftalık özet e-postası'),
                  subtitle: Text(
                    state.weeklyEmail
                        ? 'Pazartesi sabahı özet e-postası planlandı (demo; gerçek e-posta gönderilmez).'
                        : 'Demo aşamasında gerçek e-posta gönderilmez; tercih yalnızca cihazına kaydedilir.',
                  ),
                  value: state.weeklyEmail,
                  onChanged: (value) async {
                    await state.setWeeklyEmail(value);
                    if (!mounted) return;
                    showAppSnack(
                      context,
                      value
                          ? 'Haftalık özet e-postası planlandı.'
                          : 'Haftalık özet e-postası kapatıldı.',
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  eyebrow: 'Veri sahipliği',
                  title: 'Verim benim',
                ),
                const SizedBox(height: 6),
                Text(
                  'Tüm işlem, abonelik ve hedef verini ZIP olarak indir. '
                  'CSV dosyaları Excel’de Türkçe karakterlerle açılır.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                PrimaryButton(
                  label: 'Verilerimi indir (ZIP)',
                  icon: Icons.download_outlined,
                  onPressed: _export,
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const MemoryScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.psychology_outlined, size: 17),
                  label: const Text('Koç hafızasını gör'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(eyebrow: 'Güvenlik', title: 'Oturum'),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    await state.logout();
                  },
                  icon: const Icon(Icons.logout, size: 17),
                  label: const Text('Çıkış yap'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          LedgerSheet(
            borderColor: palette.destructive.withValues(alpha: 0.4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(eyebrow: 'Tehlikeli bölge', title: 'Hesabı sil'),
                const SizedBox(height: 6),
                Text(
                  user.isDemo
                      ? 'Demo hesabı silinemez. Demo hesaplar jüri ve sunum için korunur.'
                      : 'Hesabını ve tüm verilerini kalıcı olarak sil.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: user.isDemo ? null : _deleteAccount,
                  icon: Icon(
                    Icons.delete_forever,
                    size: 17,
                    color: palette.destructive,
                  ),
                  label: Text(
                    'Hesabımı sil',
                    style: TextStyle(color: palette.destructive),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Cüzdan Koçu finansal danışman değildir. Bilgilendirir, bütçe '
            'alışkanlığı kazandırır ve senaryo simüle eder; yatırım tavsiyesi vermez.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: palette.mutedForeground),
          ),
        ],
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.user});

  final AuthUser user;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final initials = user.name
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .map((part) => part.substring(0, 1))
        .take(2)
        .join()
        .toUpperCase();
    return LedgerSheet(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: palette.primary,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: Text(
                initials,
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(color: palette.primaryForeground),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        user.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    if (user.isDemo) ...[
                      const SizedBox(width: 6),
                      const StatusPill(label: 'Demo', color: Colors.amber),
                    ],
                  ],
                ),
                Text(user.email, style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 6,
                  children: [
                    StatusPill(label: user.roleLabel, color: palette.primary),
                    StatusPill(
                      label: user.financeLevelLabel,
                      color: palette.mutedForeground,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
