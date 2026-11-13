import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../widgets/ledger_widgets.dart';

const List<DemoAccount> _fallbackDemoAccounts = <DemoAccount>[
  DemoAccount(
    email: 'ayse@yilmaz.demo',
    name: 'Ayşe Yılmaz',
    role: UserRole.parent,
    birthDate: '1988-03-14',
    age: 38,
    ageStatus: AgeStatus.adult,
    financeLevel: FinanceLevel.intermediate,
    summary: 'Yılmaz ailesi ebeveyni · market, okul ve aile bütçesi yöneticisi',
  ),
  DemoAccount(
    email: 'mehmet@yilmaz.demo',
    name: 'Mehmet Yılmaz',
    role: UserRole.parent,
    birthDate: '1984-07-22',
    age: 41,
    ageStatus: AgeStatus.adult,
    financeLevel: FinanceLevel.intermediate,
    summary: 'Yılmaz ailesi ebeveyni · kira, fatura ve abonelik takibi',
  ),
  DemoAccount(
    email: 'elif@yilmaz.demo',
    name: 'Elif Yılmaz',
    role: UserRole.child,
    birthDate: '2014-09-05',
    age: 11,
    ageStatus: AgeStatus.minor,
    financeLevel: FinanceLevel.child,
    summary: '11 yaş · Çocuk Lite Modu · harçlık ve kumbara hedefleri',
  ),
  DemoAccount(
    email: 'deniz@yilmaz.demo',
    name: 'Deniz Yılmaz',
    role: UserRole.child,
    birthDate: '2011-04-18',
    age: 15,
    ageStatus: AgeStatus.minor,
    financeLevel: FinanceLevel.child,
    summary: '15 yaş · Çocuk Lite Modu · okul, oyun ve birikim takibi',
  ),
  DemoAccount(
    email: 'zeynep@yilmaz.demo',
    name: 'Zeynep Yılmaz',
    role: UserRole.child,
    birthDate: '2005-11-30',
    age: 20,
    ageStatus: AgeStatus.adult,
    financeLevel: FinanceLevel.beginner,
    summary: '20 yaş · Yetişkin aile çocuğu · staj geliri ve klasik arayüz',
  ),
  DemoAccount(
    email: 'kerem@bireysel.demo',
    name: 'Kerem Demir',
    role: UserRole.individual,
    birthDate: '2002-01-19',
    age: 24,
    ageStatus: AgeStatus.adult,
    financeLevel: FinanceLevel.beginner,
    summary: 'Bireysel kullanıcı · maaş, kira, abonelik ve borç simülasyonu',
  ),
];

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isLoginMode = true;
  bool _isSubmitting = false;
  String? _error;

  final TextEditingController _emailCtrl =
      TextEditingController(text: 'ayse@yilmaz.demo');
  final TextEditingController _passwordCtrl =
      TextEditingController(text: 'demo1234');
  final TextEditingController _nameCtrl = TextEditingController();
  UserRole _registerRole = UserRole.individual;
  DateTime _birthDate = DateTime(1998, 5, 15);

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleLogin({String? quickEmail}) async {
    final appState = AppStateScope.of(context);
    if (quickEmail != null) {
      _emailCtrl.text = quickEmail;
      _passwordCtrl.text = 'demo1234';
    }
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() {
        _error = 'E-posta ve şifre alanlarını doldurur musun?';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      await appState.login(email: email, password: password);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err is ApiError
            ? err.detail
            : 'Giriş yapılamadı, bilgileri kontrol eder misin?';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> _handleRegister() async {
    final appState = AppStateScope.of(context);
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;

    if (name.length < 2) {
      setState(() {
        _error = 'Ad soyad en az 2 karakter olmalı.';
      });
      return;
    }
    if (!email.contains('@')) {
      setState(() {
        _error = 'Geçerli bir e-posta adresi girer misin?';
      });
      return;
    }
    if (password.length < 8) {
      setState(() {
        _error = 'Şifre en az 8 karakter olmalı.';
      });
      return;
    }
    final age = calculateAgeFromBirthDate(toDateInputString(_birthDate)) ?? 0;
    if (age < 18) {
      setState(() {
        _error =
            '18 yaş altı profiller doğrudan kayıt olamaz; ebeveyn hesabı içinden Aile Modu ile eklenir.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      await appState.register(
        name: name,
        email: email,
        password: password,
        role: _registerRole,
        birthDate: toDateInputString(_birthDate),
      );
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err is ApiError
            ? err.detail
            : 'Kayıt oluşturulamadı, tekrar dener misin?';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> _openServerSettingsDialog() async {
    final appState = AppStateScope.of(context);
    final ctrl = TextEditingController(text: appState.api.baseUrl);
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Sunucu Adresi (API URL)'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'FastAPI sunucusunun çalıştığı adresi seç veya gir:',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                decoration: const InputDecoration(
                  labelText: 'Backend URL',
                  hintText: 'http://localhost:8000',
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  ActionChip(
                    label: const Text('localhost:8000 (iOS/macOS)'),
                    onPressed: () => ctrl.text = 'http://localhost:8000',
                  ),
                  ActionChip(
                    label: const Text('10.0.2.2:8000 (Android Emülatör)'),
                    onPressed: () => ctrl.text = 'http://10.0.2.2:8000',
                  ),
                ],
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Vazgeç'),
            ),
            ElevatedButton(
              onPressed: () async {
                await appState.updateApiBaseUrl(ctrl.text);
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Kaydet'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final palette = LedgerPalette.of(context);
    final accounts = appState.demoAccounts.isNotEmpty
        ? appState.demoAccounts
        : _fallbackDemoAccounts;

    final parents =
        accounts.where((a) => a.role == UserRole.parent).toList();
    final minorChildren = accounts
        .where(
          (a) => a.role == UserRole.child && a.ageStatus == AgeStatus.minor,
        )
        .toList();
    final adultChildren = accounts
        .where(
          (a) => a.role == UserRole.child && a.ageStatus != AgeStatus.minor,
        )
        .toList();
    final individuals =
        accounts.where((a) => a.role == UserRole.individual).toList();

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: palette.primary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.account_balance_wallet_outlined,
                color: palette.primaryForeground,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            const Text('Cüzdan Koçu'),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Sunucu ayarı',
            onPressed: _openServerSettingsDialog,
            icon: const Icon(Icons.dns_outlined, size: 20),
          ),
          IconButton(
            tooltip: appState.themeMode == ThemeMode.dark
                ? 'Açık temaya geç'
                : 'Koyu temaya geç',
            onPressed: appState.toggleTheme,
            icon: Icon(
              appState.themeMode == ThemeMode.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
              size: 20,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: <Widget>[
            LedgerSheet(
              showBinderHoles: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const StampLabel(
                    text: 'Ev bütçesi defteri',
                    icon: Icons.auto_awesome,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _isLoginMode
                        ? 'Aile bütçeni ve kumbaranı tek defterden yönet.'
                        : 'Kendi ev bütçesi defterini hemen aç.',
                    style: TextStyle(
                      color: palette.foreground,
                      fontSize: 25,
                      fontWeight: FontWeight.w900,
                      height: 1.12,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Fişlerini fotoğrafla, zarf bütçeni takip et, proaktif yapay zekâ koçuyla konuş ve çocuklara parayı yaşa uygun dilde öğret.',
                    style: TextStyle(
                      color: palette.mutedForeground,
                      fontSize: 13.5,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _ModeTabButton(
                          label: 'Giriş yap',
                          selected: _isLoginMode,
                          onTap: () => setState(() {
                            _isLoginMode = true;
                            _error = null;
                          }),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ModeTabButton(
                          label: 'Kayıt ol',
                          selected: !_isLoginMode,
                          onTap: () => setState(() {
                            _isLoginMode = false;
                            _error = null;
                          }),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 12),
              ErrorBanner(
                message: _error!,
                onDismiss: () => setState(() => _error = null),
              ),
            ],
            const SizedBox(height: 14),
            if (_isLoginMode) ...<Widget>[
              ReceiptTape(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const SectionEyebrow('Hesap girişi'),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('login-email-input'),
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'E-posta',
                        prefixIcon: Icon(Icons.mail_outline, size: 19),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('login-password-input'),
                      controller: _passwordCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Şifre',
                        prefixIcon: Icon(Icons.lock_outline, size: 19),
                      ),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      key: const Key('login-submit-button'),
                      onPressed: _isSubmitting ? null : () => _handleLogin(),
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.login, size: 18),
                      label: Text(
                        _isSubmitting ? 'Giriş yapılıyor...' : 'Defteri aç',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              LedgerSheet(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        const StampLabel(
                          text: 'Hazır demo hesapları',
                          icon: Icons.verified_user_outlined,
                        ),
                        Text(
                          'Şifre: demo1234',
                          style: TextStyle(
                            color: palette.mutedForeground,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Bir profile dokunarak bilgileri doldur veya doğrudan giriş yap:',
                      style: TextStyle(
                        color: palette.mutedForeground,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _DemoGroupSection(
                      title: 'Ebeveyn profilleri (Yılmaz ailesi)',
                      accounts: parents,
                      selectedEmail: _emailCtrl.text,
                      onSelect: (acc) => _handleLogin(quickEmail: acc.email),
                    ),
                    _DemoGroupSection(
                      title: '18 yaş altı çocuk profilleri (Çocuk Lite Modu)',
                      accounts: minorChildren,
                      selectedEmail: _emailCtrl.text,
                      onSelect: (acc) => _handleLogin(quickEmail: acc.email),
                    ),
                    _DemoGroupSection(
                      title: 'Yetişkin çocuk profili (Klasik mod)',
                      accounts: adultChildren,
                      selectedEmail: _emailCtrl.text,
                      onSelect: (acc) => _handleLogin(quickEmail: acc.email),
                    ),
                    _DemoGroupSection(
                      title: 'Bireysel kullanıcı profili',
                      accounts: individuals,
                      selectedEmail: _emailCtrl.text,
                      onSelect: (acc) => _handleLogin(quickEmail: acc.email),
                    ),
                  ],
                ),
              ),
            ] else ...<Widget>[
              ReceiptTape(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const SectionEyebrow('Yeni hesap oluştur'),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Ad soyad',
                        hintText: 'Örn. Zeynep Kaya',
                        prefixIcon: Icon(Icons.person_outline, size: 19),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'E-posta',
                        hintText: 'ornek@eposta.com',
                        prefixIcon: Icon(Icons.mail_outline, size: 19),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _passwordCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Şifre (en az 8 karakter)',
                        prefixIcon: Icon(Icons.lock_outline, size: 19),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<UserRole>(
                      initialValue: _registerRole,
                      decoration: const InputDecoration(
                        labelText: 'Kullanım tipi',
                        prefixIcon: Icon(Icons.groups_outlined, size: 19),
                      ),
                      items: const <DropdownMenuItem<UserRole>>[
                        DropdownMenuItem<UserRole>(
                          value: UserRole.individual,
                          child: Text('Bireysel kullanıcı'),
                        ),
                        DropdownMenuItem<UserRole>(
                          value: UserRole.parent,
                          child: Text('Aile ebeveyni (çocuk profilli)'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _registerRole = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _birthDate,
                          firstDate: DateTime(1930),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null) {
                          setState(() => _birthDate = picked);
                        }
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Doğum tarihi',
                          prefixIcon:
                              Icon(Icons.calendar_today_outlined, size: 18),
                        ),
                        child: Text(
                          formatDateTR(toDateInputString(_birthDate)),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _isSubmitting ? null : _handleRegister,
                      icon: const Icon(Icons.person_add_alt_1, size: 18),
                      label: Text(
                        _isSubmitting ? 'Kaydediliyor...' : 'Hesap oluştur',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  const _ModeTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? palette.primary : palette.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? palette.primary : palette.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? palette.primaryForeground : palette.foreground,
            fontWeight: FontWeight.w800,
            fontSize: 13.5,
          ),
        ),
      ),
    );
  }
}

class _DemoGroupSection extends StatelessWidget {
  const _DemoGroupSection({
    required this.title,
    required this.accounts,
    required this.selectedEmail,
    required this.onSelect,
  });

  final String title;
  final List<DemoAccount> accounts;
  final String selectedEmail;
  final ValueChanged<DemoAccount> onSelect;

  @override
  Widget build(BuildContext context) {
    if (accounts.isEmpty) return const SizedBox.shrink();
    final palette = LedgerPalette.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              color: palette.mutedForeground,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          ...accounts.map((account) {
            final isSelected = account.email == selectedEmail;
            final isMinor = account.ageStatus == AgeStatus.minor;
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => onSelect(account),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? palette.primary.withValues(alpha: 0.1)
                        : palette.background.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected ? palette.primary : palette.border,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      CircleAvatar(
                        radius: 17,
                        backgroundColor: isMinor
                            ? palette.accent.withValues(alpha: 0.25)
                            : palette.primary.withValues(alpha: 0.14),
                        child: Icon(
                          isMinor
                              ? Icons.child_care
                              : account.role == UserRole.parent
                                  ? Icons.family_restroom
                                  : Icons.person_outline,
                          size: 18,
                          color: palette.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Flexible(
                                  child: Text(
                                    account.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                if (account.age != null) ...<Widget>[
                                  const SizedBox(width: 6),
                                  Text(
                                    '· ${account.age} yaş',
                                    style: TextStyle(
                                      color: palette.mutedForeground,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              account.summary,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.mutedForeground,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.arrow_forward_ios,
                        size: 13,
                        color: palette.primary,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
