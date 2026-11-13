import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme/app_palette.dart';
import '../../models/auth.dart';
import '../../state/app_state.dart';
import '../../widgets/forms.dart';
import '../../widgets/ledger.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController(text: 'ayse@demo.cuzdan-kocu.app');
  final _password = TextEditingController(text: 'demo123');
  bool _obscure = true;
  bool _demoExpanded = true;
  List<DemoAccount> _demoAccounts = const [];
  bool _demoLoading = true;
  String? _demoError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDemoAccounts());
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _loadDemoAccounts() async {
    final state = context.read<AppState>();
    try {
      final accounts = await state.api.demoAccounts();
      if (!mounted) return;
      setState(() {
        _demoAccounts = accounts;
        _demoLoading = false;
        _demoError = null;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _demoLoading = false;
        _demoError = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _demoLoading = false;
        _demoError =
            'Demo hesaplar yüklenemedi, e-posta ile giriş yapabilirsin.';
      });
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final state = context.read<AppState>();
    final ok = await state.login(_email.text, _password.text);
    if (!ok && mounted) {
      showAppSnack(context, state.authError ?? 'Giriş yapılamadı.');
    }
  }

  Future<void> _quickLogin(DemoAccount account) async {
    _email.text = account.email;
    _password.text = account.password;
    final state = context.read<AppState>();
    final ok = await state.login(account.email, account.password);
    if (!ok && mounted) {
      showAppSnack(context, state.authError ?? 'Giriş yapılamadı.');
    }
  }

  Future<void> _openServerSettings() async {
    final state = context.read<AppState>();
    final controller = TextEditingController(text: state.api.api.baseUrl);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sunucu adresi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Mobil uygulama Cüzdan Koçu API’sine bağlanır. '
              'Telefonla test ederken bilgisayarının yerel IP adresini kullan.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'API adresi',
                hintText: 'http://192.168.1.10:8000',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    if (result != null && result.isNotEmpty) {
      await state.setBaseUrl(result);
      await _loadDemoAccounts();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final palette = AppPalette.of(context);
    return Scaffold(
      body: LedgerBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: palette.primary,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: palette.accent,
                                offset: const Offset(4, 4),
                                blurRadius: 0,
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.account_balance_wallet_outlined,
                            color: palette.primaryForeground,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Cüzdan Koçu',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall,
                              ),
                              Text(
                                'Ev bütçesi defteri',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Sunucu adresi',
                          onPressed: _openServerSettings,
                          icon: const Icon(Icons.dns_outlined),
                        ),
                      ],
                    ),
                    const SizedBox(height: 26),
                    const StampLabel('Giriş fişi', icon: Icons.lock_outline),
                    const SizedBox(height: 10),
                    Text(
                      'Cüzdan Koçu’na giriş',
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Aile bütçeni, fişlerini ve koç sohbetini tek yerde topla. '
                      'Türkçe, sade ve senin verinle çalışır.',
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: palette.mutedForeground),
                    ),
                    const SizedBox(height: 20),
                    LedgerSheet(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hesabına giriş yap',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 14),
                            AppTextField(
                              controller: _email,
                              label: 'E-posta',
                              hint: 'ornek@eposta.com',
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              prefixIcon: Icons.alternate_email,
                              autofillHints: const [AutofillHints.email],
                              validator: (value) {
                                final text = value?.trim() ?? '';
                                if (text.isEmpty || !text.contains('@')) {
                                  return 'Geçerli bir e-posta girer misin?';
                                }
                                return null;
                              },
                            ),
                            const FieldGap(),
                            AppTextField(
                              controller: _password,
                              label: 'Şifre',
                              obscureText: _obscure,
                              textInputAction: TextInputAction.done,
                              prefixIcon: Icons.key_outlined,
                              suffixIcon: IconButton(
                                tooltip: _obscure
                                    ? 'Şifreyi göster'
                                    : 'Şifreyi gizle',
                                onPressed: () =>
                                    setState(() => _obscure = !_obscure),
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 19,
                                ),
                              ),
                              validator: (value) =>
                                  (value == null || value.isEmpty)
                                  ? 'Şifre gerekli.'
                                  : null,
                            ),
                            if (state.authError != null) ...[
                              const SizedBox(height: 12),
                              ErrorNote(state.authError!),
                            ],
                            const SizedBox(height: 16),
                            PrimaryButton(
                              label: state.busy
                                  ? 'Giriş yapılıyor...'
                                  : 'Giriş yap',
                              loading: state.busy,
                              icon: Icons.login,
                              onPressed: _submit,
                            ),
                            const SizedBox(height: 8),
                            Center(
                              child: TextButton(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const RegisterScreen(),
                                  ),
                                ),
                                child: const Text('Hesabın yok mu? Kayıt ol'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Demo hesaplarla dene',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        IconButton(
                          tooltip: _demoExpanded
                              ? 'Demo listesini kapat'
                              : 'Demo listesini aç',
                          onPressed: () =>
                              setState(() => _demoExpanded = !_demoExpanded),
                          icon: Icon(
                            _demoExpanded
                                ? Icons.expand_less
                                : Icons.expand_more,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'Tek dokunuşla giriş yap; jüri ve sunum için hazırlanmış örnek aile.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (_demoExpanded) ...[
                      const SizedBox(height: 12),
                      if (_demoLoading)
                        const LoadingBlock(label: 'Demo hesaplar yükleniyor...')
                      else if (_demoError != null)
                        ErrorNote(_demoError!, onRetry: _loadDemoAccounts)
                      else
                        ..._buildDemoGroups(state),
                    ],
                    const SizedBox(height: 24),
                    Text(
                      'Cüzdan Koçu finansal danışman değildir; bilgilendirir ve '
                      'senaryo simüle eder. Yatırım tavsiyesi vermez.',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildDemoGroups(AppState state) {
    final parents = _demoAccounts.where((a) => a.role == 'parent').toList();
    final minors = _demoAccounts
        .where((a) => a.role == 'child' && a.ageStatus == 'minor')
        .toList();
    final adults = _demoAccounts
        .where((a) => a.role == 'child' && a.ageStatus != 'minor')
        .toList();
    final individuals = _demoAccounts
        .where((a) => a.role == 'individual')
        .toList();
    final groups = <(String, String, IconData, List<DemoAccount>)>[
      (
        'Aile — Ebeveynler',
        'Tüm aile verilerini görür',
        Icons.groups_outlined,
        parents,
      ),
      (
        'Aile — 18 yaş altı çocuklar',
        'Otomatik çocuk lite mod',
        Icons.child_care_outlined,
        minors,
      ),
      (
        'Aile — 18 yaş üstü çocuklar',
        'Yetişkin çocuk, klasik arayüz',
        Icons.auto_awesome_outlined,
        adults,
      ),
      ('Bireysel hesap', 'Aileden bağımsız', Icons.person_outline, individuals),
    ];
    return groups.where((group) => group.$4.isNotEmpty).map((group) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  group.$3,
                  size: 16,
                  color: AppPalette.of(context).mutedForeground,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    group.$1,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                Text(group.$2, style: Theme.of(context).textTheme.labelSmall),
              ],
            ),
            const SizedBox(height: 6),
            ...group.$4.map(
              (account) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: _DemoAccountTile(
                  account: account,
                  busy: state.busy,
                  onTap: () => _quickLogin(account),
                ),
              ),
            ),
          ],
        ),
      );
    }).toList();
  }
}

class _DemoAccountTile extends StatelessWidget {
  const _DemoAccountTile({
    required this.account,
    required this.onTap,
    required this.busy,
  });

  final DemoAccount account;
  final VoidCallback onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final accent = switch (account.role) {
      'parent' => palette.primary,
      'child' => palette.accent,
      _ => palette.savings,
    };
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: busy ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: palette.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Center(
                  child: Text(
                    _initials(account.name),
                    style: Theme.of(context).textTheme.labelLarge
                        ?.copyWith(color: accent, fontSize: 12),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            account.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        if (account.age != null) ...[
                          const SizedBox(width: 6),
                          StatusPill(
                            label: '${account.age} yaş',
                            color: accent,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(
                      account.tagline,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.arrow_forward_ios,
                size: 13,
                color: palette.mutedForeground,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return '${parts.first.characters.first}${parts.last.characters.first}'
        .toUpperCase();
  }
}
