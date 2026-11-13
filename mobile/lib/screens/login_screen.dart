import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/auth_store.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import 'register_screen.dart';

/// Login screen with demo-account picker.
/// Web parity: `LoginForm` — demo grid grouped by role + email/password form.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  List<DemoAccount>? _demos;
  String? _demoError;

  @override
  void initState() {
    super.initState();
    _loadDemos();
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _loadDemos() async {
    try {
      final demos =
          await context.read<AuthStore>().api.demoAccounts();
      if (mounted) setState(() => _demos = demos);
    } on ApiError catch (e) {
      if (mounted) setState(() => _demoError = e.message);
    }
  }

  Future<void> _signIn(String email, String password) async {
    final auth = context.read<AuthStore>();
    setState(() => _busy = true);
    try {
      final response = await auth.api.login(email, password);
      await auth.signInWithToken(response);
    } on ApiError catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _submitForm() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    _signIn(_email.text.trim(), _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              // Brand hero
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(16),
                        topRight: Radius.circular(16),
                        bottomLeft: Radius.circular(16),
                        bottomRight: Radius.circular(8),
                      ),
                    ),
                    child: Icon(Icons.wallet,
                        color: scheme.onPrimary, size: 26),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Cüzdan Koçu',
                            style: text.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800)),
                        Text('Ev bütçesi defteri',
                            style: text.bodyMedium?.copyWith(
                                color: text.bodySmall?.color
                                    ?.withValues(alpha: 0.7))),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Fişini tara, koçunla konuş, ailece biriktir.',
                style: text.bodyMedium,
              ),
              const SizedBox(height: 20),
              // Demo picker
              const StampLabel(
                  text: 'Demo hesaplar', icon: Icons.bolt_outlined),
              const SizedBox(height: 10),
              if (_demos == null && _demoError == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_demos != null)
                ..._demos!.map((demo) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        enabled: !_busy,
                        leading: CircleAvatar(
                          backgroundColor:
                              scheme.secondary.withValues(alpha: 0.6),
                          child: Text(
                            demo.name.isNotEmpty
                                ? demo.name[0].toUpperCase()
                                : '?',
                            style: TextStyle(
                                color: scheme.onSecondary,
                                fontWeight: FontWeight.w800),
                          ),
                        ),
                        title: Text(demo.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(demo.tagline.isNotEmpty
                            ? demo.tagline
                            : demo.email),
                        trailing: _busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.login),
                        onTap: () => _signIn(demo.email, demo.password),
                      ),
                    )),
              if (_demoError != null)
                Text(_demoError!,
                    style: text.bodySmall?.copyWith(color: scheme.error)),
              const SizedBox(height: 20),
              const StampLabel(
                  text: 'Giriş fişi', icon: Icons.receipt_long_outlined),
              const SizedBox(height: 10),
              LedgerCard(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'E-posta',
                          prefixIcon: Icon(Icons.mail_outline),
                        ),
                        validator: (value) {
                          if (value == null ||
                              !value.contains('@') ||
                              value.trim().length < 3) {
                            return 'Geçerli bir e-posta yaz.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _password,
                        obscureText: _obscure,
                        decoration: InputDecoration(
                          labelText: 'Şifre',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(_obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined),
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.length < 8) {
                            return 'Şifre en az 8 karakter olmalı.';
                          }
                          return null;
                        },
                        onFieldSubmitted: (_) => _submitForm(),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _busy ? null : _submitForm,
                        child: _busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Text('Giriş yap'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Hesabın yok mu?'),
                  TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const RegisterScreen()),
                    ),
                    child: const Text('Kayıt ol'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Oturum 7 gün geçerlidir. Koç yatırım önerisi vermez; bilgilendirir ve simüle eder.',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(
                    color:
                        text.bodySmall?.color?.withValues(alpha: 0.7)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
