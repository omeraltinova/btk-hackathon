import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/ledger_widgets.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import 'register_screen.dart';

/// Login — mobile adaptation of `frontend/app/(auth)/login`.
///
/// The receipt-styled credential card, grouped demo-account selector (aile
/// ebeveynleri, 18 yaş altı/üstü çocuklar, bireysel) and register link all
/// mirror the web UX.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  List<DemoAccount>? _demoAccounts;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDemoAccounts();
  }

  Future<void> _loadDemoAccounts() async {
    try {
      final accounts = await context.read<AppState>().fetchDemoAccounts();
      if (mounted) setState(() => _demoAccounts = accounts);
    } catch (_) {
      // Demo selector is optional; the form works without it.
      if (mounted) setState(() => _demoAccounts = const []);
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await context.read<AppState>().login(
            _emailController.text,
            _passwordController.text,
          );
    } on ApiError catch (e) {
      setState(() => _error = e.detail);
    } catch (_) {
      setState(() => _error = 'Giriş yapılamadı, tekrar dener misin?');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loginAsDemo(DemoAccount account) async {
    _emailController.text = account.email;
    _passwordController.text = account.password;
    await _submit();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  // Brand block — ledger tagline.
                  Text(
                    'Cüzdan Koçu',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.displayMedium?.copyWith(
                          color: palette.primary,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Türk aileleri için proaktif finans koçu',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: palette.mutedForeground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 26),
                  ReceiptTape(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const StampLabel('Giriş Fişi'),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            decoration: const InputDecoration(
                              labelText: 'E-posta',
                              prefixIcon: Icon(Icons.mail_outline),
                            ),
                            validator: (v) =>
                                (v == null || !v.contains('@'))
                                    ? 'Geçerli bir e-posta gir.'
                                    : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: true,
                            autofillHints: const [AutofillHints.password],
                            decoration: const InputDecoration(
                              labelText: 'Şifre',
                              prefixIcon: Icon(Icons.lock_outline),
                            ),
                            validator: (v) => (v == null || v.isEmpty)
                                ? 'Şifreni gir.'
                                : null,
                            onFieldSubmitted: (_) => _submit(),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              _error!,
                              style: TextStyle(
                                color: palette.destructive,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _loading ? null : _submit,
                            child: _loading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('Giriş yap'),
                          ),
                          const SizedBox(height: 10),
                          TextButton(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const RegisterScreen(),
                              ),
                            ),
                            child: const Text('Hesabın yok mu? Kayıt ol'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_demoAccounts == null) ...[
                    const SizedBox(height: 18),
                    const Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  ] else if (_demoAccounts!.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    LedgerCard(
                      ledgerLines: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Demo hesaplar',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Tek dokunuşla bir profil seç, demo verisiyle gez.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: palette.mutedForeground,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ..._demoGroups().map(
                            (group) => _DemoGroup(
                              title: group.$1,
                              accounts: group.$2,
                              loading: _loading,
                              onPick: _loginAsDemo,
                            ),
                          ),
                        ],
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

  /// Grouped like the web login selector: aile parents, minor children, adult
  /// children, individual accounts.
  List<(String, List<DemoAccount>)> _demoGroups() {
    final accounts = _demoAccounts ?? const [];
    final parents = accounts.where((a) => a.role == 'parent').toList();
    final minors = accounts
        .where((a) => a.role == 'child' && a.ageStatus == 'minor')
        .toList();
    final adultChildren = accounts
        .where((a) => a.role == 'child' && a.ageStatus != 'minor')
        .toList();
    final individuals =
        accounts.where((a) => a.role == 'individual').toList();
    return [
      ('Aile — Ebeveynler', parents),
      ('Aile — 18 yaş altı çocuklar', minors),
      ('Aile — 18 yaş üstü çocuklar', adultChildren),
      ('Bireysel hesap', individuals),
    ].where((g) => g.$2.isNotEmpty).toList();
  }
}

class _DemoGroup extends StatelessWidget {
  const _DemoGroup({
    required this.title,
    required this.accounts,
    required this.loading,
    required this.onPick,
  });

  final String title;
  final List<DemoAccount> accounts;
  final bool loading;
  final ValueChanged<DemoAccount> onPick;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: palette.mutedForeground,
            ),
          ),
          const SizedBox(height: 6),
          for (final account in accounts)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: InkWell(
                onTap: loading ? null : () => onPick(account),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: palette.secondary.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: palette.border.withValues(alpha: 0.7),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              account.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              account.tagline,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: palette.mutedForeground,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.login_rounded,
                        size: 18,
                        color: palette.mutedForeground,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
