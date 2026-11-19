import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format/datetime_tr.dart';
import '../../core/network/api_client.dart';
import '../../state/app_state.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  String _role = 'individual';
  DateTime? _birthDate;
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickBirthDate() async {
    final now = istanbulNow();
    final initial = _birthDate ?? DateTime(now.year - 25, 1, 1);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1910),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked != null && mounted) {
      setState(() => _birthDate = picked);
    }
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;

    if (name.length < 2) {
      setState(() => _error = 'Ad soyad en az 2 karakter olmalı.');
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      setState(() => _error = 'Geçerli bir e-posta adresi girin.');
      return;
    }
    if (password.length < 8) {
      setState(() => _error = 'Şifre en az 8 karakter olmalı.');
      return;
    }

    String? birthIso;
    if (_birthDate != null) {
      birthIso = formatIsoDateOnly(_birthDate!);
      final age = calculateAgeFromIso(birthIso);
      if (age != null && age < 18) {
        setState(() {
          _error = 'Ebeveyn veya bireysel hesap için kullanıcı 18 yaşından büyük olmalı.';
        });
        return;
      }
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await context.read<AppState>().register(
        name: name,
        email: email,
        password: password,
        role: _role,
        birthDate: birthIso,
      );
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _error = err is ApiError ? err.detail : 'Kayıt tamamlanamadı, tekrar dener misin?';
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.card,
        title: Text('Yeni hesap', style: context.displayStyle(size: 19)),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                LedgerSheet(
                  showBinderHoles: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Eyebrow('Üyelik'),
                      const SizedBox(height: 6),
                      Text('Aile defterini başlat', style: context.displayStyle(size: 24)),
                      const SizedBox(height: 6),
                      Text(
                        'Kendi cüzdanını takip etmek için Bireysel, çocuk profilleri eklemek için Ebeveyn seç.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
                      ),
                      const SizedBox(height: 16),
                      if (_error != null) ...[
                        ErrorBanner(message: _error!, onDismiss: () => setState(() => _error = null)),
                        const SizedBox(height: 12),
                      ],
                      TextField(
                        controller: _nameCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Ad soyad *',
                          prefixIcon: Icon(Icons.person_outline_rounded),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'E-posta *',
                          hintText: 'ornek@cuzdan-kocu.app',
                          prefixIcon: Icon(Icons.alternate_email_rounded),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _passwordCtrl,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Şifre (en az 8 karakter) *',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                            icon: Icon(
                              _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Hesap türü',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'individual',
                            label: Text('Bireysel'),
                            icon: Icon(Icons.person_rounded),
                          ),
                          ButtonSegment(
                            value: 'parent',
                            label: Text('Ebeveyn'),
                            icon: Icon(Icons.family_restroom_rounded),
                          ),
                        ],
                        selected: {_role},
                        onSelectionChanged: (sel) => setState(() => _role = sel.first),
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: _pickBirthDate,
                        borderRadius: BorderRadius.circular(16),
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: 'Doğum tarihi (isteğe bağlı)',
                            suffixIcon: _birthDate != null
                                ? IconButton(
                                    onPressed: () => setState(() => _birthDate = null),
                                    icon: const Icon(Icons.clear_rounded, size: 18),
                                  )
                                : const Icon(Icons.calendar_today_outlined, size: 18),
                          ),
                          child: Text(
                            _birthDate != null
                                ? formatDateFromDateTimeTR(_birthDate!)
                                : 'Tarih seç (18+ kontrolü)',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: _birthDate != null ? palette.foreground : palette.mutedForeground,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _submitting ? null : _submit,
                          icon: _submitting
                              ? const SizedBox(
                                  width: 17,
                                  height: 17,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.arrow_forward_rounded, size: 18),
                          label: Text(_submitting ? 'Hesap oluşturuluyor...' : 'Kayıt ol ve başla'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
