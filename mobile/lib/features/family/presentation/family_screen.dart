import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/core/widgets/stamp_label.dart';
import 'package:cuzdan_kocu/features/family/application/family_controller.dart';
import 'package:cuzdan_kocu/features/family/presentation/family_add_child_form.dart';
import 'package:cuzdan_kocu/features/family/presentation/family_overview_section.dart';
import 'package:cuzdan_kocu/features/family/presentation/family_profiles_section.dart';
import 'package:cuzdan_kocu/features/family/presentation/family_widgets.dart';

/// Aile: the parent's view of the household. Overview, child profiles and profile switching.
/// Opened from "Daha" for parent accounts (the shell hides it otherwise). Web equivalent:
/// `frontend/app/(app)/family/page.tsx` and `FamilyClient`.
class FamilyScreen extends ConsumerWidget {
  const FamilyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isParent = ref.watch(
      authControllerProvider.select((state) => state.user?.isParent ?? false),
    );
    return AppPageScaffold(
      title: 'Aile',
      body: isParent ? const _ParentFamilyBody() : const _NonParentFamilyBody(),
    );
  }
}

class _ParentFamilyBody extends ConsumerWidget {
  const _ParentFamilyBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final family = ref.watch(familyControllerProvider);
    final controller = ref.read(familyControllerProvider.notifier);
    final overview = family.overview;
    final loadError = family.loadError;
    return RefreshIndicator(
      onRefresh: controller.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: <Widget>[
          const _FamilyHero(),
          const SizedBox(height: 16),
          if (loadError != null && family.hasData) ...<Widget>[
            FamilyErrorNote(message: loadError),
            const SizedBox(height: 16),
          ],
          if (overview != null) ...<Widget>[
            FamilyOverviewSection(
              key: const ValueKey<String>('family-overview'),
              overview: overview,
            ),
            const SizedBox(height: 28),
          ],
          const FamilyAddChildForm(),
          const SizedBox(height: 28),
          FamilyProfilesSection(family: family, onRetry: controller.load),
        ],
      ),
    );
  }
}

/// Child and individual accounts get the same copy the web shows them: the family
/// endpoints refuse non-parents with this message.
class _NonParentFamilyBody extends StatelessWidget {
  const _NonParentFamilyBody();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: const <Widget>[
        _FamilyHero(),
        SizedBox(height: 16),
        FamilyErrorNote(message: 'Aile yönetimi için ebeveyn hesabı gerekli.'),
      ],
    );
  }
}

class _FamilyHero extends StatelessWidget {
  const _FamilyHero();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LedgerSheet(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              StampLabel(upperTr('Aile modu')),
              const SizedBox(height: 16),
              Text('Aynı evde farklı finans dili.', style: textTheme.headlineLarge),
              const SizedBox(height: 12),
              Text(
                'Ebeveyn çocuk profillerini yönetir; çocuk moduna geçince panel ve sohbet o '
                'profilin güvenli veri kapsamıyla çalışır.',
                style: textTheme.bodyLarge?.copyWith(
                  color: palette.foreground.withValues(alpha: 0.78),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ReceiptTape(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(Icons.verified_user_outlined, size: 26, color: palette.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Veri sınırı görünür', style: textTheme.titleLarge),
                    const SizedBox(height: 6),
                    Text(
                      'Çocuk kendi kayıtlarını görür; ebeveyn aile toplamını yönetir.',
                      style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
