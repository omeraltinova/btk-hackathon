import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/core/widgets/stamp_label.dart';

/// Left inset that keeps text clear of the ledger's red margin line.
const EdgeInsets accountLedgerPadding = EdgeInsets.fromLTRB(60, 18, 18, 18);

/// Ledger card with a stamp, title, description, optional footer and one full-width action.
class AccountPanel extends StatelessWidget {
  const AccountPanel({
    super.key,
    required this.stamp,
    required this.title,
    required this.description,
    required this.action,
    this.footer,
  });

  /// Already uppercase Turkish text (the stamp widget does not map dotted i correctly).
  final String stamp;
  final String title;
  final String description;
  final Widget action;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final note = footer;
    return LedgerSheet(
      padding: accountLedgerPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          StampLabel(stamp, tilt: false),
          const SizedBox(height: 12),
          Text(title, style: textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(description, style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground)),
          if (note != null) ...<Widget>[const SizedBox(height: 10), note],
          const SizedBox(height: 16),
          SizedBox(width: double.infinity, child: action),
        ],
      ),
    );
  }
}

/// Inline note in the web's ErrorNote / info style. [isError] tints it destructive.
class AccountNote extends StatelessWidget {
  const AccountNote({super.key, required this.message, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isError
            ? palette.destructive.withValues(alpha: 0.14)
            : palette.background.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(palette.radius),
        border: Border.all(
          color: isError
              ? palette.destructive.withValues(alpha: 0.35)
              : palette.border.withValues(alpha: 0.6),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Text(message, style: Theme.of(context).textTheme.bodyMedium),
      ),
    );
  }
}

/// Small pill used for role, age status and finance level in the summary card.
class AccountInfoChip extends StatelessWidget {
  const AccountInfoChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.muted,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text(label, style: Theme.of(context).textTheme.labelMedium),
      ),
    );
  }
}

/// Spinner sized for a button's icon slot.
class AccountButtonSpinner extends StatelessWidget {
  const AccountButtonSpinner({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2));
  }
}
