import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/core/widgets/state_views.dart';
import 'package:cuzdan_kocu/features/account/presentation/account_danger_zone.dart';
import 'package:cuzdan_kocu/features/account/presentation/account_data_export_card.dart';
import 'package:cuzdan_kocu/features/account/presentation/account_email_summary_card.dart';
import 'package:cuzdan_kocu/features/account/presentation/account_profile_form.dart';
import 'package:cuzdan_kocu/features/account/presentation/account_summary_card.dart';

/// "Hesap": profile summary, edit form, weekly summary switch, data export, the danger
/// zone and sign-out. Always the signed-in account, as on the web, even while a child
/// profile is open, so an edit here can never overwrite the child by mistake.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider.select((state) => state.user));
    return AppPageScaffold(
      title: 'Hesap',
      eyebrow: 'Hesap ayarları',
      body: user == null
          ? const LoadingBlock()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: <Widget>[
                AccountSummaryCard(user: user),
                const SizedBox(height: 20),
                const _AccountIntro(),
                const SizedBox(height: 16),
                AccountProfileForm(key: ValueKey<String>(user.id), user: user),
                const SizedBox(height: 16),
                AccountEmailSummaryCard(email: user.email),
                const SizedBox(height: 16),
                const AccountDataExportCard(),
                const SizedBox(height: 16),
                AccountDangerZone(user: user),
                const SizedBox(height: 16),
                const _LogoutButton(),
              ],
            ),
    );
  }
}

class _AccountIntro extends StatelessWidget {
  const _AccountIntro();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('Profil bilgilerini güncelle.', style: textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text(
          'Ad, e-posta, doğum tarihi, finans seviyesi ve şifre bilgileri buradan değişir. '
          'Yaş doğum tarihinden otomatik hesaplanır.',
          style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
        ),
        const SizedBox(height: 16),
        ReceiptTape(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(Icons.verified_user_outlined, color: palette.primary),
                  const SizedBox(width: 10),
                  Expanded(child: Text('Güvenli güncelleme', style: textTheme.titleMedium)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Şifre değiştirmek için mevcut şifre doğrulanır; yaş statüsü manuel değil doğum '
                'tarihinden hesaplanır.',
                style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => context.push('/account/memory'),
                icon: const Icon(Icons.psychology_outlined, size: 18),
                label: const Text('Koç hafızasını gör'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LogoutButton extends ConsumerWidget {
  const _LogoutButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () async {
          final confirmed = await showConfirmDialog(
            context,
            title: 'Çıkış yapılsın mı?',
            message: 'Bu cihazdaki oturum kapatılacak.',
            confirmLabel: 'Çıkış yap',
          );
          if (!confirmed || !context.mounted) return;
          await ref.read(authControllerProvider.notifier).logout();
        },
        icon: const Icon(Icons.logout),
        label: const Text('Çıkış yap'),
      ),
    );
  }
}
