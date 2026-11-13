import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/auth/kid_mode.dart';
import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/theme/theme_mode_controller.dart';
import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/features/notifications/presentation/notifications.dart';

/// "Daha": the rest of the web sidebar, grouped the way the desktop nav was.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final user = auth.user;
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final isKid = ref.watch(isKidModeProvider);
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final isIndividual = user?.isIndividual ?? false;

    return AppPageScaffold(
      title: 'Daha',
      eyebrow: 'Cüzdan Koçu',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: <Widget>[
          LedgerSheet(
            child: Row(
              children: <Widget>[
                CircleAvatar(
                  backgroundColor: palette.primary,
                  foregroundColor: palette.primaryForeground,
                  child: Text(user?.initials ?? '?'),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(user?.name ?? 'Cüzdan Koçu', style: textTheme.titleMedium),
                      Text(
                        user == null ? '' : '${user.roleLabel} · ${user.email}',
                        style: textTheme.bodySmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _SectionTitle('Finans'),
          _MenuCard(
            children: <Widget>[
              _MenuTile(
                icon: Icons.stacked_line_chart,
                title: 'Gelir / Gider',
                subtitle: 'Tarih aralığına göre dökümler ve düzenleme',
                onTap: () => context.push('/income-expense'),
              ),
              _MenuTile(
                icon: Icons.mail_outline,
                title: 'Zarflar',
                subtitle: 'Kategori bütçeleri ve kalan limitler',
                onTap: () => context.go('/goals?sekme=zarflar'),
              ),
              _MenuTile(
                icon: Icons.menu_book_outlined,
                title: 'Finans Okulu',
                subtitle: 'Seviyeli dersler ve haftalık mini quiz',
                onTap: () => context.go('/learn'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _SectionTitle('Koç ve hafıza'),
          _MenuCard(
            children: <Widget>[
              _MenuTile(
                icon: Icons.history,
                title: 'Sohbet geçmişi',
                subtitle: 'Önceki sohbetler, devam et veya sil',
                onTap: () => context.push('/chat/history'),
              ),
              _MenuTile(
                icon: Icons.psychology_outlined,
                title: 'Koç hafızası',
                subtitle: 'Koçun senin için sakladığı notlar',
                onTap: () => context.push('/account/memory'),
              ),
              _MenuTile(
                icon: Icons.notifications_none,
                title: 'Bildirimler',
                subtitle: 'Koçun sana gösterdiği içgörüler',
                onTap: () => showNotificationsSheet(context),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _SectionTitle('Hesap'),
          _MenuCard(
            children: <Widget>[
              if (!isIndividual && !isKid)
                _MenuTile(
                  icon: Icons.groups_outlined,
                  title: 'Aile',
                  subtitle: 'Aile özeti, çocuk profilleri',
                  onTap: () => context.push('/family'),
                ),
              _MenuTile(
                icon: Icons.person_outline,
                title: 'Hesap bilgileri',
                subtitle: 'Profil, şifre ve veri dışa aktarma',
                onTap: () => context.push('/account'),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.dark_mode_outlined),
                title: const Text('Karanlık tema'),
                subtitle: const Text('Aydınlık tema varsayılandır'),
                value: isDark,
                onChanged: (value) =>
                    ref.read(themeModeProvider.notifier).set(value ? ThemeMode.dark : ThemeMode.light),
              ),
            ],
          ),
          const SizedBox(height: 22),
          OutlinedButton.icon(
            onPressed: () async {
              final confirmed = await showConfirmDialog(
                context,
                title: 'Çıkış yapılsın mı?',
                message: 'Bu cihazdaki oturum kapatılacak.',
                confirmLabel: 'Çıkış yap',
              );
              if (!confirmed) return;
              await ref.read(authControllerProvider.notifier).logout();
            },
            icon: const Icon(Icons.logout),
            label: const Text('Çıkış yap'),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        upperTr(text),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: context.palette.mutedForeground,
          letterSpacing: 1.6,
        ),
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LedgerSheet(
      padding: EdgeInsets.zero,
      child: Column(
        children: <Widget>[
          for (var index = 0; index < children.length; index++) ...<Widget>[
            children[index],
            if (index < children.length - 1)
              Divider(height: 1, indent: 56, color: context.palette.border),
          ],
        ],
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: context.palette.primary),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
