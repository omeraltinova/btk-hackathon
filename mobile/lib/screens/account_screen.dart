import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/api_client.dart';
import '../core/auth_store.dart';
import '../core/formatters.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import 'memory_screen.dart';
import 'shell.dart';

/// Profile settings + data export + account deletion.
/// Web parity: `AccountClient` on `/account`.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _currentPassword = TextEditingController();
  final _newPassword = TextEditingController();
  DateTime? _birthDate;
  String _level = 'beginner';
  bool _busy = false;
  bool _exporting = false;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      final user = context.read<AuthStore>().currentUser;
      if (user != null) {
        _name.text = user.name;
        _email.text = user.email;
        if (user.financeLevel != 'child') _level = user.financeLevel;
        if (user.birthDate != null) {
          try {
            _birthDate = DateTime.parse(user.birthDate!);
          } catch (_) {}
        }
        _loaded = true;
      }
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
    if (_name.text.trim().length < 2) {
      showSnack(context, 'Adı kontrol eder misin?', error: true);
      return;
    }
    if (!_email.text.contains('@')) {
      showSnack(context, 'E-postayı kontrol eder misin?',
          error: true);
      return;
    }
    if ((_currentPassword.text.isNotEmpty ||
            _newPassword.text.isNotEmpty) &&
        (_currentPassword.text.isEmpty ||
            _newPassword.text.length < 8)) {
      showSnack(
          context,
          'Şifre değiştirmek için mevcut şifreni ve en az 8 karakterlik yeni şifreni yaz.',
          error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final auth = context.read<AuthStore>();
      final updated = await auth.guard(() => auth.parentApi.updateMe({
            'name': _name.text.trim(),
            'email': _email.text.trim(),
            'birth_date': _birthDate == null
                ? null
                : '${_birthDate!.year}-${_birthDate!.month.toString().padLeft(2, '0')}-${_birthDate!.day.toString().padLeft(2, '0')}',
            'finance_level': _level,
            if (_currentPassword.text.isNotEmpty) ...{
              'current_password': _currentPassword.text,
              'new_password': _newPassword.text,
            },
          }));
      if (!mounted) return;
      showSnack(
          context, '${updated.name}, profilin güncellendi.');
      setState(() {
        _currentPassword.clear();
        _newPassword.clear();
      });
      await auth.refreshMe();
    } on ApiError catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export() async {
    setState(() => _exporting = true);
    try {
      final bytes =
          await context.read<AuthStore>().api.exportAll();
      final now = DateTime.now();
      final name =
          'cuzdan-kocu-verim-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}.zip';
      final dir = await getTemporaryDirectory();
      final path = '${dir.path}/$name';
      await File(path).writeAsBytes(bytes);
      if (mounted) {
        await SharePlus.instance.share(ShareParams(
          files: [XFile(path)],
          subject: 'Cüzdan Koçu verilerim',
        ));
      }
    } on ApiError catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _deleteAccount(AuthUser user) async {
    if (user.isDemo) {
      showSnack(context,
          'Demo hesaplar silinemez; gerçek bir hesapla dene.',
          error: true);
      return;
    }
    final password = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hesap silinsin mi?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              user.role == 'parent'
                  ? 'Hesabın, çocuk profillerin ve tüm veriler kalıcı olarak silinecek. Bu işlem geri alınamaz.'
                  : 'Hesabın ve tüm verilerin kalıcı olarak silinecek. Bu işlem geri alınamaz.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: password,
              obscureText: true,
              decoration: const InputDecoration(
                  labelText: 'Mevcut şifren (onay için)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor:
                    Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Hesabı sil'),
          ),
        ],
      ),
    );
    if (confirmed != true || password.text.isEmpty) {
      password.dispose();
      return;
    }
    try {
      // ignore: use_build_context_synchronously
      await context.read<AuthStore>().api.deleteMe(password.text);
      password.dispose();
      // ignore: use_build_context_synchronously
      await context.read<AuthStore>().signOut();
    } on ApiError catch (e) {
      password.dispose();
      // ignore: use_build_context_synchronously
      showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthStore>();
    final user = auth.currentUser;
    final kid = auth.isKid;
    if (user == null) {
      return const Scaffold(
          body: LoadingView(label: 'Yükleniyor…'));
    }
    final chips = [
      user.role == 'parent'
          ? 'Ebeveyn'
          : user.role == 'child'
              ? 'Çocuk'
              : 'Bireysel',
      if (user.age != null) '${user.age} yaş',
      if (user.ageStatus == 'minor') 'Çocuk modu',
      switch (user.financeLevel) {
        'child' => 'Seviye: Çocuk',
        'beginner' => 'Seviye: Başlangıç',
        'intermediate' => 'Seviye: Orta',
        'advanced' => 'Seviye: İleri',
        _ => 'Seviye: ${user.financeLevel}',
      },
      if (user.isDemo) 'Demo',
    ];
    return Scaffold(
      appBar: CkAppBar(title: kid ? 'Profilim' : 'Hesap'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 6,
            children: [
              for (final chip in chips) Chip(label: Text(chip)),
            ],
          ),
          const SizedBox(height: 12),
          LedgerCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTitle(
                    eyebrow: 'Profil', title: 'Bilgilerin'),
                const SizedBox(height: 10),
                TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Ad soyad',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'E-posta',
                    prefixIcon: Icon(Icons.mail_outline),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _birthDate ??
                          DateTime.now().subtract(
                              const Duration(days: 365 * 25)),
                      firstDate: DateTime(1900),
                      lastDate: DateTime.now(),
                      helpText: 'Doğum tarihi',
                    );
                    if (picked != null) {
                      setState(() => _birthDate = picked);
                    }
                  },
                  icon: const Icon(Icons.cake_outlined),
                  label: Text(_birthDate == null
                      ? 'Doğum tarihi seç'
                      : 'Doğum: ${formatPickedDate(_birthDate!)}'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _level,
                  decoration: const InputDecoration(
                    labelText: 'Finans seviyesi',
                    prefixIcon:
                        Icon(Icons.school_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(
                        value: 'beginner',
                        child: Text('Başlangıç')),
                    DropdownMenuItem(
                        value: 'intermediate',
                        child: Text('Orta')),
                    DropdownMenuItem(
                        value: 'advanced',
                        child: Text('İleri')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _level = value);
                    }
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _currentPassword,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Mevcut şifre (değiştireceksen)',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _newPassword,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Yeni şifre (en az 8 karakter)',
                    prefixIcon:
                        Icon(Icons.lock_reset_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _busy ? null : _save,
                  child: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2))
                      : const Text('Profili kaydet'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.psychology_outlined),
              title: const Text('Koçun hafızası',
                  style:
                      TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text(
                  'Koçun senin hakkında hatırladıklarını gör ve sil'),
              trailing:
                  const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => const MemoryScreen()),
              ),
            ),
          ),
          const SizedBox(height: 8),
          LedgerCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionTitle(
                    eyebrow: 'Verilerin senin',
                    title: 'Dışa aktarma'),
                const SizedBox(height: 6),
                const Text(
                    'Tüm işlemlerin, aboneliklerin ve hedeflerin tek ZIP dosyasında (CSV).'),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _exporting ? null : _export,
                  icon: _exporting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2))
                      : const Icon(
                          Icons.download_outlined),
                  label: const Text('Verilerimi indir (ZIP)'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context)
                  .colorScheme
                  .error
                  .withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: Theme.of(context)
                      .colorScheme
                      .error
                      .withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tehlikeli bölge',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context)
                            .colorScheme
                            .error,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  user.role == 'parent'
                      ? 'Hesabını silersen çocuk profillerin de silinir.'
                      : 'Hesabını silersen tüm verilerin silinir.',
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      foregroundColor:
                          Theme.of(context)
                              .colorScheme
                              .error),
                  onPressed: user.isDemo
                      ? null
                      : () => _deleteAccount(user),
                  icon:
                      const Icon(Icons.delete_forever_outlined),
                  label: Text(user.isDemo
                      ? 'Demo hesap silinemez'
                      : 'Hesabı sil'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Pretty-prints memory JSON values (shared with memory screen).
String prettyJson(Map<String, dynamic> value) {
  const encoder = JsonEncoder.withIndent('  ');
  try {
    return encoder.convert(value);
  } catch (_) {
    return '$value';
  }
}
