import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/ledger_widgets.dart';
import '../../state/app_state.dart';

/// Registration — parity with `frontend/app/(auth)/register`.
/// Individual accounts register directly here; family parents create children
/// from the Family screen after login (same as the web).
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
  final _birthDate = TextEditingController();
  String _financeLevel = 'beginner';
  String _role = 'individual';
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _birthDate.dispose();
    super.dispose();
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 20),
      firstDate: DateTime(1930),
      lastDate: now,
      helpText: 'Doğum tarihi',
      locale: const Locale('tr', 'TR'),
    );
    if (picked != null) {
      _birthDate.text =
          '${picked.year.toString().padLeft(4, '0')}-'
          '${picked.month.toString().padLeft(2, '0')}-'
          '${picked.day.toString().padLeft(2, '0')}';
      setState(() {});
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await context.read<AppState>().register(
            email: _email.text,
            password: _password.text,
            name: _name.text,
            birthDate: _birthDate.text.isEmpty ? null : _birthDate.text,
            role: _role,
            financeLevel: _financeLevel,
          );
      if (mounted) Navigator.of(context).pop();
    } on ApiError catch (e) {
      setState(() => _error = e.detail);
    } catch (_) {
      setState(() => _error = 'Kayıt yapılamadı, tekrar dener misin?');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Kayıt ol')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: ReceiptTape(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const StampLabel('Yeni Defter'),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _name,
                        decoration: const InputDecoration(
                          labelText: 'İsim',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty)
                                ? 'İsmini gir.'
                                : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'E-posta',
                          prefixIcon: Icon(Icons.mail_outline),
                        ),
                        validator: (v) => (v == null || !v.contains('@'))
                            ? 'Geçerli bir e-posta gir.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _password,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Şifre (en az 8 karakter)',
                          prefixIcon: Icon(Icons.lock_outline),
                        ),
                        validator: (v) => (v == null || v.length < 8)
                            ? 'Şifre en az 8 karakter olmalı.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _birthDate,
                        readOnly: true,
                        onTap: _pickBirthDate,
                        decoration: const InputDecoration(
                          labelText: 'Doğum tarihi (isteğe bağlı)',
                          hintText: 'gg.aa.yyyy',
                          prefixIcon: Icon(Icons.cake_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _role,
                        decoration: const InputDecoration(
                          labelText: 'Hesap türü',
                          prefixIcon: Icon(Icons.family_restroom_outlined),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'individual',
                            child: Text('Bireysel'),
                          ),
                          DropdownMenuItem(
                            value: 'parent',
                            child: Text('Aile — Ebeveyn'),
                          ),
                        ],
                        onChanged: (v) =>
                            setState(() => _role = v ?? 'individual'),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _financeLevel,
                        decoration: const InputDecoration(
                          labelText: 'Finans seviyesi',
                          prefixIcon: Icon(Icons.school_outlined),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'beginner',
                            child: Text('Başlangıç'),
                          ),
                          DropdownMenuItem(
                            value: 'intermediate',
                            child: Text('Orta'),
                          ),
                          DropdownMenuItem(
                            value: 'advanced',
                            child: Text('İleri'),
                          ),
                        ],
                        onChanged: (v) =>
                            setState(() => _financeLevel = v ?? 'beginner'),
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
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Kayıt ol'),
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
}
