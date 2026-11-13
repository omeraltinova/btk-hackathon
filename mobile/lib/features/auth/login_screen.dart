import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/tr_format.dart';
import '../../core/theme/app_colors.dart';
import '../../data/api_client.dart';
import '../../data/models/user.dart';
import '../../providers/providers.dart';
import '../../widgets/common.dart';

/// Login screen — receipt-styled card, demo account quick-fill.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  bool _obscure = true;
  bool _submitting = false;
  bool _loadingDemo = true;
  List<DemoAccount> _demoAccounts = [];

  @override
  void initState() {
    super.initState();
    _loadDemoAccounts();
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _loadDemoAccounts() async {
    try {
      final List<DemoAccount> accounts =
          await ref.read(authRepoProvider).demoAccounts();
      if (mounted) {
        setState(() {
          _demoAccounts = accounts;
          _loadingDemo = false;
        });
      }
    } on ApiException {
      if (mounted) setState(() => _loadingDemo = false);
    } catch (_) {
      if (mounted) setState(() => _loadingDemo = false);
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      await ref.read(sessionProvider.notifier).login(
            _email.text.trim(),
            _password.text,
          );
      if (mounted) context.go('/dashboard');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.detail, error: true);
    } catch (_) {
      if (mounted) {
        showToast(context, 'Bir sorun çıktı, tekrar dener misin?', error: true);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _fillDemo(DemoAccount account) {
    _email.text = account.email;
    _password.text = account.password;
  }

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Brand
                  Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: p.primary,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(16),
                            topRight: Radius.circular(16),
                            bottomLeft: Radius.circular(16),
                            bottomRight: Radius.circular(9),
                          ),
                        ),
                        child: Icon(Icons.account_balance_wallet, color: p.onPrimary),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Cüzdan Koçu',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: p.foreground,
                                letterSpacing: -0.4,
                              ),
                            ),
                            Text(
                              'Ev bütçesi defteri',
                              style: TextStyle(fontSize: 12.5, color: p.mutedForeground),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  // Login card
                  HardShadowCard(
                    padding: const EdgeInsets.all(20),
                    child: Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Giriş yap',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: p.foreground,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Aile bütçen için hazır mısın?',
                            style: TextStyle(fontSize: 13, color: p.mutedForeground),
                          ),
                          const SizedBox(height: 18),
                          TextFormField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            decoration: const InputDecoration(
                              labelText: 'E-posta',
                              prefixIcon: Icon(Icons.alternate_email, size: 20),
                            ),
                            validator: (String? v) =>
                                (v == null || !v.contains('@')) ? 'Geçerli bir e-posta gir.' : null,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _password,
                            obscureText: _obscure,
                            autofillHints: const [AutofillHints.password],
                            onFieldSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              labelText: 'Şifre',
                              prefixIcon: const Icon(Icons.lock_outline, size: 20),
                              suffixIcon: IconButton(
                                onPressed: () => setState(() => _obscure = !_obscure),
                                icon: Icon(
                                  _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                  size: 20,
                                ),
                              ),
                            ),
                            validator: (String? v) =>
                                (v == null || v.length < 6) ? 'Şifre en az 6 karakter olmalı.' : null,
                          ),
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: _submitting ? null : _submit,
                            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                            child: _submitting
                                ? SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.4,
                                      color: p.onPrimary,
                                    ),
                                  )
                                : const Text('Giriş yap'),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Hesabın yok mu?',
                                style: TextStyle(fontSize: 13, color: p.mutedForeground),
                              ),
                              TextButton(
                                onPressed: () => context.go('/register'),
                                child: const Text('Kayıt ol'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  // Demo accounts
                  if (!_loadingDemo && _demoAccounts.isNotEmpty) ...[
                    SectionHeader(title: 'Demo hesapları'),
                    ..._demoAccounts.map(
                      (DemoAccount account) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: HardShadowCard(
                          color: p.muted.withValues(alpha: 0.35),
                          shadowColor: p.border,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          onTap: () => _fillDemo(account),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: p.primary.withValues(alpha: 0.14),
                                child: Text(
                                  TrFormat.initials(account.name),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: p.primary,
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
                                            account.name,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: p.foreground,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: p.accent.withValues(alpha: 0.3),
                                            borderRadius: BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            switch (account.role) {
                                              'parent' => 'Ebeveyn',
                                              'child' => 'Çocuk',
                                              _ => 'Bireysel',
                                            },
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                              color: p.onAccent,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      account.tagline,
                                      style: TextStyle(fontSize: 11.5, color: p.mutedForeground),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              Icon(Icons.arrow_forward_ios, size: 14, color: p.mutedForeground),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
