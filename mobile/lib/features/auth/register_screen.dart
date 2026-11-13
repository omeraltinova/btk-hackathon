import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/tr_format.dart';
import '../../core/theme/app_colors.dart';
import '../../data/api_client.dart';
import '../../providers/providers.dart';
import '../../widgets/common.dart';

/// Registration — only parent/individual accounts are created here;
/// child profiles are created by a parent on the Aile screen.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  String _role = 'parent';
  String _financeLevel = 'beginner';
  DateTime? _birthDate;
  bool _submitting = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _pickBirthDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime(1995),
      firstDate: DateTime(1920),
      lastDate: DateTime.now(),
      locale: const Locale('tr', 'TR'),
      helpText: 'Doğum tarihi',
      initialEntryMode: DatePickerEntryMode.calendarOnly,
    );
    if (picked != null) setState(() => _birthDate = picked);
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      await ref.read(sessionProvider.notifier).register(
            email: _email.text.trim(),
            password: _password.text,
            name: _name.text.trim(),
            role: _role,
            birthDate: _birthDate == null ? null : TrFormat.toIsoDateOnly(_birthDate!),
            financeLevel: _financeLevel,
          );
      if (mounted) context.go('/dashboard');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.detail, error: true);
    } catch (_) {
      if (mounted) {
        showToast(context, 'Bir sorun çıktı, tekrar dener misin?', error: true);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(title: const Text('Kayıt ol')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: HardShadowCard(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Aramıza katıl',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: p.foreground,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Kayıt ol, ilk işlemine 60 saniyede ulaş.',
                        style: TextStyle(fontSize: 13, color: p.mutedForeground),
                      ),
                      const SizedBox(height: 18),
                      TextFormField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Ad soyad',
                          prefixIcon: Icon(Icons.person_outline, size: 20),
                        ),
                        validator: (String? v) => (v == null || v.trim().length < 2)
                            ? 'Adını yazabilir misin?'
                            : null,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'E-posta',
                          prefixIcon: Icon(Icons.alternate_email, size: 20),
                        ),
                        validator: (String? v) =>
                            (v == null || !v.contains('@')) ? 'Geçerli bir e-posta gir.' : null,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _password,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Şifre',
                          prefixIcon: Icon(Icons.lock_outline, size: 20),
                        ),
                        validator: (String? v) =>
                            (v == null || v.length < 6) ? 'Şifre en az 6 karakter olmalı.' : null,
                      ),
                      const SizedBox(height: 14),
                      // Role selector
                      Text(
                        'Hesap türü',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: p.mutedForeground,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'parent', label: Text('Ebeveyn'), icon: Icon(Icons.family_restroom, size: 18)),
                          ButtonSegment(value: 'individual', label: Text('Bireysel'), icon: Icon(Icons.person, size: 18)),
                        ],
                        selected: {_role},
                        onSelectionChanged: (Set<String> s) => setState(() => _role = s.first),
                      ),
                      const SizedBox(height: 14),
                      // Finance level
                      Text(
                        'Finans seviyesi',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: p.mutedForeground,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: _financeLevel,
                        decoration: const InputDecoration(prefixIcon: Icon(Icons.school_outlined, size: 20)),
                        items: const [
                          DropdownMenuItem(value: 'beginner', child: Text('Başlangıç')),
                          DropdownMenuItem(value: 'intermediate', child: Text('Orta')),
                          DropdownMenuItem(value: 'advanced', child: Text('İleri')),
                        ],
                        onChanged: (String? v) => setState(() => _financeLevel = v ?? 'beginner'),
                      ),
                      const SizedBox(height: 14),
                      // Birth date
                      InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: _pickBirthDate,
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Doğum tarihi (isteğe bağlı)',
                            prefixIcon: Icon(Icons.cake_outlined, size: 20),
                          ),
                          child: Text(
                            _birthDate == null ? 'Seç' : TrFormat.date(_birthDate!),
                            style: TextStyle(
                              fontSize: 14,
                              color: _birthDate == null ? p.mutedForeground : p.foreground,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: _submitting ? null : _submit,
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                        child: _submitting
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2.4, color: p.onPrimary),
                              )
                            : const Text('Hesap oluştur'),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Zaten hesabın var mı?', style: TextStyle(fontSize: 13, color: p.mutedForeground)),
                          TextButton(
                            onPressed: () => context.go('/login'),
                            child: const Text('Giriş yap'),
                          ),
                        ],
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
