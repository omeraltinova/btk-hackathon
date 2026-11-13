import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/models/auth_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/core/widgets/stamp_label.dart';
import 'package:cuzdan_kocu/features/auth/application/demo_accounts.dart';

/// Demo shortcuts under the login form. Tapping an account signs in as that account.
class DemoAccountPicker extends ConsumerWidget {
  const DemoAccountPicker({super.key, required this.enabled, required this.onSelected});

  final bool enabled;
  final ValueChanged<DemoAccount> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(demoAccountsProvider);
    return accounts.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      error: (_, _) => _DemoLoadError(onRetry: () => ref.invalidate(demoAccountsProvider)),
      data: (list) {
        if (list.isEmpty) return const SizedBox.shrink();
        return Opacity(
          opacity: enabled ? 1 : 0.6,
          child: _DemoAccountSheet(
            groups: groupDemoAccounts(list),
            enabled: enabled,
            onSelected: onSelected,
          ),
        );
      },
    );
  }
}

class _DemoAccountSheet extends StatelessWidget {
  const _DemoAccountSheet({required this.groups, required this.enabled, required this.onSelected});

  final List<DemoAccountGroup> groups;
  final bool enabled;
  final ValueChanged<DemoAccount> onSelected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Semantics(
                      header: true,
                      child: Text('Demo hesap seç', style: textTheme.titleLarge),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tek tıkla giriş yap, her perspektiften deneyebilirsin.',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              const StampLabel('Demo'),
            ],
          ),
          for (final group in groups) ...<Widget>[
            const SizedBox(height: 18),
            _DemoGroupSection(group: group, enabled: enabled, onSelected: onSelected),
          ],
        ],
      ),
    );
  }
}

class _DemoGroupSection extends StatelessWidget {
  const _DemoGroupSection({required this.group, required this.enabled, required this.onSelected});

  final DemoAccountGroup group;
  final bool enabled;
  final ValueChanged<DemoAccount> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final copy = _groupCopy(group.kind);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(copy.icon, size: 16, color: palette.primary),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: <InlineSpan>[
                    TextSpan(text: copy.title),
                    TextSpan(
                      text: '  ·  ',
                      style: TextStyle(color: palette.mutedForeground),
                    ),
                    TextSpan(
                      text: copy.helper,
                      style: TextStyle(color: palette.mutedForeground),
                    ),
                  ],
                ),
                style: textTheme.labelMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final account in group.accounts)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _DemoAccountTile(account: account, enabled: enabled, onSelected: onSelected),
          ),
      ],
    );
  }
}

class _DemoAccountTile extends StatelessWidget {
  const _DemoAccountTile({required this.account, required this.enabled, required this.onSelected});

  final DemoAccount account;
  final bool enabled;
  final ValueChanged<DemoAccount> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final tint = _roleTint(palette, account.role);
    final age = account.age;
    return Material(
      color: tint.fill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: tint.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? () => onSelected(account) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      account.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium,
                    ),
                  ),
                  if (age != null) ...<Widget>[
                    const SizedBox(width: 8),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.card.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        child: Text('$age yaş', style: textTheme.labelMedium),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                account.tagline,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall,
              ),
              Text(
                account.email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DemoLoadError extends StatelessWidget {
  const _DemoLoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.muted.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border.withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Demo hesaplar yüklenemedi, e-posta ile giriş yapabilirsin.',
              style: textTheme.bodySmall,
            ),
            TextButton(onPressed: onRetry, child: const Text('Tekrar dene')),
          ],
        ),
      ),
    );
  }
}

({String title, String helper, IconData icon}) _groupCopy(DemoAccountGroupKind kind) =>
    switch (kind) {
      DemoAccountGroupKind.parent => (
        title: 'Aile — Ebeveynler',
        helper: 'Tüm aile verilerini görür',
        icon: Icons.group_outlined,
      ),
      DemoAccountGroupKind.minorChild => (
        title: 'Aile — 18 yaş altı çocuklar',
        helper: 'Otomatik çocuk lite mod',
        icon: Icons.child_friendly_outlined,
      ),
      DemoAccountGroupKind.adultChild => (
        title: 'Aile — 18 yaş üstü çocuklar',
        helper: 'Yetişkin çocuk, klasik arayüz',
        icon: Icons.auto_awesome_outlined,
      ),
      DemoAccountGroupKind.individual => (
        title: 'Bireysel hesap',
        helper: 'Aileden bağımsız',
        icon: Icons.person_outline,
      ),
    };

/// Tints follow the web's `roleAccent`: parents primary, children accent, others secondary.
({Color fill, Color border}) _roleTint(AppPalette palette, String role) => switch (role) {
  'parent' => (
    fill: palette.primary.withValues(alpha: 0.10),
    border: palette.primary.withValues(alpha: 0.40),
  ),
  'child' => (
    fill: palette.accent.withValues(alpha: 0.15),
    border: palette.accent.withValues(alpha: 0.45),
  ),
  _ => (
    fill: palette.secondary.withValues(alpha: 0.25),
    border: palette.secondary.withValues(alpha: 0.55),
  ),
};
