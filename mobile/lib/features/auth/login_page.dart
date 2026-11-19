/// Login screen — mobile adaptation of web `components/auth/login-form.tsx`.
///
/// Single-column scroll: brand header, e-posta/şifre card, and a demo
/// quick-login section (accounts grouped into role buckets, web parity).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/api_client.dart';
import '../../data/models.dart';
import '../../data/session.dart';
import '../../shared/widgets.dart';

/// Demo bucket order + copy, mirroring BUCKET_ORDER / BUCKET_META on web.
const Map<String, (String, String)> _bucketMeta = {
  'parent': ('Aile — Ebeveynler', 'Tüm aile verilerini görür'),
  'minor_child': ('Aile — 18 yaş altı çocuklar', 'Otomatik çocuk lite mod'),
  'adult_child': (
    'Aile — 18 yaş üstü çocuklar',
    'Yetişkin çocuk, klasik arayüz',
  ),
  'individual': ('Bireysel hesap', 'Aileden bağımsız'),
};

const Map<String, IconData> _bucketIcons = {
  'parent': Icons.family_restroom_rounded,
  'minor_child': Icons.child_care_rounded,
  'adult_child': Icons.auto_awesome_rounded,
  'individual': Icons.person_rounded,
};

/// A demo quick-login group: bucket title + helper + its accounts.
class _DemoGroup {
  final String title;
  final String helper;
  final IconData icon;
  final List<DemoAccount> accounts;

  const _DemoGroup(this.title, this.helper, this.icon, this.accounts);
}

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  static const _fallbackError = 'E-posta veya şifre hatalı.';

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController(
    text: 'ayse@demo.cuzdan-kocu.app',
  );
  final _passwordController = TextEditingController(text: 'demo123');

  bool _obscurePassword = true;
  bool _submitting = false;
  String? _error;

  List<DemoAccount>? _demoAccounts;
  String? _demoLoadError;
  String? _demoBusyEmail;

  @override
  void initState() {
    super.initState();
    _loadDemoAccounts();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loadDemoAccounts() async {
    try {
      final accounts = await ref.read(authService).demoAccounts();
      if (!mounted) return;
      setState(() => _demoAccounts = accounts);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _demoLoadError =
            'Demo hesaplar yüklenemedi, e-posta ile giriş yapabilirsin.',
      );
    }
  }

  /// Maps an account to its bucket key (web `bucketFor`).
  String _bucketFor(DemoAccount account) {
    if (account.role == 'parent') return 'parent';
    if (account.role == 'child') {
      return account.ageStatus == 'minor' ? 'minor_child' : 'adult_child';
    }
    return 'individual';
  }

  List<_DemoGroup> get _demoGroups {
    final accounts = _demoAccounts;
    if (accounts == null || accounts.isEmpty) return const [];
    const order = ['parent', 'minor_child', 'adult_child', 'individual'];
    final grouped = <String, List<DemoAccount>>{};
    for (final account in accounts) {
      grouped.putIfAbsent(_bucketFor(account), () => []).add(account);
    }
    return [
      for (final key in order)
        if (grouped.containsKey(key))
          _DemoGroup(
            _bucketMeta[key]!.$1,
            _bucketMeta[key]!.$2,
            _bucketIcons[key]!,
            grouped[key]!,
          ),
    ];
  }

  /// Shared sign-in path for both the form and demo quick-login tiles.
  Future<void> _loginWith(String email, String password) async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final response = await ref.read(authService).login(email, password);
      await ref.read(sessionProvider.notifier).applyTokenResponse(response);
      if (mounted) context.go('/dashboard');
    } on ApiException catch (e) {
      if (mounted) {
        setState(
          () => _error = e.detail.isNotEmpty ? e.detail : _fallbackError,
        );
      }
    } catch (_) {
      if (mounted) setState(() => _error = _fallbackError);
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
          _demoBusyEmail = null;
        });
      }
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    await _loginWith(_emailController.text.trim(), _passwordController.text);
  }

  Future<void> _loginDemo(DemoAccount account) async {
    if (_submitting) return;
    // Mirror web: the form fields reflect the picked demo credentials.
    _emailController.text = account.email;
    _passwordController.text = account.password;
    setState(() => _demoBusyEmail = account.email);
    await _loginWith(account.email, account.password);
  }

  String? _validateEmail(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'E-posta adresi gerekli.';
    final valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text);
    return valid ? null : 'Geçerli bir e-posta adresi gir.';
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Şifre gerekli.';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final groups = _demoGroups;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 32, 20, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildBrandHeader(context),
                  const SizedBox(height: 20),
                  _buildLoginForm(context),
                  if (groups.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _buildDemoSection(context, groups),
                  ] else if (_demoLoadError != null) ...[
                    const SizedBox(height: 12),
                    _buildDemoLoadError(context),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBrandHeader(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: scheme.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Icon(
            Icons.account_balance_wallet_rounded,
            color: scheme.primary,
            size: 28,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Cüzdan Koçu',
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
      ],
    );
  }

  Widget _buildLoginForm(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LedgerCard(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              "Cüzdan Koçu'na giriş",
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'E-posta adresin ve şifrenle giriş yap.',
              style: TextStyle(
                fontSize: 13,
                color: scheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _emailController,
              decoration: const InputDecoration(
                labelText: 'E-posta',
                hintText: 'ornek@cuzdan-kocu.app',
              ),
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              validator: _validateEmail,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _passwordController,
              decoration: InputDecoration(
                labelText: 'Şifre',
                suffixIcon: IconButton(
                  tooltip: _obscurePassword
                      ? 'Şifreyi göster'
                      : 'Şifreyi gizle',
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
              obscureText: _obscurePassword,
              autofillHints: const [AutofillHints.password],
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              validator: _validatePassword,
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              ErrorBanner(message: _error!),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              child: Text(_submitting ? 'Giriş yapılıyor...' : 'Giriş yap'),
            ),
            const SizedBox(height: 6),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Henüz hesabın yok mu?',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: scheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
                TextButton(
                  onPressed: () => context.push('/register'),
                  child: const Text('Kayıt ol'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDemoSection(BuildContext context, List<_DemoGroup> groups) {
    final scheme = Theme.of(context).colorScheme;
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Demo hesap seç',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Tek tıkla giriş yap, her perspektiften deneyebilirsin.',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const StampChip('Demo'),
            ],
          ),
          const SizedBox(height: 16),
          for (final (index, group) in groups.indexed) ...[
            if (index > 0) const SizedBox(height: 16),
            _buildDemoGroup(context, group),
          ],
        ],
      ),
    );
  }

  Widget _buildDemoGroup(BuildContext context, _DemoGroup group) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildDemoGroupHeader(context, group),
        for (final account in group.accounts)
          _buildDemoAccountTile(context, account),
      ],
    );
  }

  Widget _buildDemoGroupHeader(BuildContext context, _DemoGroup group) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(group.icon, size: 15, color: scheme.primary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              group.title,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '·',
            style: TextStyle(color: scheme.onSurface.withValues(alpha: 0.35)),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              group.helper,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: scheme.onSurface.withValues(alpha: 0.45),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Accent tint per role (web roleAccent: parent/primary, child/accent,
  /// individual/secondary).
  Color _roleAccent(BuildContext context, String role) {
    final scheme = Theme.of(context).colorScheme;
    switch (role) {
      case 'parent':
        return scheme.primary;
      case 'child':
        return scheme.tertiary;
      default:
        return scheme.secondary;
    }
  }

  Widget _buildDemoAccountTile(BuildContext context, DemoAccount account) {
    final scheme = Theme.of(context).colorScheme;
    final accent = _roleAccent(context, account.role);
    final busy = _demoBusyEmail == account.email;
    final disabled = _submitting && !busy;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      color: accent.withValues(alpha: 0.07),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: accent.withValues(alpha: 0.55)),
      ),
      child: ListTile(
        onTap: disabled ? null : () => _loginDemo(account),
        title: Row(
          children: [
            Expanded(
              child: Text(
                account.name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (account.age != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: scheme.onSurface.withValues(alpha: 0.07),
                ),
                child: Text(
                  '${account.age} yaş',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text(
              account.tagline,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: scheme.onSurface.withValues(alpha: 0.62),
              ),
            ),
            const SizedBox(height: 1),
            Text(
              account.email,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: scheme.onSurface.withValues(alpha: 0.45),
              ),
            ),
          ],
        ),
        trailing: busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              )
            : Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: accent.withValues(alpha: 0.8),
              ),
      ),
    );
  }

  Widget _buildDemoLoadError(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.6)),
        color: scheme.onSurface.withValues(alpha: 0.03),
      ),
      child: Text(
        _demoLoadError!,
        style: TextStyle(
          fontSize: 12.5,
          color: scheme.onSurface.withValues(alpha: 0.55),
        ),
      ),
    );
  }
}
