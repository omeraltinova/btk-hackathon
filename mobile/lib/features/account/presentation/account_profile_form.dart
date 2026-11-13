import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/models/auth_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/features/account/presentation/account_format.dart';
import 'package:cuzdan_kocu/features/account/presentation/account_widgets.dart';

const int _minPasswordLength = 8;
final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Profile edit form (web AccountClient). Child profiles keep their finance level and
/// password locked, because the backend refuses those changes for them.
class AccountProfileForm extends ConsumerStatefulWidget {
  const AccountProfileForm({super.key, required this.user});

  final AuthUser user;

  @override
  ConsumerState<AccountProfileForm> createState() => _AccountProfileFormState();
}

class _AccountProfileFormState extends ConsumerState<AccountProfileForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(text: widget.user.name);
  late final TextEditingController _email = TextEditingController(text: widget.user.email);
  final TextEditingController _currentPassword = TextEditingController();
  final TextEditingController _newPassword = TextEditingController();
  late String? _birthDate = widget.user.birthDate;
  late String _financeLevel = editableFinanceLevel(widget.user.financeLevel);
  bool _isSaving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _currentPassword.dispose();
    _newPassword.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(authControllerProvider.select((state) => state.identity)) ?? widget.user;
    final error = _error;
    return LedgerSheet(
      padding: const EdgeInsets.fromLTRB(60, 20, 18, 20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (error != null) ...<Widget>[
              AccountNote(message: error, isError: true),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const <String>[AutofillHints.name],
              decoration: const InputDecoration(labelText: 'Ad soyad'),
              validator: _validateName,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              autofillHints: const <String>[AutofillHints.email],
              decoration: const InputDecoration(labelText: 'E-posta'),
              validator: _validateEmail,
            ),
            const SizedBox(height: 14),
            _buildBirthDateField(live),
            const SizedBox(height: 14),
            _buildFinanceLevelField(live),
            const SizedBox(height: 16),
            if (live.isChild)
              const AccountNote(message: 'Bu profil için şifre değiştirilemez.')
            else
              _buildPasswordFields(),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _isSaving ? null : _save,
              icon: _isSaving
                  ? const AccountButtonSpinner()
                  : const Icon(Icons.save_outlined, size: 18),
              label: Text(_isSaving ? 'Kaydediliyor...' : 'Bilgileri kaydet'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBirthDateField(AuthUser live) {
    final birthDate = _birthDate;
    return InkWell(
      borderRadius: BorderRadius.circular(context.palette.radius),
      onTap: _pickBirthDate,
      child: InputDecorator(
        isEmpty: birthDate == null,
        decoration: InputDecoration(
          labelText: 'Doğum tarihi',
          helperText: ageHelperText(live.age, live.ageStatus),
          suffixIcon: birthDate == null
              ? const Icon(Icons.calendar_today_outlined, size: 18)
              : IconButton(
                  tooltip: 'Doğum tarihini temizle',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => setState(() => _birthDate = null),
                ),
        ),
        child: Text(birthDate == null ? '' : formatApiDate(birthDate)),
      ),
    );
  }

  Widget _buildFinanceLevelField(AuthUser live) {
    if (live.isChild) {
      return InputDecorator(
        isEmpty: false,
        decoration: const InputDecoration(
          labelText: 'Finans seviyesi',
          helperText: 'Çocuk profili finans seviyesi aile ekranından yönetilir.',
        ),
        child: Text(financeLevelLabel(live.financeLevel)),
      );
    }
    return DropdownButtonFormField<String>(
      initialValue: _financeLevel,
      decoration: const InputDecoration(labelText: 'Finans seviyesi'),
      items: <DropdownMenuItem<String>>[
        for (final level in editableFinanceLevelLabels.keys)
          DropdownMenuItem<String>(value: level, child: Text(financeLevelLabel(level))),
      ],
      onChanged: (value) {
        if (value != null) setState(() => _financeLevel = value);
      },
    );
  }

  Widget _buildPasswordFields() {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(palette.radiusLarge),
        border: Border.all(color: palette.primary.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TextFormField(
              controller: _currentPassword,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              textInputAction: TextInputAction.next,
              autofillHints: const <String>[AutofillHints.password],
              decoration: const InputDecoration(
                labelText: 'Mevcut şifre',
                hintText: 'Şifre değişecekse',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _newPassword,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              textInputAction: TextInputAction.done,
              autofillHints: const <String>[AutofillHints.newPassword],
              decoration: const InputDecoration(
                labelText: 'Yeni şifre',
                hintText: 'En az 8 karakter',
              ),
              validator: _validateNewPassword,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickBirthDate() async {
    final today = istanbulNow();
    final lastDate = DateTime(today.year, today.month, today.day);
    final current = DateTime.tryParse(_birthDate ?? '');
    final picked = await showDatePicker(
      context: context,
      initialDate: current != null && !current.isAfter(lastDate)
          ? current
          : DateTime(today.year - 25, today.month, today.day),
      firstDate: DateTime(1900),
      lastDate: lastDate,
    );
    if (picked == null || !mounted) return;
    setState(() => _birthDate = toApiDate(picked));
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final birthDate = _birthDate;
    if (birthDate != null && birthDate.compareTo(toApiDate(istanbulNow())) > 0) {
      setState(() => _error = 'Doğum tarihi gelecekte olamaz.');
      return;
    }
    final currentPassword = _currentPassword.text;
    final newPassword = _newPassword.text;
    if (currentPassword.isEmpty != newPassword.isEmpty) {
      setState(() => _error = 'Şifre değiştirmek için mevcut ve yeni şifre birlikte gerekli.');
      return;
    }

    final isChild = (ref.read(authControllerProvider).identity ?? widget.user).isChild;
    final changesPassword = currentPassword.isNotEmpty;
    final input = AccountUpdateInput(
      name: _name.text.trim(),
      email: _email.text.trim(),
      birthDate: birthDate,
      clearBirthDate: birthDate == null,
      financeLevel: isChild ? null : _financeLevel,
      currentPassword: changesPassword ? currentPassword : null,
      newPassword: changesPassword ? newPassword : null,
    );

    setState(() => _isSaving = true);
    try {
      await ref.read(authControllerProvider.notifier).updateAccount(input);
      if (!mounted) return;
      _currentPassword.clear();
      _newPassword.clear();
      showAppMessage(context, 'Hesap bilgileri güncellendi.');
    } on Object catch (error) {
      if (mounted) {
        setState(() => _error = errorMessage(error, 'Hesap bilgileri güncellenemedi.'));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  String? _validateName(String? value) =>
      (value ?? '').trim().length < 2 ? 'Ad soyad en az 2 karakter olmalı.' : null;

  String? _validateEmail(String? value) =>
      _emailPattern.hasMatch((value ?? '').trim()) ? null : 'Geçerli bir e-posta adresi girin.';

  String? _validateNewPassword(String? value) {
    final text = value ?? '';
    return text.isNotEmpty && text.length < _minPasswordLength
        ? 'Yeni şifre en az 8 karakter olmalı.'
        : null;
  }
}
