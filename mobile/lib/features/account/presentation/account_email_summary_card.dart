import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/features/account/application/account_preferences.dart';
import 'package:cuzdan_kocu/features/account/presentation/account_format.dart';
import 'package:cuzdan_kocu/features/account/presentation/account_widgets.dart';

const String _summaryCopy =
    'Açık olduğunda haftanın geliri, gideri, en yüksek üç kategorisi ve hedef ilerlemen '
    'pazartesi sabahı kısa bir e-posta olarak gelir.';

/// Weekly summary switch. Demo stage: the choice is saved on this device and no e-mail is sent.
class AccountEmailSummaryCard extends ConsumerWidget {
  const AccountEmailSummaryCard({super.key, required this.email});

  final String email;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(emailSummaryProvider);
    final description = email.isEmpty ? _summaryCopy : '$_summaryCopy Gönderim adresi: $email.';
    final footer = enabled
        ? 'Sonraki gönderim yaklaşık ${nextMondayLabel(istanbulNow())}.'
        : 'Demo aşamasında gerçek e-posta gönderilmez; bu tercih yalnızca cihazına kaydedilir.';
    return AccountPanel(
      stamp: 'HAFTALIK ÖZET',
      title: 'Pazartesi sabahı özet e-postası',
      description: description,
      footer: Text(footer, style: Theme.of(context).textTheme.bodySmall),
      action: Semantics(
        toggled: enabled,
        child: enabled
            ? FilledButton.icon(
                onPressed: () => _toggle(context, ref, current: true),
                icon: const Icon(Icons.mail_outline, size: 18),
                label: const Text('Açık'),
              )
            : OutlinedButton.icon(
                onPressed: () => _toggle(context, ref, current: false),
                icon: const Icon(Icons.mail_outline, size: 18),
                label: const Text('Kapalı'),
              ),
      ),
    );
  }

  void _toggle(BuildContext context, WidgetRef ref, {required bool current}) {
    final next = !current;
    ref.read(emailSummaryProvider.notifier).set(next);
    showAppMessage(
      context,
      next ? 'Haftalık özet e-postası planlandı.' : 'Haftalık özet e-postası kapatıldı.',
    );
  }
}
