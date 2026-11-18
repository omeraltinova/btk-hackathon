// Registration screen (`individual` vs `parent`, birth date picker, 7-day
// cash-envelope onboarding note) mirroring `frontend/app/register/page.tsx`.

import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/ledger_primitives.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, required this.onBackToLogin});

  final VoidCallback onBackToLogin;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  UserRole _role = UserRole.individual;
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
    final now = nowInIstanbul();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(now.year - 28, 6, 15),
      firstDate: DateTime(1930),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked != null && mounted) {
      setState(() => _birthDate = picked);
    }
  }

  Future<void> _submitRegister() async {
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;

    if (name.length < 2) {
      setState(() => _error = 'Ad soyad en az 2 karakter olmalıdır.');
      return;
    }
    if (!email.contains('@')) {
      setState(() => _error = 'Geçerli bir e-posta adresi girer misin?');
      return;
    }
    if (password.length < 8) {
      setState(() => _error = 'Şifre en az 8 karakter olmalıdır.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    final state = AppStateScope.of(context);
    try {
      final session = await state.api.register(
        name: name,
        email: email,
        password: password,
        role: _role,
        birthDate: _birthDate == null ? null : toApiDateString(_birthDate!),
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

  @override
  Widget build(BuildContext context) {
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
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _submitting ? null : widget.onBackToLogin,
                        icon: const Icon(Icons.arrow_back_rounded, size: 18),
                        label: const Text('Giriş ekranına dön'),
                      ),
                    ),
                    const SizedBox(height: 6),
                    LedgerSheet(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const StampBadge(
                            label: 'Yeni Defter',
                            icon: Icons.menu_book_rounded,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Cüzdan Koçu hesabı aç',
                            style: context.displayStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Bireysel veya aile yöneticisi olarak başla; ilk 7 günlük zarf bütçeni koçla birlikte kur.',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: tokens.mutedForeground,
                              height: 1.45,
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
                          Text('HESAP TİPİ', style: context.eyebrowStyle()),
                          const SizedBox(height: 8),
                          SegmentedButton<UserRole>(
                            segments: const <ButtonSegment<UserRole>>[
                              ButtonSegment<UserRole>(
                                value: UserRole.individual,
                                label: Text('Bireysel'),
                                icon: Icon(Icons.person_outline_rounded),
                              ),
                              ButtonSegment<UserRole>(
                                value: UserRole.parent,
                                label: Text('Ebeveyn / Aile'),
                                icon: Icon(Icons.family_restroom_rounded),
                              ),
                            ],
                            selected: <UserRole>{_role},
                            onSelectionChanged: (Set<UserRole> s) =>
                                setState(() => _role = s.first),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _role == UserRole.parent
                                ? 'Ebeveyn hesabıyla çocuk profilleri oluşturabilir ve aile özetini yönetebilirsin.'
                                : 'Kendi gelir, gider, zarf bütçesi ve birikim hedeflerini takip edersin.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: tokens.mutedForeground,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _nameCtrl,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Ad soyad',
                              hintText: 'Örn. Ayşe Yılmaz',
                              prefixIcon: Icon(Icons.badge_outlined),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            autocorrect: false,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'E-posta adresi',
                              hintText: 'ayse@ornek.tr',
                              prefixIcon: Icon(Icons.alternate_email_rounded),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _passwordCtrl,
                            obscureText: _obscurePassword,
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
                          const SizedBox(height: 12),
                          InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: _pickBirthDate,
                            child: InputDecorator(
                              decoration: InputDecoration(
                                labelText: 'Doğum tarihi (isteğe bağlı)',
                                prefixIcon: const Icon(Icons.cake_outlined),
                                suffixIcon: _birthDate != null
                                    ? IconButton(
                                        tooltip: 'Temizle',
                                        onPressed: () =>
                                            setState(() => _birthDate = null),
                                        icon: const Icon(Icons.clear_rounded),
                                      )
                                    : null,
                              ),
                              child: Text(
                                _birthDate == null
                                    ? 'Seçmek için dokun'
                                    : formatDateObjectTR(_birthDate!),
                                style: TextStyle(
                                  fontSize: 14,
                                  color: _birthDate == null
                                      ? tokens.mutedForeground
                                      : tokens.foreground,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: tokens.accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.mail_outline_rounded,
                                  size: 18,
                                  color: tokens.accentForeground,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Kayıt sonrası 7 günlük başlangıç zarfların otomatik hazırlanır.',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: tokens.foreground,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_error != null) ...<Widget>[
                            const SizedBox(height: 12),
                            ErrorBanner(message: _error!),
                          ],
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _submitting ? null : _submitRegister,
                            icon: _submitting
                                ? const SizedBox(
                                    width: 17,
                                    height: 17,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.person_add_alt_1_rounded,
                                    size: 18,
                                  ),
                            label: Text(
                              _submitting
                                  ? 'Hesap oluşturuluyor...'
                                  : 'Hesabı oluştur ve başla',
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
        ),
      ),
    );
  }
}
