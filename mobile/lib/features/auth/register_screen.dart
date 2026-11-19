import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/core/widgets/wallet_logo.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String _role = 'individual';
  DateTime? _birthDate;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(now.year - 28, 1, 1),
      firstDate: DateTime(1920),
      lastDate: now,
      locale: const Locale('tr', 'TR'),
      helpText: 'Doğum tarihi seç',
    );
    if (picked != null) {
      setState(() => _birthDate = picked);
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final ok = await ref
        .read(authProvider.notifier)
        .register(
          name: _nameController.text,
          email: _emailController.text,
          password: _passwordController.text,
          role: _role,
          birthDate: _birthDate != null ? formatIsoDateOnly(_birthDate!) : null,
        );
    if (ok && mounted) {
      context.go('/dashboard');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final c = context.colors;

    return Scaffold(
      body: LedgerScaffoldBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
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
                                'Yeni bütçe defteri',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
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
                              text: 'Kayıt fişi',
                              icon: LucideIcons.userPlus,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Cüzdan Koçu hesabı oluştur',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.displaySmall,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'E-posta adresin, adın ve şifrenle hızlıca başla.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: c.mutedForeground),
                          ),
                          const SizedBox(height: 18),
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
                                  controller: _nameController,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'Ad soyad',
                                  ),
                                  validator: (v) {
                                    if (v == null || v.trim().length < 2) {
                                      return 'Ad soyad en az 2 karakter olmalı.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 12),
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
                                    if (v == null || !v.contains('@')) {
                                      return 'Geçerli bir e-posta adresi gir.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _passwordController,
                                  obscureText: _obscurePassword,
                                  textInputAction: TextInputAction.done,
                                  decoration: InputDecoration(
                                    labelText: 'Şifre',
                                    helperText: 'En az 8 karakter',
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
                                    if (v == null || v.length < 8) {
                                      return 'Şifre en az 8 karakter olmalı.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 12),
                                DropdownButtonFormField<String>(
                                  initialValue: _role,
                                  decoration: const InputDecoration(
                                    labelText: 'Hesap türü',
                                  ),
                                  items: const <DropdownMenuItem<String>>[
                                    DropdownMenuItem<String>(
                                      value: 'individual',
                                      child: Text('Bireysel'),
                                    ),
                                    DropdownMenuItem<String>(
                                      value: 'parent',
                                      child: Text('Ebeveyn'),
                                    ),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) setState(() => _role = v);
                                  },
                                ),
                                const SizedBox(height: 12),
                                InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: _pickBirthDate,
                                  child: InputDecorator(
                                    decoration: InputDecoration(
                                      labelText: 'Doğum tarihi (isteğe bağlı)',
                                      helperText: 'Yaş bilgisi buradan otomatik hesaplanır.',
                                      suffixIcon: _birthDate != null
                                          ? IconButton(
                                              icon: const Icon(
                                                LucideIcons.x,
                                                size: 16,
                                              ),
                                              onPressed: () => setState(
                                                () => _birthDate = null,
                                              ),
                                            )
                                          : const Icon(
                                              LucideIcons.calendar,
                                              size: 18,
                                            ),
                                    ),
                                    child: Text(
                                      _birthDate != null
                                          ? formatDateKeyTR(
                                              formatIsoDateOnly(_birthDate!),
                                            )
                                          : 'Tarih seç',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            color: _birthDate != null
                                                ? c.foreground
                                                : c.mutedForeground,
                                          ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                FilledButton(
                                  onPressed: auth.isSubmitting ? null : _submit,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: <Widget>[
                                      Text(
                                        auth.isSubmitting
                                            ? 'Hesap oluşturuluyor...'
                                            : 'Hesap oluştur',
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
                                'Zaten hesabın var mı?',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              TextButton(
                                onPressed: () => context.go('/login'),
                                child: const Text('Giriş yap'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    CashEnvelopeCard(
                      child: Text(
                        'E-postayla bağlantılı giriş kapsam dışı; bu sürüm e-posta ve şifreyle çalışır. Oturum 7 gün boyunca geçerli kalır.',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: c.foreground),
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
