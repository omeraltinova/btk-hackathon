import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/stamp_label.dart';

/// Brand block above the form card: wallet badge, app name and ledger subtitle.
class AuthBrandHeader extends StatelessWidget {
  const AuthBrandHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: <Widget>[
        Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: palette.primary,
            borderRadius: BorderRadius.circular(18),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: palette.foreground.withValues(alpha: 0.2),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Icon(
            Icons.account_balance_wallet_outlined,
            size: 28,
            color: palette.primaryForeground,
          ),
        ),
        const SizedBox(height: 14),
        Semantics(
          header: true,
          child: Text('Cüzdan Koçu', textAlign: TextAlign.center, style: textTheme.displaySmall),
        ),
        const SizedBox(height: 4),
        Text(
          'Ev bütçesi defteri',
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
        ),
      ],
    );
  }
}

/// Stamp, title and one-line hint at the top of a form card.
class AuthCardHeader extends StatelessWidget {
  const AuthCardHeader({
    super.key,
    required this.stamp,
    required this.title,
    required this.subtitle,
  });

  final String stamp;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: <Widget>[
        StampLabel(stamp),
        const SizedBox(height: 14),
        Semantics(
          header: true,
          child: Text(title, textAlign: TextAlign.center, style: textTheme.headlineMedium),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
        ),
      ],
    );
  }
}

/// Inline message for a rejected login or register attempt.
class AuthErrorBanner extends StatelessWidget {
  const AuthErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.destructive.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.destructive.withValues(alpha: 0.35)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Text(message, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ),
    );
  }
}

/// A question and a link under the form, such as "Henüz hesabın yok mu? Kayıt ol".
class AuthSwitchPrompt extends StatelessWidget {
  const AuthSwitchPrompt({
    super.key,
    required this.prompt,
    required this.actionLabel,
    required this.onPressed,
  });

  final String prompt;
  final String actionLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(
          prompt,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
        ),
        TextButton(onPressed: onPressed, child: Text(actionLabel)),
      ],
    );
  }
}

/// Full-width primary action. Shows [busyLabel] and a spinner while a request runs.
class AuthSubmitButton extends StatelessWidget {
  const AuthSubmitButton({
    super.key,
    required this.label,
    required this.busyLabel,
    required this.busy,
    required this.onPressed,
  });

  final String label;
  final String busyLabel;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return FilledButton(
      onPressed: busy ? null : onPressed,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(busy ? busyLabel : label),
          const SizedBox(width: 8),
          if (busy)
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: palette.primaryForeground),
            )
          else
            const Icon(Icons.arrow_forward, size: 18),
        ],
      ),
    );
  }
}
