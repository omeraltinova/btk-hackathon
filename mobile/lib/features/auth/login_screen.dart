import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../state/app_state.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';
import 'register_screen.dart';

class _BucketMeta {
  const _BucketMeta({
    required this.key,
    required this.title,
    required this.helper,
    required this.icon,
  });

  final String key;
  final String title;
  final String helper;
  final IconData icon;
}

const List<_BucketMeta> _bucketOrder = <_BucketMeta>[
  _BucketMeta(
    key: 'parent',
    title: 'Aile — Ebeveynler',
    helper: 'Tüm aile verilerini görür',
    icon: Icons.groups_rounded,
  ),
  _BucketMeta(
    key: 'minor_child',
    title: 'Aile — 18 yaş altı çocuklar',
    helper: 'Otomatik çocuk lite mod',
    icon: Icons.child_care_rounded,
  ),
  _BucketMeta(
    key: 'adult_child',
    title: 'Aile — 18 yaş üstü çocuklar',
    helper: 'Yetişkin çocuk, klasik arayüz',
    icon: Icons.auto_awesome_rounded,
  ),
  _BucketMeta(
    key: 'individual',
    title: 'Bireysel hesap',
    helper: 'Aileden bağımsız',
    icon: Icons.person_outline_rounded,
  ),
];

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController(text: 'ayse@demo.cuzdan-kocu.app');
  final _passwordCtrl = TextEditingController(text: 'demo123');
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _error;

  List<DemoAccount> _demoAccounts = const [];
  bool _loadingDemo = true;
  String? _demoError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDemoAccounts());
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDemoAccounts() async {
    if (!mounted) return;
    setState(() {
      _loadingDemo = true;
      _demoError = null;
    });
    final api = context.read<AppState>().api;
    try {
      final accounts = await api.get<List<DemoAccount>>(
        '/api/auth/demo-accounts',
        (json) => (json as List)
            .map((e) => DemoAccount.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        skipAuth: true,
      );
      if (mounted) {
        setState(() {
          _demoAccounts = accounts;
          _loadingDemo = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _demoError = 'Demo hesaplar yüklenemedi, e-posta ile veya sunucu ayarını kontrol ederek giriş yapabilirsin.';
          _loadingDemo = false;
        });
      }
    }
  }

  Future<void> _signInWith(String email, String password) async {
    if (_submitting) return;
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty || password.isEmpty) {
      setState(() => _error = 'E-posta ve şifre gerekli.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await context.read<AppState>().login(trimmedEmail, password);
    } catch (err) {
      if (mounted) {
        setState(() {
          _error = err is ApiError ? err.detail : 'Giriş yapılamadı. Sunucu bağlantısını kontrol et.';
          _submitting = false;
        });
      }
    }
  }

  Future<void> _openServerSettings() async {
    final appState = context.read<AppState>();
    final urlCtrl = TextEditingController(text: appState.apiBaseUrl);
    String? pingStatus;
    bool pingSuccess = false;
    bool testing = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: context.ledger.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final palette = context.ledger;
            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                4,
                16,
                MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Eyebrow('Sunucu bağlantısı'),
                  const SizedBox(height: 4),
                  Text('Backend API adresi', style: context.displayStyle(size: 20)),
                  const SizedBox(height: 6),
                  Text(
                    'Android emülatöründe varsayılan olarak 10.0.2.2:8000, iOS/macOS ve Web için localhost:8000 kullanılır. Fiziksel telefonda bilgisayarının yerel IP adresini girebilirsin.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: urlCtrl,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'API Temel URL',
                      hintText: 'http://localhost:8000',
                    ),
                  ),
                  if (pingStatus != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: (pingSuccess ? palette.primary : palette.destructive).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        pingStatus!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: pingSuccess ? palette.primary : palette.destructive,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: testing
                            ? null
                            : () async {
                                setModalState(() {
                                  testing = true;
                                  pingStatus = null;
                                });
                                await appState.setApiBaseUrl(urlCtrl.text);
                                try {
                                  await appState.api.get<Object?>(
                                    '/health',
                                    (json) => json,
                                    skipAuth: true,
                                  );
                                  setModalState(() {
                                    testing = false;
                                    pingSuccess = true;
                                    pingStatus = 'Bağlantı başarılı (${appState.apiBaseUrl}/health)';
                                  });
                                } catch (err) {
                                  setModalState(() {
                                    testing = false;
                                    pingSuccess = false;
                                    pingStatus = err is ApiError
                                        ? err.detail
                                        : 'Sunucuya ulaşılamadı.';
                                  });
                                }
                              },
                        icon: testing
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.wifi_tethering_rounded, size: 17),
                        label: const Text('Bağlantıyı test et'),
                      ),
                      TextButton(
                        onPressed: () async {
                          await appState.setApiBaseUrl(null);
                          urlCtrl.text = appState.apiBaseUrl;
                          setModalState(() => pingStatus = null);
                        },
                        child: const Text('Varsayılana dön'),
                      ),
                      FilledButton(
                        onPressed: () async {
                          await appState.setApiBaseUrl(urlCtrl.text);
                          if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                          await _loadDemoAccounts();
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
      },
    );
    urlCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final palette = context.ledger;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    const BrandMark(size: 42),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Cüzdan Koçu', style: context.displayStyle(size: 22)),
                          Text(
                            'Türk aileleri için proaktif yapay zeka finans koçu',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Sunucu ayarı',
                      onPressed: _openServerSettings,
                      icon: const Icon(Icons.dns_outlined),
                    ),
                    IconButton(
                      tooltip: 'Tema değiştir',
                      onPressed: () => appState.toggleTheme(),
                      icon: Icon(
                        appState.themeMode == ThemeMode.dark
                            ? Icons.light_mode_outlined
                            : Icons.dark_mode_outlined,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                LedgerSheet(
                  showBinderHoles: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Expanded(child: Eyebrow('Hesabına giriş')),
                          StampLabel(text: 'Aile Defteri'),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('Defterini aç', style: context.displayStyle(size: 26)),
                      const SizedBox(height: 14),
                      if (_error != null) ...[
                        ErrorBanner(message: _error!, onDismiss: () => setState(() => _error = null)),
                        const SizedBox(height: 12),
                      ],
                      TextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'E-posta',
                          hintText: 'ornek@cuzdan-kocu.app',
                          prefixIcon: Icon(Icons.alternate_email_rounded),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _passwordCtrl,
                        obscureText: _obscurePassword,
                        onSubmitted: (_) => _signInWith(_emailCtrl.text, _passwordCtrl.text),
                        decoration: InputDecoration(
                          labelText: 'Şifre',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                            icon: Icon(
                              _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _submitting
                              ? null
                              : () => _signInWith(_emailCtrl.text, _passwordCtrl.text),
                          icon: _submitting
                              ? const SizedBox(
                                  width: 17,
                                  height: 17,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.arrow_forward_rounded, size: 18),
                          label: Text(_submitting ? 'Giriş yapılıyor...' : 'Giriş yap'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Henüz hesabın yok mu?',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(builder: (_) => const RegisterScreen()),
                              );
                            },
                            child: const Text('Yeni hesap oluştur'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _buildDemoSection(context, palette),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDemoSection(BuildContext context, LedgerPalette palette) {
    return LedgerSheet(
      showMarginRule: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Eyebrow('Hızlı deneme'),
                    SizedBox(height: 3),
                  ],
                ),
              ),
              const StampLabel(text: 'Demo'),
              IconButton(
                tooltip: 'Demo hesapları yenile',
                onPressed: _loadingDemo ? null : _loadDemoAccounts,
                icon: const Icon(Icons.refresh_rounded, size: 19),
              ),
            ],
          ),
          Text('Demo hesap seç', style: context.displayStyle(size: 20)),
          const SizedBox(height: 4),
          Text(
            'Tek dokunuşla giriş yap, her aile rolünden deneyimle.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
          ),
          const SizedBox(height: 14),
          if (_loadingDemo)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_demoError != null) ...[
            ErrorBanner(message: _demoError!),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _openServerSettings,
              icon: const Icon(Icons.dns_outlined, size: 17),
              label: Text('Sunucu: ${context.read<AppState>().apiBaseUrl}'),
            ),
          ] else if (_demoAccounts.isEmpty)
            Text(
              'Demo hesap bulunamadı.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
            )
          else
            for (final meta in _bucketOrder) ...[
              Builder(
                builder: (context) {
                  final list = _demoAccounts.where((a) => a.bucket == meta.key).toList();
                  if (list.isEmpty) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(meta.icon, size: 16, color: palette.primary),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${meta.title} · ${meta.helper}',
                                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: palette.mutedForeground,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        for (final account in list) ...[
                          _DemoAccountTile(
                            account: account,
                            disabled: _submitting,
                            onTap: () {
                              _emailCtrl.text = account.email;
                              _passwordCtrl.text = account.password;
                              _signInWith(account.email, account.password);
                            },
                          ),
                          const SizedBox(height: 8),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ],
        ],
      ),
    );
  }
}

class _DemoAccountTile extends StatelessWidget {
  const _DemoAccountTile({
    required this.account,
    required this.disabled,
    required this.onTap,
  });

  final DemoAccount account;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    final accentColor = switch (account.role) {
      'parent' => palette.primary,
      'child' => palette.accent,
      _ => palette.secondary,
    };

    return Material(
      color: accentColor.withValues(alpha: 0.11),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: accentColor.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          account.name,
                          style: context.displayStyle(size: 16),
                        ),
                        if (account.age != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: palette.card.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${account.age} yaş',
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      account.tagline,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_rounded, size: 18, color: palette.foreground),
            ],
          ),
        ),
      ),
    );
  }
}
