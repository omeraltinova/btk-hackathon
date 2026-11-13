import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/format/tr_format.dart';
import '../../core/theme/app_colors.dart';
import '../../data/api_client.dart';

import '../../data/models/user.dart';
import '../../providers/data_providers.dart';
import '../../providers/providers.dart';
import '../../widgets/common.dart';

/// Hesap: profile edit, kid-mode badge, memory viewer link, data export,
/// account deletion, auto-TTS preference, weekly email toggle (mock).
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _currentPassword = TextEditingController();
  final TextEditingController _newPassword = TextEditingController();
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  String _financeLevel = 'beginner';
  bool _editing = false;
  bool _saving = false;
  bool _weeklyEmail = false;
  bool _exporting = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _currentPassword.dispose();
    _newPassword.dispose();
    super.dispose();
  }

  void _fillFromUser(AuthUser user) {
    _name.text = user.name;
    _email.text = user.email;
    _financeLevel = user.financeLevel == 'child' ? 'beginner' : user.financeLevel;
  }

  Future<void> _saveProfile() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final Map<String, dynamic> body = {
      'name': _name.text.trim(),
      'email': _email.text.trim(),
      'finance_level': _financeLevel,
    };
    if (_newPassword.text.isNotEmpty) {
      body['current_password'] = _currentPassword.text;
      body['new_password'] = _newPassword.text;
    }
    try {
      await ref.read(authRepoProvider).updateMe(body);
      await ref.read(sessionProvider.notifier).refreshActiveUser();
      bumpDataVersion(ref);
      if (mounted) {
        setState(() {
          _editing = false;
          _currentPassword.clear();
          _newPassword.clear();
        });
        showToast(context, 'Hesap bilgileri güncellendi');
      }
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.detail, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _exportData() async {
    setState(() => _exporting = true);
    try {
      final List<int> bytes = await ref.read(mediaRepoProvider).downloadExportZip();
      final Directory dir = await getTemporaryDirectory();
      final File file = File(
        '${dir.path}/cuzdan-kocu-verilerim-${DateTime.now().millisecondsSinceEpoch}.zip',
      );
      await file.writeAsBytes(bytes);
      await Share.shareXFiles([XFile(file.path)], subject: 'Cüzdan Koçu veri dökümü');
      if (mounted) showToast(context, 'Veri dökümü hazır');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.detail, error: true);
    } catch (_) {
      if (mounted) showToast(context, 'Döküm alınamadı, tekrar dener misin?', error: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _deleteAccount() async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Hesabı sil'),
        content: const Text(
          'Hesabın, aile üyeleri (çocuk hesapları) ve tüm verilerin kalıcı olarak '
          'silinecek. Bu işlem geri alınamaz. Devam edelim mi?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Vazgeç')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: context.palette.destructive),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Hesabımı sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(authRepoProvider).deleteMe();
      await ref.read(sessionProvider.notifier).logout();
      if (mounted) context.go('/login');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.detail, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    final SessionState? session = ref.watch(sessionProvider).valueOrNull;
    final AuthUser? user = session?.effectiveUser;
    final bool isKid = ref.watch(kidModeProvider);
    final bool autoTts = ref.watch(autoTtsProvider).valueOrNull ?? false;

    if (user == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!_editing && _name.text.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _fillFromUser(user));
    }

    return Scaffold(
      backgroundColor: p.background,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // Profile header
          HardShadowCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: p.primary,
                      child: Text(
                        TrFormat.initials(user.name),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: p.onPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.name,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: p.foreground,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user.email,
                            style: TextStyle(fontSize: 12, color: p.mutedForeground),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              _chip(p, user.roleLabel),
                              if (user.isDemo) _chip(p, 'Demo'),
                              if (user.age != null) _chip(p, '${user.age} yaş'),
                              if (user.isMinor) _chip(p, 'Çocuk modu'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Kid-mode badge strip (v0.31)
          if (isKid)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: HardShadowCard(
                color: p.accent.withValues(alpha: 0.25),
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Text('🏅', style: TextStyle(fontSize: 22)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Kumbara şampiyanı — her hafta bir hedefe yaklaş!',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: p.foreground,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Preferences
          SectionHeader(title: 'Tercihler'),
          HardShadowCard(
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Koç yanıtlarını sesli oku',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.foreground),
                  ),
                  subtitle: Text(
                    'Çocuk modunda varsayılan olarak açıktır.',
                    style: TextStyle(fontSize: 11.5, color: p.mutedForeground),
                  ),
                  value: autoTts,
                  onChanged: (bool v) => ref.read(autoTtsProvider.notifier).set(v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Haftalık e-posta özeti',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.foreground),
                  ),
                  subtitle: Text(
                    'Demo tercihi — gerçek e-posta gönderilmez, bu cihazda saklanır.',
                    style: TextStyle(fontSize: 11.5, color: p.mutedForeground),
                  ),
                  value: _weeklyEmail,
                  onChanged: (bool v) {
                    setState(() => _weeklyEmail = v);
                    showToast(context, 'Tercih kaydedildi (demo)');
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Profile edit
          SectionHeader(
            title: 'Hesap bilgileri',
            trailing: _editing ? null : 'Düzenle',
            onTrailingTap: _editing ? null : () => setState(() => _editing = true),
          ),
          HardShadowCard(
            child: _editing
                ? Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _name,
                          decoration: const InputDecoration(labelText: 'Ad soyad', isDense: true),
                          validator: (String? v) =>
                              (v == null || v.trim().length < 2) ? 'Adını yazabilir misin?' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _email,
                          decoration: const InputDecoration(labelText: 'E-posta', isDense: true),
                          validator: (String? v) =>
                              (v == null || !v.contains('@')) ? 'Geçerli bir e-posta gir.' : null,
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: _financeLevel,
                          decoration: const InputDecoration(labelText: 'Finans seviyesi', isDense: true),
                          items: const [
                            DropdownMenuItem(value: 'beginner', child: Text('Başlangıç')),
                            DropdownMenuItem(value: 'intermediate', child: Text('Orta')),
                            DropdownMenuItem(value: 'advanced', child: Text('İleri')),
                          ],
                          onChanged: (String? v) => setState(() => _financeLevel = v ?? 'beginner'),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Şifre değiştir (isteğe bağlı)',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.mutedForeground),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _currentPassword,
                          obscureText: true,
                          decoration: const InputDecoration(labelText: 'Mevcut şifre', isDense: true),
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _newPassword,
                          obscureText: true,
                          decoration: const InputDecoration(labelText: 'Yeni şifre', isDense: true),
                          validator: (String? v) =>
                              (v != null && v.isNotEmpty && v.length < 6)
                                  ? 'Yeni şifre en az 6 karakter olmalı.'
                                  : null,
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => setState(() {
                                  _editing = false;
                                  _fillFromUser(user);
                                }),
                                child: const Text('Vazgeç'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton(
                                onPressed: _saving ? null : _saveProfile,
                                child: _saving
                                    ? SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2.2, color: p.onPrimary),
                                      )
                                    : const Text('Kaydet'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _infoRow(p, 'Ad', user.name),
                      _infoRow(p, 'E-posta', user.email),
                      _infoRow(
                        p,
                        'Finans seviyesi',
                        switch (user.financeLevel) {
                          'beginner' => 'Başlangıç',
                          'intermediate' => 'Orta',
                          'advanced' => 'İleri',
                          'child' => 'Çocuk',
                          _ => user.financeLevel,
                        },
                      ),
                      if (user.birthDate != null)
                        _infoRow(p, 'Doğum tarihi', TrFormat.date(DateTime.parse(user.birthDate!))),
                    ],
                  ),
          ),
          const SizedBox(height: 16),

          // Memory viewer
          SectionHeader(title: 'Koç hafızası'),
          HardShadowCard(
            onTap: () => context.go('/account/memory'),
            child: Row(
              children: [
                Icon(Icons.psychology_outlined, size: 20, color: p.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Koçun senin hakkında hatırladıkları',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.foreground),
                  ),
                ),
                Icon(Icons.arrow_forward_ios, size: 14, color: p.mutedForeground),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Data ownership (P6)
          SectionHeader(title: 'Veri sahipliği'),
          HardShadowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  onPressed: _exporting ? null : _exportData,
                  icon: _exporting
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: p.mutedForeground),
                        )
                      : const Icon(Icons.download_outlined, size: 18),
                  label: const Text('Tüm verilerimi indir (ZIP)'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: p.destructive),
                  onPressed: _deleteAccount,
                  icon: const Icon(Icons.delete_forever_outlined, size: 18),
                  label: const Text('Hesabımı sil'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () async {
              final BuildContext navContext = context;
              await ref.read(sessionProvider.notifier).logout();
              if (!navContext.mounted) return;
              GoRouter.of(navContext).go('/login');
            },
            icon: const Icon(Icons.logout, size: 18),
            label: const Text('Çıkış yap'),
          ),
        ],
      ),
    );
  }

  Widget _chip(LedgerPalette p, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: p.muted.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: p.mutedForeground,
          ),
        ),
      );

  Widget _infoRow(LedgerPalette p, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: TextStyle(fontSize: 13, color: p.mutedForeground)),
            Text(
              value,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.foreground),
            ),
          ],
        ),
      );
}
