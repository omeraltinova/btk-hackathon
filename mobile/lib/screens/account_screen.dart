// ignore_for_file: use_build_context_synchronously
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/api_service.dart';
import '../core/auth_store.dart';
import '../widgets/common.dart';
import '../widgets/ledger.dart';
import 'memory_screen.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, required this.api});
  final ApiService api;
  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _birth = TextEditingController();
  final _current = TextEditingController();
  final _new = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final me = await widget.api.me();
      _name.text = me.name;
      _email.text = me.email;
      _birth.text = me.birthDate?.split('T').first ?? '';
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthStore>();
    return centeredColumn(
      ListView(padding: const EdgeInsets.all(16), children: [
        LedgerSheet(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const StampChip(label: 'Hesap'),
            const SizedBox(height: 12),
            Text('Hesap bilgileri', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            TextField(controller: _name, decoration: const InputDecoration(labelText: 'Ad')),
            const SizedBox(height: 12),
            TextField(controller: _email, decoration: const InputDecoration(labelText: 'E-posta')),
            const SizedBox(height: 12),
            TextField(controller: _birth, decoration: const InputDecoration(labelText: 'Doğum tarihi (gg.aa.yyyy)')),
            const SizedBox(height: 16),
            FilledButton(onPressed: _busy ? null : _save, child: const Text('Kaydet')),
          ]),
        ),
        const SizedBox(height: 16),
        LedgerSheet(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Şifre değiştir', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            TextField(controller: _current, obscureText: true, decoration: const InputDecoration(labelText: 'Mevcut şifre')),
            const SizedBox(height: 12),
            TextField(controller: _new, obscureText: true, decoration: const InputDecoration(labelText: 'Yeni şifre')),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _busy ? null : _change, child: const Text('Şifreyi değiştir')),
          ]),
        ),
        const SizedBox(height: 16),
        SwitchListTile(
          title: const Text('Haftalık e-posta özeti (demo tercih)'),
          value: auth.emailWeekly,
          onChanged: auth.setEmailWeekly,
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _export,
          icon: const Icon(Icons.download),
          label: const Text('Verilerimi indir (ZIP)'),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemoryScreen(api: widget.api))),
          icon: const Icon(Icons.memory),
          label: const Text("Koçun hafızası"),
        ),
        const SizedBox(height: 24),
        TextButton(
          onPressed: _delete,
          child: Text('Hesabı sil', style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
      ]),
    );
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await widget.api.updateMe({'name': _name.text.trim(), 'email': _email.text.trim()});
      if (mounted) showTurkishSnack(context, 'Hesap bilgileri güncellendi.');
    } catch (e) {
      if (mounted) showTurkishSnack(context, e is ApiException ? e.detail : 'Güncellenemedi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _change() async {
    try {
      await widget.api.updateMe({'current_password': _current.text, 'new_password': _new.text});
      if (mounted) showTurkishSnack(context, 'Şifre güncellendi.');
    } catch (e) {
      if (mounted) showTurkishSnack(context, e is ApiException ? e.detail : 'Şifre değiştirilemedi.');
    }
  }

  Future<void> _export() async {
    try {
      final bytes = await widget.api.exportZip();
      final dir = await _tempDir();
      final file = File('${dir.path}/cuzdan-export.zip');
      await file.writeAsBytes(bytes);
      if (mounted) showTurkishSnack(context, 'Verilerin indirildi (${bytes.length} bayt).');
    } catch (e) {
      if (mounted) showTurkishSnack(context, e is ApiException ? e.detail : 'İndirilemedi.');
    }
  }

  Future<Directory> _tempDir() async {
    final d = Directory.systemTemp.createTemp('cuzdan');
    return d;
  }

  Future<void> _delete() async {
    final pwd = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hesabı sil'),
        content: TextField(controller: pwd, obscureText: true, decoration: const InputDecoration(labelText: 'Şifreni doğrula')),
        actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil'))],
      ),
    );
    if (ok != true) return;
    final auth = context.read<AuthStore>();
    try {
      await widget.api.deleteMe(pwd.text);
      await auth.logout();
    } catch (e) {
      if (mounted) showTurkishSnack(context, e is ApiException ? e.detail : 'Silinemedi.');
    }
  }
}
