import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/widgets/cash_envelope.dart';
import 'package:cuzdan_kocu/core/widgets/paper_background.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/core/widgets/reveal.dart';
import 'package:cuzdan_kocu/features/auth/application/auth_validators.dart';
import 'package:cuzdan_kocu/features/auth/presentation/auth_widgets.dart';
import 'package:cuzdan_kocu/features/auth/presentation/birth_date_field.dart';

const String _registerFailedMessage = 'Kayıt tamamlanamadı, tekrar dener misin?';

/// Sign-up offers only the parent and individual types. Child profiles are added
/// by a parent from the family screen.
const List<({String value, String label})> _roleOptions = <({String value, String label})>[
  (value: 'individual', label: 'Bireysel'),
  (value: 'parent', label: 'Ebeveyn'),
];

const List<({String value, String label})> _financeOptions = <({String value, String label})>[
  (value: 'beginner', label: 'Başlangıç'),
  (value: 'intermediate', label: 'Orta'),
  (value: 'advanced', label: 'İleri'),
];

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String _role = 'individual';
  String _financeLevel = 'beginner';
  DateTime? _birthDate;
  bool _showErrors = false;
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submitForm() {
    if (_submitting) return;
    setState(() => _showErrors = true);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final birthError = AuthValidators.birthDate(_birthDate);
    if (birthError != null) {
      setState(() => _error = birthError);
      return;
    }
    unawaited(_register());
  }

  /// No navigation on success: the controller stores the session and the router
  /// moves to the dashboard, which disposes this screen.
  Future<void> _register() async {
    if (_submitting) return;
    final birthDate = _birthDate;
    setState(() {
      _error = null;
      _submitting = true;
    });
    String? failure;
    try {
      await ref
          .read(authControllerProvider.notifier)
          .register(
            name: AuthValidators.normalizeName(_name.text),
            email: _email.text,
            password: _password.text,
            role: _role,
            financeLevel: _financeLevel,
            birthDate: birthDate == null ? null : toApiDate(birthDate),
          );
    } on ApiException catch (error) {
      failure = error.message;
    } catch (_) {
      failure = _registerFailedMessage;
    }
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _error = failure;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: PaperBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 32, 20, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Reveal(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const AuthBrandHeader(),
                      const SizedBox(height: 28),
                      ReceiptTape(
                        padding: const EdgeInsets.fromLTRB(20, 36, 20, 28),
                        child: _buildForm(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final error = _error;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const AuthCardHeader(
          stamp: 'Kayıt fişi',
          title: 'Cüzdan Koçu hesabı oluştur',
          subtitle: 'E-posta adresin, adın ve şifrenle hızlıca başla.',
        ),
        const SizedBox(height: 24),
        Form(
          key: _formKey,
          autovalidateMode: _showErrors
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                autofillHints: const <String>[AutofillHints.name],
                decoration: const InputDecoration(labelText: 'Ad soyad'),
                validator: AuthValidators.name,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                autofillHints: const <String>[AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'E-posta',
                  hintText: 'ornek@cuzdan-kocu.app',
                ),
                validator: AuthValidators.email,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _password,
                obscureText: _obscurePassword,
                enableSuggestions: false,
                autocorrect: false,
                textInputAction: TextInputAction.done,
                autofillHints: const <String>[AutofillHints.newPassword],
                decoration: InputDecoration(
                  labelText: 'Şifre',
                  suffixIcon: IconButton(
                    tooltip: _obscurePassword ? 'Şifreyi göster' : 'Şifreyi gizle',
                    icon: Icon(
                      _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    ),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
                validator: AuthValidators.newPassword,
                onFieldSubmitted: (_) => _submitForm(),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _role,
                isExpanded: true,
                isDense: false,
                decoration: const InputDecoration(labelText: 'Hesap türü'),
                items: <DropdownMenuItem<String>>[
                  for (final option in _roleOptions)
                    DropdownMenuItem<String>(value: option.value, child: Text(option.label)),
                ],
                onChanged: _submitting ? null : (value) => setState(() => _role = value ?? _role),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _financeLevel,
                isExpanded: true,
                isDense: false,
                decoration: const InputDecoration(labelText: 'Finans seviyesi'),
                items: <DropdownMenuItem<String>>[
                  for (final option in _financeOptions)
                    DropdownMenuItem<String>(value: option.value, child: Text(option.label)),
                ],
                onChanged: _submitting
                    ? null
                    : (value) => setState(() => _financeLevel = value ?? _financeLevel),
              ),
              const SizedBox(height: 16),
              BirthDateField(
                value: _birthDate,
                enabled: !_submitting,
                onChanged: (date) => setState(() {
                  _birthDate = date;
                  _error = null;
                }),
              ),
              if (error != null) ...<Widget>[
                const SizedBox(height: 16),
                AuthErrorBanner(message: error),
              ],
              const SizedBox(height: 20),
              AuthSubmitButton(
                label: 'Hesap oluştur',
                busyLabel: 'Hesap oluşturuluyor...',
                busy: _submitting,
                onPressed: _submitForm,
              ),
              const SizedBox(height: 8),
              AuthSwitchPrompt(
                prompt: 'Zaten hesabın var mı?',
                actionLabel: 'Giriş yap',
                onPressed: () => context.go('/login'),
              ),
              const SizedBox(height: 20),
              CashEnvelope(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'E-postayla bağlantılı giriş kapsam dışı; bu sürüm e-posta ve şifreyle çalışır. '
                  'Oturum 7 gün boyunca geçerli kalır.',
                  style: textTheme.bodySmall?.copyWith(height: 1.5),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
