// ignore_for_file: deprecated_member_use, use_build_context_synchronously
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/api_service.dart';
import '../core/auth_store.dart';
import '../widgets/common.dart';
import '../widgets/ledger.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _birth = TextEditingController();
  String _role = 'individual';
  bool _busy = false;
  String? _error;

  String _baseUrl() {
    const fromDefine = String.fromEnvironment('API_URL');
    if (fromDefine.isNotEmpty) return fromDefine;
    return 'http://localhost:8000';
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final api = ApiService(ApiClient(baseUrl: _baseUrl(), tokenProvider: () async => null));
      final resp = await api.register(
        name: _name.text.trim(),
        email: _email.text.trim(),
        password: _password.text,
        role: _role,
        birthDate: _birth.text.trim().isEmpty ? null : _birth.text.trim(),
      );
      await context.read<AuthStore>().setSession(resp);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      setState(() => _error = e.detail);
    } catch (_) {
      setState(() => _error = 'Hesap oluşturulamadı.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kayıt')),
      body: centeredColumn(
        ListView(padding: const EdgeInsets.all(20), children: [
          LedgerSheet(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              StampChip(label: 'Kayıt fişi'),
              const SizedBox(height: 12),
              Text('Cüzdan Koçu hesabı oluştur', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 16),
              TextField(controller: _name, decoration: const InputDecoration(labelText: 'Ad soyad')),
              const SizedBox(height: 12),
              TextField(controller: _email, decoration: const InputDecoration(labelText: 'E-posta'), keyboardType: TextInputType.emailAddress),
              const SizedBox(height: 12),
              TextField(controller: _password, obscureText: true, decoration: const InputDecoration(labelText: 'Şifre (en az 8 karakter)')),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _role,
                decoration: const InputDecoration(labelText: 'Hesap türü'),
                items: const [
                  DropdownMenuItem(value: 'individual', child: Text('Bireysel')),
                  DropdownMenuItem(value: 'parent', child: Text('Ebeveyn')),
                ],
                onChanged: (v) => setState(() => _role = v ?? 'individual'),
              ),
              const SizedBox(height: 12),
              TextField(controller: _birth, decoration: const InputDecoration(labelText: 'Doğum tarihi (gg.aa.yyyy)', hintText: '15.05.2002')),
              if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
              const SizedBox(height: 16),
              FilledButton(onPressed: _busy ? null : _submit, child: Text(_busy ? 'Oluşturuluyor…' : 'Hesap oluştur')),
              const SizedBox(height: 8),
              const Text('Oturum 7 gün boyunca geçerli kalır.', style: TextStyle(fontSize: 12)),
            ]),
          ),
        ]),
      ),
    );
  }
}
