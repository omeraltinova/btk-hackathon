import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/models/auth_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/features/account/presentation/account_format.dart';
import 'package:cuzdan_kocu/features/account/presentation/account_widgets.dart';

/// Who is signed in: name, e-mail, role, age status and finance level.
class AccountSummaryCard extends StatelessWidget {
  const AccountSummaryCard({super.key, required this.user});

  final AuthUser user;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final ageStatus = user.ageStatus;
    return LedgerSheet(
      padding: accountLedgerPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              CircleAvatar(
                radius: 26,
                backgroundColor: palette.primary,
                foregroundColor: palette.primaryForeground,
                child: Text(
                  user.initials,
                  style: textTheme.titleMedium?.copyWith(color: palette.primaryForeground),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      user.name,
                      style: textTheme.titleLarge,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.email,
                      style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              AccountInfoChip(label: user.roleLabel),
              if (ageStatus != null) AccountInfoChip(label: ageStatusLabel(ageStatus)),
              AccountInfoChip(label: financeLevelLabel(user.financeLevel)),
            ],
          ),
        ],
      ),
    );
  }
}
