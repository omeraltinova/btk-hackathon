import 'package:cuzdan_kocu/core/config/app_config.dart';
import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/widgets/app_toast.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/core/widgets/wallet_logo.dart';
import 'package:cuzdan_kocu/models/auth_models.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum _DemoBucket {
  parent('Aile — Ebeveynler', 'Tüm aile verilerini görür', LucideIcons.users),
  minorChild(
    'Aile — 18 yaş altı çocuklar',
    'Otomatik çocuk lite mod',
    LucideIcons.baby,
  ),
  adultChild(
    'Aile — 18 yaş üstü çocuklar',
    'Yetişkin çocuk, klasik arayüz',
    LucideIcons.sparkles,
  ),
  individual('Bireysel hesap', 'Aileden bağımsız', LucideIcons.userRound);

  const _DemoBucket(this.title, this.subtitle, this.icon);
  final String title;
  final String subtitle;
  final IconData icon;
}

_DemoBucket _bucketFor(DemoAccount account) {
  if (account.role == 'parent') return _DemoBucket.parent;
  if (account.role == 'child') {
    return account.ageStatus == 'minor'
        ? _DemoBucket.minorChild
        : _DemoBucket.adultChild;
  }
  return _DemoBucket.individual;
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.callbackUrl});

  final String? callbackUrl;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController(
    text: 'ayse@demo.cuzdan-kocu.app',
  );
  final _passwordController = TextEditingController(text: 'demo123');
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(() {
      ref.read(authProvider.notifier).loadDemoAccounts();
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit({String? email, String? password}) async {
    final targetEmail = email ?? _emailController.text;
    final targetPassword = password ?? _passwordController.text;
    final ok = await ref
        .read(authProvider.notifier)
        .login(email: targetEmail, password: targetPassword);
    if (!ok || !mounted) return;
    final target =
        (widget.callbackUrl != null && widget.callbackUrl!.startsWith('/'))
        ? widget.callbackUrl!
        : '/dashboard';
    context.go(target);
  }

  Future<void> _openServerSettings() async {
    final current = ref.read(apiBaseUrlProvider);
    final controller = TextEditingController(text: current);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        final c = ctx.colors;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('Sunucu adresi', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(
                'Yerel geliştirme veya canlı backend adresini değiştirebilirsin. Varsayılan: ${AppConfig.defaultApiUrl}',
                style: Theme.of(ctx).textTheme.bodySmall
                    ?.copyWith(color: c.mutedForeground),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Backend API URL',
                  hintText: 'http://localhost:8000',
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  OutlinedButton(
                    onPressed: () async {
                      await ref
                          .read(apiBaseUrlProvider.notifier)
                          .resetToDefault();
                      if (ctx.mounted) Navigator.of(ctx).pop();
                      if (mounted) {
                        showAppToast(context, 'Varsayılan sunucuya dönüldü.');
                        ref.read(authProvider.notifier).loadDemoAccounts();
                      }
                    },
                    child: const Text('Varsayılan'),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () async {
                      await ref
                          .read(apiBaseUrlProvider.notifier)
                          .setBaseUrl(controller.text);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                      if (mounted) {
                        showAppToast(context, 'Sunucu adresi güncellendi.');
                        ref.read(authProvider.notifier).loadDemoAccounts();
                      }
                    },
                    child: const Text('Kaydet'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
    controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final themeMode = ref.watch(themeModeProvider);
    final c = context.colors;

    final grouped = <_DemoBucket, List<DemoAccount>>{};
    for (final acc in auth.demoAccounts) {
      grouped.putIfAbsent(_bucketFor(acc), () => <DemoAccount>[]).add(acc);
    }

    return Scaffold(
      body: LedgerScaffoldBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const WalletLogo(size: 38),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Cüzdan Koçu',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              Text(
                                'Sıfırdan 60 saniyeye',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Sunucu adresi',
                          onPressed: _openServerSettings,
                          icon: Icon(
                            LucideIcons.server,
                            size: 20,
                            color: c.mutedForeground,
                          ),
                        ),
                        IconButton(
                          tooltip: themeMode == ThemeMode.dark
                              ? 'Açık tema'
                              : 'Koyu tema',
                          onPressed: () =>
                              ref.read(themeModeProvider.notifier).toggle(),
                          icon: Icon(
                            themeMode == ThemeMode.dark
                                ? LucideIcons.moon
                                : LucideIcons.sun,
                            size: 20,
                            color: c.foreground,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ReceiptTapeCard(
                      padding: const EdgeInsets.fromLTRB(20, 26, 20, 26),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          const Center(
                            child: StampLabel(
                              text: 'Giriş fişi',
                              icon: LucideIcons.lockKeyhole,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            "Cüzdan Koçu'na giriş",
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.displaySmall,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'E-posta adresin ve şifrenle giriş yap.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: c.mutedForeground),
                          ),
                          const SizedBox(height: 20),
                          if (auth.error != null) ...<Widget>[
                            ErrorCallout(message: auth.error!),
                            const SizedBox(height: 14),
                          ],
                          Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                TextFormField(
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  autocorrect: false,
                                  decoration: const InputDecoration(
                                    labelText: 'E-posta',
                                    hintText: 'ornek@cuzdan-kocu.app',
                                  ),
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) {
                                      return 'E-posta gerekli.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _passwordController,
                                  obscureText: _obscurePassword,
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) {
                                    if (_formKey.currentState?.validate() ??
                                        false) {
                                      _submit();
                                    }
                                  },
                                  decoration: InputDecoration(
                                    labelText: 'Şifre',
                                    suffixIcon: IconButton(
                                      onPressed: () => setState(
                                        () => _obscurePassword =
                                            !_obscurePassword,
                                      ),
                                      icon: Icon(
                                        _obscurePassword
                                            ? LucideIcons.eye
                                            : LucideIcons.eyeOff,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                  validator: (v) {
                                    if (v == null || v.isEmpty) {
                                      return 'Şifre gerekli.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 18),
                                FilledButton(
                                  onPressed: auth.isSubmitting
                                      ? null
                                      : () {
                                          if (_formKey.currentState
                                                  ?.validate() ??
                                              false) {
                                            _submit();
                                          }
                                        },
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: <Widget>[
                                      if (auth.isSubmitting) ...<Widget>[
                                        SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: c.primaryForeground,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                      ],
                                      Text(
                                        auth.isSubmitting
                                            ? 'Giriş yapılıyor...'
                                            : 'Giriş yap',
                                      ),
                                      if (!auth.isSubmitting) ...<Widget>[
                                        const SizedBox(width: 8),
                                        const Icon(
                                          LucideIcons.arrowRight,
                                          size: 17,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Text(
                                'Henüz hesabın yok mu?',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: c.mutedForeground),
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
                    const SizedBox(height: 16),
                    if (auth.isLoadingDemoAccounts)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (auth.demoAccounts.isNotEmpty)
                      LedgerCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        'Demo hesap seç',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
                                      ),
                                      Text(
                                        'Tek tıkla giriş yap, her perspektiften deneyebilirsin.',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                const StampLabel(text: 'Demo', rotate: false),
                              ],
                            ),
                            const SizedBox(height: 14),
                            for (final bucket in _DemoBucket.values)
                              if (grouped[bucket]?.isNotEmpty ??
                                  false) ...<Widget>[
                                Row(
                                  children: <Widget>[
                                    Icon(
                                      bucket.icon,
                                      size: 14,
                                      color: c.mutedForeground,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        '${bucket.title} · ${bucket.subtitle}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                ...grouped[bucket]!.map(
                                  (acc) => Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: _DemoAccountTile(
                                      account: acc,
                                      bucket: bucket,
                                      disabled: auth.isSubmitting,
                                      onTap: () {
                                        _emailController.text = acc.email;
                                        _passwordController.text = acc.password;
                                        _submit(
                                          email: acc.email,
                                          password: acc.password,
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                              ],
                          ],
                        ),
                      )
                    else if (auth.demoAccountsError != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          auth.demoAccountsError!,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    const SizedBox(height: 14),
                    LedgerSheet(
                      padding: const EdgeInsets.fromLTRB(34, 16, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Bütçe takibini aile sohbetine yaklaştırıyoruz.',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Fiş, abonelik, harçlık ve finansal kavramlar tek yerde. Cevaplar Türkçe, ton arkadaşça, veri sınırları net.',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(height: 1.45),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: <Widget>[
                              Icon(
                                LucideIcons.sparkles,
                                size: 15,
                                color: c.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Proaktif uyarı: market harcaması artıyor olabilir.',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: c.foreground),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: <Widget>[
                              Icon(
                                LucideIcons.shieldCheck,
                                size: 15,
                                color: c.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Çocuk hesabı sadece kendi verisini görür.',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: c.foreground),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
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
}

class _DemoAccountTile extends StatelessWidget {
  const _DemoAccountTile({
    required this.account,
    required this.bucket,
    required this.disabled,
    required this.onTap,
  });

  final DemoAccount account;
  final _DemoBucket bucket;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (bg, border) = switch (bucket) {
      _DemoBucket.parent => (
        c.primary.withValues(alpha: 0.09),
        c.primary.withValues(alpha: 0.35),
      ),
      _DemoBucket.minorChild || _DemoBucket.adultChild => (
        c.accent.withValues(alpha: 0.16),
        c.accent.withValues(alpha: 0.50),
      ),
      _DemoBucket.individual => (c.secondary.withValues(alpha: 0.45), c.border),
    };

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: disabled ? null : onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            account.name,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        if (account.age != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: c.card.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${account.age} yaş',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                      ],
                    ),
                    if (account.tagline.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        account.tagline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    Text(
                      account.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 11.5,
                        color: c.mutedForeground.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(LucideIcons.arrowRight, size: 16, color: c.primary),
            ],
          ),
        ),
      ),
    );
  }
}
