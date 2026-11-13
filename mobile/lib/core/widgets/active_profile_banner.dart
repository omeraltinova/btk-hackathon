import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';

/// Shown while a parent is viewing a child profile. Returns to the parent account
/// with one tap, as the web banner does.
class ActiveProfileBanner extends ConsumerWidget {
  const ActiveProfileBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(authControllerProvider.select((state) => state.activeProfile));
    if (profile == null || !profile.user.isChild) return const SizedBox.shrink();

    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: palette.accent.withValues(alpha: 0.28),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          child: Row(
            children: <Widget>[
              Icon(Icons.child_care, size: 18, color: palette.primary),
              const SizedBox(width: 8),
              Text('Aile profili:', style: textTheme.labelMedium),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  profile.user.name,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelMedium,
                ),
              ),
              TextButton.icon(
                onPressed: () async {
                  await ref.read(authControllerProvider.notifier).clearActiveProfile();
                  if (context.mounted) {
                    showAppMessage(context, 'Ebeveyn profiline dönüldü.');
                  }
                },
                icon: const Icon(Icons.replay, size: 16),
                label: const Text('Dön'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
