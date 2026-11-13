import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/models/auth_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/features/account/presentation/account_format.dart';
import 'package:cuzdan_kocu/features/account/presentation/account_widgets.dart';

/// "Tehlikeli bölge": permanent account deletion. Demo accounts cannot be deleted.
class AccountDangerZone extends ConsumerWidget {
  const AccountDangerZone({super.key, required this.user});

  final AuthUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final deleteButton = FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: palette.destructive,
        foregroundColor: palette.destructiveForeground,
      ),
      onPressed: user.isDemo ? null : () => _confirmDelete(context, ref),
      icon: const Icon(Icons.delete_outline, size: 18),
      label: const Text('Hesabımı sil'),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.destructive.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(palette.radiusLarge),
        border: Border.all(color: palette.destructive.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.destructive.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(Icons.shield_outlined, color: palette.destructive),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Tehlikeli bölge', style: textTheme.headlineSmall),
                      const SizedBox(height: 6),
                      Text(
                        'Hesabını sildiğinde tüm işlemlerin, fişlerin, hedeflerin, aboneliklerin '
                        've hafıza notların kalıcı olarak silinir. Bu işlem geri alınamaz.',
                        style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (user.isDemo) ...<Widget>[
              const SizedBox(height: 14),
              const AccountNote(
                message: 'Demo hesabı silinemez. Demo hesaplar jüri ve sunum için korunur.',
              ),
            ],
            const SizedBox(height: 14),
            if (user.isDemo)
              Tooltip(message: 'Demo hesabı silinemez.', child: deleteButton)
            else
              deleteButton,
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final deleted = await showDialog<bool>(
      context: context,
      builder: (_) => _DeleteAccountDialog(isParent: user.isParent),
    );
    if (deleted != true || !context.mounted) return;
    showAppMessage(context, 'Hesabın silindi.');
    await ref.read(authControllerProvider.notifier).logout();
  }
}

/// Asks for the current password, then deletes the account. The dialog closes before the
/// caller signs out, so no dialog is left behind on the login screen.
class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog({required this.isParent});

  final bool isParent;

  @override
  ConsumerState<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _password = TextEditingController();
  bool _isSubmitting = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final repository = ref.read(authRepositoryProvider);
    final navigator = Navigator.of(context);
    setState(() => _isSubmitting = true);
    try {
      await repository.deleteMe(currentPassword: _password.text);
      navigator.pop(true);
    } on Object catch (error) {
      if (mounted) {
        setState(() => _error = errorMessage(error, 'Hesap silinemedi, tekrar dener misin?'));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final error = _error;
    return AlertDialog(
      title: const Text('Hesabını silmek istediğine emin misin?'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Bu işlem geri alınamaz. Tüm işlemlerin, fişlerin, hedeflerin, aboneliklerin ve '
              'hafıza notların silinecek.',
              style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
            ),
            if (widget.isParent) ...<Widget>[
              const SizedBox(height: 12),
              const AccountNote(
                message: 'Çocuk profilleri ve onlara ait tüm veriler de silinecek.',
                isError: true,
              ),
            ],
            const SizedBox(height: 16),
            TextFormField(
              controller: _password,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              autofillHints: const <String>[AutofillHints.password],
              decoration: const InputDecoration(labelText: 'Mevcut şifre'),
              validator: (value) => (value ?? '').isEmpty ? 'Mevcut şifreni gir.' : null,
              onFieldSubmitted: (_) => _submit(),
            ),
            if (error != null) ...<Widget>[
              const SizedBox(height: 12),
              AccountNote(message: error, isError: true),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Vazgeç'),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: palette.destructive,
            foregroundColor: palette.destructiveForeground,
          ),
          onPressed: _isSubmitting ? null : _submit,
          icon: _isSubmitting
              ? const AccountButtonSpinner()
              : const Icon(Icons.delete_outline, size: 18),
          label: const Text('Hesabımı kalıcı olarak sil'),
        ),
      ],
    );
  }
}
