import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/models/auth_models.dart';
import 'package:cuzdan_kocu/core/widgets/paper_background.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/core/widgets/reveal.dart';
import 'package:cuzdan_kocu/features/auth/application/auth_validators.dart';
import 'package:cuzdan_kocu/features/auth/presentation/auth_widgets.dart';
import 'package:cuzdan_kocu/features/auth/presentation/demo_account_picker.dart';

/// The web login form starts with the first seeded demo account filled in.
const String _initialEmail = 'ayse@demo.cuzdan-kocu.app';
const String _initialPassword = 'demo123';
const String _loginFailedMessage = 'E-posta veya şifre hatalı.';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController(text: _initialEmail);
  final _password = TextEditingController(text: _initialPassword);
  bool _showErrors = false;
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submitForm() {
    if (_submitting) return;
    setState(() => _showErrors = true);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    unawaited(_signIn(email: _email.text, password: _password.text));
  }

  void _signInWithDemo(DemoAccount account) {
    _email.text = account.email;
    _password.text = account.password;
    unawaited(_signIn(email: account.email, password: account.password));
  }

  /// No navigation on success: the router moves to the dashboard once the auth
  /// state turns signed-in, and that disposes this screen.
  Future<void> _signIn({required String email, required String password}) async {
    if (_submitting) return;
    setState(() {
      _error = null;
      _submitting = true;
    });
    String? failure;
    try {
      await ref.read(authControllerProvider.notifier).login(email: email, password: password);
    } on ApiException catch (error) {
      failure = error.message;
    } catch (_) {
      failure = _loginFailedMessage;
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
                        child: _buildForm(),
                      ),
                      const SizedBox(height: 24),
                      DemoAccountPicker(enabled: !_submitting, onSelected: _signInWithDemo),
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

  Widget _buildForm() {
    final error = _error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const AuthCardHeader(
          stamp: 'Giriş fişi',
          title: "Cüzdan Koçu'na giriş",
          subtitle: 'E-posta adresin ve şifrenle giriş yap.',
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
                autofillHints: const <String>[AutofillHints.password],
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
                validator: AuthValidators.requiredField,
                onFieldSubmitted: (_) => _submitForm(),
              ),
              if (error != null) ...<Widget>[
                const SizedBox(height: 16),
                AuthErrorBanner(message: error),
              ],
              const SizedBox(height: 20),
              AuthSubmitButton(
                label: 'Giriş yap',
                busyLabel: 'Giriş yapılıyor...',
                busy: _submitting,
                onPressed: _submitForm,
              ),
              const SizedBox(height: 8),
              AuthSwitchPrompt(
                prompt: 'Henüz hesabın yok mu?',
                actionLabel: 'Kayıt ol',
                onPressed: () => context.go('/register'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
