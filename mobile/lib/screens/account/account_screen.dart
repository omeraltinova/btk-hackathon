import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/api_client.dart';
import '../../core/storage/session_store.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/ledger_widgets.dart';
import '../../state/app_state.dart';
import 'memory_screen.dart';

/// Hesap / Profilim — `/account` counterpart: profile edit, export, family
/// switch-back, theme toggle, delete account, memory viewer entry.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  late final TextEditingController _name;
  String _financeLevel = 'beginner';
  bool _emailSummary = false;
  bool _saving = false;
  bool _exporting = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    final user = context.read<AppState>().effectiveUser;
    _name = TextEditingController(text: user?.name ?? '');
    // AccountUpdateRequest only accepts beginner/intermediate/advanced —
    // same coercion the web applies to 'child' profiles.
    final level = user?.financeLevel;
    _financeLevel = (level == null || level == 'child')
        ? 'beginner'
        : level;
    // Same client-side pref as the web's
    // `cuzdan-kocu.email-summary.enabled` — no backend field.
    SessionStore.readWeeklyEmailSummary()
        .then((v) => mounted ? setState(() => _emailSummary = v) : null);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _toast(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m)));

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      await context.read<AppState>().updateMe({
        'name': _name.text.trim(),
        'finance_level': _financeLevel,
      });
      setState(() => _message = 'Profil güncellendi.');
    } on ApiError catch (e) {
      setState(() => _message = e.detail);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _export() async {
    setState(() => _exporting = true);
    try {
      final bytes = await context
          .read<AppState>()
          .api
          .downloadBytes('/api/exports/all.zip');
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(bytes),
              name: 'cuzdan-kocu-veriler.zip',
              mimeType: 'application/zip',
            ),
          ],
          subject: 'Cüzdan Koçu verilerim',
        ),
      );
    } on ApiError catch (e) {
      _toast(e.detail);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _deleteAccount() async {
    final password = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hesabı sil'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Bu işlem geri alınamaz. Tüm verilerin silinir. '
              'Onaylamak için şifreni gir.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: password,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Şifre'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor:
                    Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hesabı sil'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final appState = context.read<AppState>();
    try {
      await appState.deleteMe(password.text);
      await appState.logout();
    } on ApiError catch (e) {
      _toast(e.detail);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final state = context.watch<AppState>();
    final user = state.effectiveUser;
    final isKid = state.isKidMode;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        LedgerCard(
          binderHoles: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StampLabel(isKid ? 'Profilim' : 'Hesap Bilgileri'),
              const SizedBox(height: 12),
              if (user != null) ...[
                Text(user.email,
                    style: TextStyle(
                        fontSize: 12.5,
                        color: palette.mutedForeground)),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'İsim'),
              ),
              const SizedBox(height: 10),
              if (!isKid)
                DropdownButtonFormField<String>(
                  initialValue: _financeLevel,
                  decoration: const InputDecoration(
                      labelText: 'Finans seviyesi'),
                  items: const [
                    DropdownMenuItem(
                        value: 'beginner', child: Text('Başlangıç')),
                    DropdownMenuItem(
                        value: 'intermediate', child: Text('Orta')),
                    DropdownMenuItem(
                        value: 'advanced', child: Text('İleri')),
                  ],
                  onChanged: (v) =>
                      setState(() => _financeLevel = v ?? 'beginner'),
                ),
              if (_message != null) ...[
                const SizedBox(height: 8),
                Text(_message!,
                    style: TextStyle(
                        color: palette.primary,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5)),
              ],
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: const Text('Kaydet'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        LedgerCard(
          ledgerLines: false,
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Karanlık tema',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                secondary: Icon(
                    state.isDark
                        ? Icons.dark_mode
                        : Icons.light_mode),
                value: state.isDark,
                onChanged: (v) => state.setThemeMode(
                    v ? ThemeMode.dark : ThemeMode.light),
              ),
              if (!isKid)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary:
                      const Icon(Icons.mail_outline_rounded),
                  title: const Text('Haftalık e-posta özeti',
                      style:
                          TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text(
                      'Her pazar özetini e-posta ile al'),
                  value: _emailSummary,
                  onChanged: (v) {
                    setState(() => _emailSummary = v);
                    SessionStore.saveWeeklyEmailSummary(v);
                  },
                ),
              if (!isKid)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.psychology_outlined),
                  title: const Text('Koç hafızası',
                      style:
                          TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text(
                      'Koçun senin hakkında hatırladıkları'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const MemoryScreen()),
                  ),
                ),
              if (!isKid)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.download_outlined),
                  title: const Text('Verilerimi indir',
                      style:
                          TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Tüm kayıtlar ZIP olarak'),
                  trailing: _exporting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2))
                      : const Icon(Icons.chevron_right),
                  onTap: _exporting ? null : _export,
                ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.logout_rounded,
                    color: palette.destructive),
                title: Text('Çıkış yap',
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: palette.destructive)),
                onTap: () => state.logout(),
              ),
            ],
          ),
        ),
        if (!isKid && !state.hasActiveChild) ...[
          const SizedBox(height: 14),
          LedgerCard(
            ledgerLines: false,
            color: palette.destructive.withValues(alpha: 0.06),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tehlikeli bölge',
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: palette.destructive)),
                const SizedBox(height: 6),
                Text(
                  'Hesabını silersen tüm işlemlerin, hedeflerin ve '
                  'sohbetlerin kalıcı olarak kaldırılır.',
                  style: TextStyle(
                      fontSize: 12,
                      color: palette.mutedForeground),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: _deleteAccount,
                  style: OutlinedButton.styleFrom(
                      foregroundColor: palette.destructive,
                      side: BorderSide(color: palette.destructive)),
                  child: const Text('Hesabı sil'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
