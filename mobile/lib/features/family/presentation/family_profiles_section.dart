import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/models/family_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/cash_envelope.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/core/widgets/section_header.dart';
import 'package:cuzdan_kocu/core/widgets/stamp_label.dart';
import 'package:cuzdan_kocu/core/widgets/state_views.dart';
import 'package:cuzdan_kocu/features/family/application/family_controller.dart';
import 'package:cuzdan_kocu/features/family/presentation/child_profile_sheet.dart';
import 'package:cuzdan_kocu/features/family/presentation/family_format.dart';

/// Parent and child profile cards: switch into a child, edit a child, return to the parent.
class FamilyProfilesSection extends ConsumerStatefulWidget {
  const FamilyProfilesSection({super.key, required this.family, required this.onRetry});

  final FamilyState family;
  final VoidCallback onRetry;

  @override
  ConsumerState<FamilyProfilesSection> createState() => _FamilyProfilesSectionState();
}

class _FamilyProfilesSectionState extends ConsumerState<FamilyProfilesSection> {
  String? _switchingChildId;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final family = widget.family;
    final activeProfileId = ref.watch(
      authControllerProvider.select((state) => state.activeProfile?.user.id),
    );
    final parents = family.members
        .where((member) => member.user.role == 'parent')
        .toList(growable: false);
    final children = family.members
        .where((member) => member.user.role == 'child')
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(
          eyebrow: upperTr('Aile kayıtları'),
          title: 'Profiller',
          trailing: Icon(Icons.groups_outlined, color: palette.primary),
        ),
        const SizedBox(height: 16),
        _buildBody(
          family: family,
          parents: parents,
          children: children,
          activeProfileId: activeProfileId,
        ),
      ],
    );
  }

  Widget _buildBody({
    required FamilyState family,
    required List<FamilyMember> parents,
    required List<FamilyMember> children,
    required String? activeProfileId,
  }) {
    if (family.isLoading) return const _LoadingRow();
    final loadError = family.loadError;
    if (loadError != null && !family.hasData) {
      return ErrorState(message: loadError, onRetry: widget.onRetry);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (var index = 0; index < parents.length; index++) ...<Widget>[
          _ParentCard(
            parent: parents[index],
            showReturn: activeProfileId != null && index == 0,
            onReturn: _returnToParent,
          ),
          const SizedBox(height: 12),
        ],
        if (children.isEmpty)
          const _NoChildrenCard()
        else
          for (final child in children) ...<Widget>[
            _ChildCard(
              member: child,
              isActive: child.user.id == activeProfileId,
              isSwitching: child.user.id == _switchingChildId,
              onEdit: () => _edit(child),
              onSwitch: () => _switchTo(child),
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }

  Future<void> _switchTo(FamilyMember child) async {
    setState(() => _switchingChildId = child.user.id);
    try {
      await ref.read(authControllerProvider.notifier).switchToChild(child.user.id);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _switchingChildId = null);
      showAppMessage(context, error.message, isError: true);
      return;
    }
    if (!mounted) return;
    showAppMessage(context, '${child.user.name} profiline geçildi.');
    context.go('/dashboard');
  }

  Future<void> _edit(FamilyMember child) async {
    final result = await showChildProfileSheet(context, child);
    if (!mounted || result == null) return;
    showAppMessage(
      context,
      result == ChildProfileSheetResult.saved
          ? 'Profil güncellendi.'
          : 'Profil aileden kaldırıldı.',
    );
  }

  Future<void> _returnToParent() async {
    await ref.read(authControllerProvider.notifier).clearActiveProfile();
    if (!mounted) return;
    showAppMessage(context, 'Ebeveyn profiline dönüldü.');
  }
}

/// The web's `variant="secondary"` button. Its disabled colours match so the open profile
/// keeps its look.
ButtonStyle _secondaryButtonStyle(AppPalette palette) => FilledButton.styleFrom(
  backgroundColor: palette.secondary,
  foregroundColor: palette.secondaryForeground,
  disabledBackgroundColor: palette.secondary,
  disabledForegroundColor: palette.secondaryForeground,
);

class _ParentCard extends StatelessWidget {
  const _ParentCard({required this.parent, required this.showReturn, required this.onReturn});

  final FamilyMember parent;
  final bool showReturn;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final user = parent.user;
    return CashEnvelope(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          StampLabel(upperTr('Ebeveyn')),
          const SizedBox(height: 10),
          Text(
            user.name,
            style: textTheme.titleLarge,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            'Aile yöneticisi / ${memberAgeText(user.age, user.ageStatus)}',
            style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
          ),
          if (showReturn) ...<Widget>[
            const SizedBox(height: 14),
            FilledButton(
              style: _secondaryButtonStyle(palette),
              onPressed: onReturn,
              child: const Text('Ebeveyne dön'),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChildCard extends StatelessWidget {
  const _ChildCard({
    required this.member,
    required this.isActive,
    required this.isSwitching,
    required this.onEdit,
    required this.onSwitch,
  });

  final FamilyMember member;
  final bool isActive;
  final bool isSwitching;
  final VoidCallback onEdit;
  final VoidCallback onSwitch;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final user = member.user;
    return ReceiptTape(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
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
                    Text(
                      user.name,
                      style: textTheme.titleLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Aile çocuğu / ${memberAgeText(user.age, user.ageStatus)} / '
                      '${financeLevelLabel(user.financeLevel)}',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  if (isActive) ...<Widget>[const _ActiveBadge(), const SizedBox(height: 8)],
                  OutlinedButton.icon(
                    onPressed: isSwitching ? null : onEdit,
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Düzenle'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          FilledButton(
            style: isActive ? _secondaryButtonStyle(palette) : null,
            onPressed: isSwitching || isActive ? null : onSwitch,
            child: Text(_switchLabel(isSwitching: isSwitching, isActive: isActive)),
          ),
        ],
      ),
    );
  }
}

String _switchLabel({required bool isSwitching, required bool isActive}) {
  if (isSwitching) return 'Geçiliyor...';
  return isActive ? 'Bu profilde aktifsin' : 'Bu profile geç';
}

class _ActiveBadge extends StatelessWidget {
  const _ActiveBadge();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = palette.brightness == Brightness.dark;
    final ink = isDark ? palette.foreground : palette.accentForeground;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.accent.withValues(alpha: isDark ? 0.28 : 0.32),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.accent.withValues(alpha: isDark ? 0.6 : 0.55)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.child_care, size: 14, color: ink),
            const SizedBox(width: 6),
            Text(
              upperTr('Aktif profil'),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: ink),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoChildrenCard extends StatelessWidget {
  const _NoChildrenCard();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return ReceiptTape(
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.child_care, size: 26, color: palette.primary),
          const SizedBox(height: 14),
          Text('Henüz çocuk profili yok', style: textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Bir çocuk profili eklediğinde panel ve sohbet için ayrı güvenli kapsam oluşur.',
            style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
          ),
        ],
      ),
    );
  }
}

class _LoadingRow extends StatelessWidget {
  const _LoadingRow();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ReceiptTape(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
      child: Row(
        children: <Widget>[
          const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(width: 12),
          Text(
            'Aile bilgileri yükleniyor...',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
          ),
        ],
      ),
    );
  }
}
