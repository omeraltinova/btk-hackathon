// ignore_for_file: curly_braces_in_flow_control_structures, use_build_context_synchronously
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/api_service.dart';
import '../core/auth_store.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import '../widgets/ledger.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  List<DemoAccount> _demo = [];
  bool _loadingDemo = true;
  bool _busy = false;
  String? _error;

  ApiService get _api {
    final auth = context.read<AuthStore>();
    return ApiService(ApiClient(baseUrl: _baseUrl(), tokenProvider: () async => auth.effectiveToken));
  }

  String _baseUrl() {
    const fromDefine = String.fromEnvironment('API_URL');
    if (fromDefine.isNotEmpty) return fromDefine;
    return 'http://localhost:8000';
  }

  @override
  void initState() {
    super.initState();
    _loadDemo();
  }

  Future<void> _loadDemo() async {
    try {
      // ApiService needs a client even for public endpoint.
      final tmp = ApiService(ApiClient(baseUrl: _baseUrl(), tokenProvider: () async => null));
      final list = await tmp.demoAccounts();
      if (mounted) setState(() {
        _demo = list;
        _loadingDemo = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingDemo = false);
    }
  }

  Future<void> _login({String? email, String? password}) async {
    final e = email ?? _email.text.trim();
    final p = password ?? _password.text;
    if (e.isEmpty || p.isEmpty) {
      setState(() => _error = 'E-posta ve şifre gerekli.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final resp = await _api.login(e, p);
      await context.read<AuthStore>().setSession(resp);
    } on ApiException catch (ex) {
      setState(() => _error = ex.detail);
    } catch (_) {
      setState(() => _error = 'Giriş yapılamadı, tekrar dener misin?');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<DemoAccount> _bucket(String label) {
    return _demo.where((a) => a.familyLabel == label || _matches(a, label)).toList();
  }

  bool _matches(DemoAccount a, String label) {
    if (label == 'Aile — Ebeveynler') return a.role == 'parent';
    if (label == 'Aile — 18 yaş altı çocuklar') return a.ageStatus == 'minor';
    if (label == 'Aile — 18 yaş üstü çocuklar') return a.role == 'child' && a.ageStatus != 'minor';
    if (label == 'Bireysel hesap') return a.role == 'individual';
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: centeredColumn(
          ListView(padding: const EdgeInsets.all(20), children: [
            LedgerSheet(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                StampChip(label: 'Giriş fişi'),
                const SizedBox(height: 12),
                Text("Cüzdan Koçu'na giriş", style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                const Text('E-posta adresin ve şifrenle giriş yap.'),
                const SizedBox(height: 16),
                TextField(controller: _email, decoration: const InputDecoration(labelText: 'E-posta'), keyboardType: TextInputType.emailAddress),
                const SizedBox(height: 12),
                TextField(controller: _password, obscureText: true, decoration: const InputDecoration(labelText: 'Şifre')),
                if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
                const SizedBox(height: 16),
                FilledButton(onPressed: _busy ? null : () => _login(), child: Text(_busy ? 'Giriş yapılıyor…' : 'Giriş yap')),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RegisterScreen())),
                  child: const Text('Hesap oluştur'),
                ),
              ]),
            ),
            const SizedBox(height: 20),
            Text('Demo hesaplar', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (_loadingDemo) const LoadingView(message: 'Demo hesaplar yükleniyor…'),
            if (!_loadingDemo && _demo.isEmpty) const EmptyView(title: 'Demo hesaplar yüklenemedi', body: 'E-posta ile giriş yapabilirsin.'),
            for (final label in ['Aile — Ebeveynler', 'Aile — 18 yaş altı çocuklar', 'Aile — 18 yaş üstü çocuklar', 'Bireysel hesap']) ...[
              if (_bucket(label).isNotEmpty) ...[
                Text(label, style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final a in _bucket(label))
                    ActionChip(
                      label: Text('${a.name}\n${a.tagline}'),
                      onPressed: () => _login(email: a.email, password: a.password),
                    ),
                ]),
                const SizedBox(height: 12),
              ],
            ],
          ]),
        ),
      ),
    );
  }
}
