// Login screen with serrated receipt aesthetic, 4-bucket demo account quick
// picker (`parent`, `minor_child`, `adult_child`, `individual`), email/password
// sign-in, theme toggle, and backend server URL configuration.

import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/ledger_primitives.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onOpenRegister});

  final VoidCallback onOpenRegister;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  List<DemoAccount> _demoAccounts = <DemoAccount>[];
  bool _loadingDemos = true;
  bool _submitting = false;
  bool _obscurePassword = true;
  String? _error;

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
    final state = AppStateScope.of(context);
    setState(() => _loadingDemos = true);
    try {
      final accounts = await state.api.getDemoAccounts();
      if (!mounted) return;
      setState(() {
        _demoAccounts = accounts;
        _loadingDemos = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingDemos = false);
    }
  }

  Future<void> _submitLogin({String? email, String? password}) async {
    final targetEmail = (email ?? _emailCtrl.text).trim();
    final targetPassword = password ?? _passwordCtrl.text;

    if (targetEmail.isEmpty || targetPassword.isEmpty) {
      setState(() => _error = 'E-posta ve şifre alanlarını doldurur musun?');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    final state = AppStateScope.of(context);
    try {
      final session = await state.api.login(
        email: targetEmail,
        password: targetPassword,
      );
      if (!mounted) return;
      await state.setAuthenticatedSession(session);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = err.toString();
      });
    }
  }

  String _bucketTitleForDemo(DemoAccount demo) {
    if (demo.role == UserRole.parent) return 'Ebeveyn · Aile yöneticisi';
    if (demo.role == UserRole.child && demo.ageStatus == AgeStatus.minor) {
      return 'Çocuk (18 yaş altı · Mini Cüzdan)';
    }
    if (demo.role == UserRole.child) return 'Yetişkin genç (18+)';
    return 'Bireysel hesap';
  }

  IconData _bucketIconForDemo(DemoAccount demo) {
    if (demo.role == UserRole.parent) return Icons.family_restroom_rounded;
    if (demo.role == UserRole.child && demo.ageStatus == AgeStatus.minor) {
      return Icons.savings_rounded;
    }
    if (demo.role == UserRole.child) return Icons.school_rounded;
    return Icons.person_outline_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final tokens = context.ledger;

    return Scaffold(
      body: GridPaperBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: StampBadge(
                              label: 'Ev Defteri · Mobil',
                              icon: Icons.menu_book_rounded,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Sunucu adresi',
                          onPressed: () async {
                            await showServerConfigSheet(context);
                            if (mounted) _loadDemoAccounts();
                          },
                          icon: const Icon(Icons.dns_outlined, size: 20),
                        ),
                        IconButton(
                          tooltip: state.isDark ? 'Açık tema' : 'Koyu tema',
                          onPressed: state.toggleTheme,
                          icon: Icon(
                            state.isDark
                                ? Icons.light_mode_outlined
                                : Icons.dark_mode_outlined,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    LedgerSheet(
                      showBinderHoles: true,
                      padding: const EdgeInsets.fromLTRB(22, 20, 20, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Cüzdan Koçu',
                            style: context.displayStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Ailenin gelirini, zarf bütçesini, fişlerini ve hedeflerini tek bir sıcak ev defterinde takip et.',
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.48,
                              color: tokens.mutedForeground,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    ReceiptTapeCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text('HESABA GİRİŞ', style: context.eyebrowStyle()),
                          const SizedBox(height: 4),
                          Text(
                            'Defterini aç',
                            style: context.displayStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            key: const Key('login-email-input'),
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            autocorrect: false,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'E-posta adresi',
                              hintText: 'ornek@aile.tr',
                              prefixIcon: Icon(Icons.alternate_email_rounded),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            key: const Key('login-password-input'),
                            controller: _passwordCtrl,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _submitLogin(),
                            decoration: InputDecoration(
                              labelText: 'Şifre',
                              hintText: 'En az 8 karakter',
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                              ),
                              suffixIcon: IconButton(
                                tooltip: _obscurePassword
                                    ? 'Şifreyi göster'
                                    : 'Şifreyi gizle',
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                          ),
                          if (_error != null) ...<Widget>[
                            const SizedBox(height: 12),
                            ErrorBanner(message: _error!),
                          ],
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            key: const Key('login-submit-button'),
                            onPressed: _submitting ? null : _submitLogin,
                            icon: _submitting
                                ? const SizedBox(
                                    width: 17,
                                    height: 17,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                    ),
                                  )
                                : const Icon(Icons.login_rounded, size: 18),
                            label: Text(
                              _submitting ? 'Giriş yapılıyor...' : 'Giriş yap',
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 4,
                            children: <Widget>[
                              Text(
                                'Henüz hesabın yok mu?',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: tokens.mutedForeground,
                                ),
                              ),
                              TextButton(
                                onPressed: _submitting
                                    ? null
                                    : widget.onOpenRegister,
                                child: const Text('Yeni hesap oluştur'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: tokens.card,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: tokens.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      'HAZIR DEMO PROFİLLERİ',
                                      style: context.eyebrowStyle(),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Tek dokunuşla dene',
                                      style: context.displayStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Demo listesini yenile',
                                onPressed: _loadingDemos
                                    ? null
                                    : _loadDemoAccounts,
                                icon: const Icon(
                                  Icons.refresh_rounded,
                                  size: 19,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (_loadingDemos)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 14),
                              child: Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          else if (_demoAccounts.isEmpty)
                            Text(
                              'Demo profillerine ulaşılamadı. Üstteki sunucu simgesinden backend adresini kontrol edebilirsin.',
                              style: TextStyle(
                                fontSize: 13,
                                color: tokens.mutedForeground,
                              ),
                            )
                          else
                            ..._demoAccounts.map((DemoAccount demo) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: _submitting
                                      ? null
                                      : () {
                                          _emailCtrl.text = demo.email;
                                          _passwordCtrl.text = demo.password;
                                          _submitLogin(
                                            email: demo.email,
                                            password: demo.password,
                                          );
                                        },
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: tokens.muted.withValues(
                                        alpha: 0.42,
                                      ),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: tokens.border.withValues(
                                          alpha: 0.8,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      children: <Widget>[
                                        Container(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(
                                            color: tokens.primary.withValues(
                                              alpha: 0.12,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: Icon(
                                            _bucketIconForDemo(demo),
                                            color: tokens.primary,
                                            size: 20,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Text(
                                                _bucketTitleForDemo(demo),
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: tokens.primary,
                                                ),
                                              ),
                                              Text(
                                                demo.age != null
                                                    ? '${demo.name} (${demo.age} yaş)'
                                                    : demo.name,
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                              if (demo.tagline.isNotEmpty)
                                                Text(
                                                  demo.tagline,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color:
                                                        tokens.mutedForeground,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        const Icon(
                                          Icons.chevron_right_rounded,
                                          size: 20,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }),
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
