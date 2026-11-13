import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format/tl_format.dart';
import '../../core/theme/app_palette.dart';
import '../../state/app_state.dart';
import '../../widgets/forms.dart';
import '../../widgets/ledger.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String _role = 'individual';
  DateTime? _birthDate;
  bool _obscure = true;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final state = context.read<AppState>();
    final ok = await state.register(
      name: _name.text.trim(),
      email: _email.text.trim(),
      password: _password.text,
      role: _role,
      birthDate: _birthDate == null ? null : TlFormat.toApiDate(_birthDate!),
    );
    if (ok && mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else if (mounted) {
      showAppSnack(context, state.authError ?? 'Hesap oluşturulamadı.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final palette = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Kayıt ol')),
      body: LedgerBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const StampLabel('Yeni hesap', icon: Icons.person_add_alt),
                    const SizedBox(height: 10),
                    Text(
                      'Aile defterini aç',
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'E-posta ve şifreyle kayıt ol. Çocuk profillerini '
                      'ebeveyn hesabından ekleyeceksin.',
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: palette.mutedForeground),
                    ),
                    const SizedBox(height: 18),
                    LedgerSheet(
                      child: Form(
                        key: _formKey,
                        child: Column(
                          children: [
                            AppTextField(
                              controller: _name,
                              label: 'Ad soyad',
                              hint: 'Ayşe Yılmaz',
                              textInputAction: TextInputAction.next,
                              prefixIcon: Icons.badge_outlined,
                              validator: (value) {
                                final text = value?.trim() ?? '';
                                if (text.length < 2) {
                                  return 'Adını en az iki karakter yazar mısın?';
                                }
                                return null;
                              },
                            ),
                            const FieldGap(),
                            AppTextField(
                              controller: _email,
                              label: 'E-posta',
                              hint: 'ornek@eposta.com',
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              prefixIcon: Icons.alternate_email,
                              validator: (value) {
                                final text = value?.trim() ?? '';
                                if (!text.contains('@') ||
                                    !text.contains('.')) {
                                  return 'Geçerli bir e-posta girer misin?';
                                }
                                return null;
                              },
                            ),
                            const FieldGap(),
                            AppTextField(
                              controller: _password,
                              label: 'Şifre',
                              hint: 'En az 8 karakter',
                              obscureText: _obscure,
                              textInputAction: TextInputAction.done,
                              prefixIcon: Icons.key_outlined,
                              suffixIcon: IconButton(
                                onPressed: () =>
                                    setState(() => _obscure = !_obscure),
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 19,
                                ),
                              ),
                              validator: (value) {
                                if ((value ?? '').length < 8) {
                                  return 'Şifre en az 8 karakter olmalı.';
                                }
                                return null;
                              },
                            ),
                            const FieldGap(),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Hesap türü',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelMedium,
                                ),
                                const SizedBox(height: 6),
                                SegmentedToggle(
                                  options: const ['Bireysel', 'Ebeveyn'],
                                  value: _role == 'individual'
                                      ? 'Bireysel'
                                      : 'Ebeveyn',
                                  onChanged: (value) => setState(
                                    () => _role = value == 'Bireysel'
                                        ? 'individual'
                                        : 'parent',
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _role == 'parent'
                                      ? 'Ebeveyn hesabı aile üyelerini ve aile özetini yönetir.'
                                      : 'Bireysel hesap yalnızca kendi verini görür; aile özelliği gizlenir.',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                            const FieldGap(),
                            DateField(
                              value: _birthDate,
                              label: 'Doğum tarihi (opsiyonel)',
                              lastDate: TlFormat.nowIstanbul(),
                              onChanged: (value) =>
                                  setState(() => _birthDate = value),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Yaş bilgisi buradan otomatik hesaplanır. '
                              '18 yaş altı hesaplar çocuk lite modu görür.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            if (state.authError != null) ...[
                              const SizedBox(height: 12),
                              ErrorNote(state.authError!),
                            ],
                            const SizedBox(height: 18),
                            PrimaryButton(
                              label: state.busy
                                  ? 'Hesap oluşturuluyor...'
                                  : 'Hesap oluştur',
                              loading: state.busy,
                              icon: Icons.check_circle_outline,
                              onPressed: _submit,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Zaten hesabın var mı? Giriş yap'),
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
