import 'package:flutter/material.dart';

import '../../core/storage/session_store.dart';
import '../../state/app_state.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';

class _TourStep {
  const _TourStep({
    required this.eyebrow,
    required this.title,
    required this.body,
    required this.icon,
    this.ctaLabel,
    this.route,
  });

  final String eyebrow;
  final String title;
  final String body;
  final IconData icon;
  final String? ctaLabel;
  final AppRoute? route;
}

const _tourSteps = <_TourStep>[
  _TourStep(
    eyebrow: 'Hoş geldin',
    title: "Cüzdan Koçu'nun mini turuna hazır mısın?",
    body: '30 saniyede uygulamanın 4 ana parçasını gezeceğiz: işlemler, koç sohbeti, hedefler ve dersler. İstediğin an atlayabilirsin.',
    icon: Icons.auto_awesome_rounded,
  ),
  _TourStep(
    eyebrow: '1. İşlemler',
    title: 'Gelir, gider ve fiş tek yerde toplanır',
    body: 'Tek seferlik harcamayı, tekrarlayan ödemeyi veya bir fişin fotoğrafını İşlemler ekranından girersin. OCR fişi otomatik kategorize eder.',
    icon: Icons.receipt_long_rounded,
    ctaLabel: 'İşlemlere git',
    route: AppRoute.transactions,
  ),
  _TourStep(
    eyebrow: '2. Koç sohbeti',
    title: 'Soru sor — koç verine bakarak cevaplar',
    body: "Sohbette 'Bu ay markete ne kadar harcadım?', 'Hedeflerimi göster' gibi sorular yazabilirsin. Koç senin verine erişir, başkasınınkine değil.",
    icon: Icons.forum_rounded,
    ctaLabel: 'Sohbete git',
    route: AppRoute.chat,
  ),
  _TourStep(
    eyebrow: '3. Hedefler ve zarflar',
    title: 'Tatil, eğitim, market — her hedef ve zarf burada',
    body: 'Birikim hedefi belirli bir tutara ulaşmak için para ayırır; tasarruf hedefi bir gider kategorisini kontrollü azaltır. Zarflar ay başı bütçeyi parçalara böler.',
    icon: Icons.track_changes_rounded,
    ctaLabel: 'Hedeflere git',
    route: AppRoute.goals,
  ),
  _TourStep(
    eyebrow: '4. Dersler',
    title: 'Finans Okulu kısa, somut anlatımlarla yanında',
    body: 'Faiz, enflasyon, asgari ödeme gibi başlıkları sohbet üzerinden açar; çocuk modunda kumbara ve harçlık örnekleriyle gelir. Bu hafta sorusu da burada.',
    icon: Icons.menu_book_rounded,
    ctaLabel: 'Dersleri aç',
    route: AppRoute.learn,
  ),
];

/// Interactive 5-step onboarding tour dialog. Skipped automatically in Kid Lite mode.
/// Mirrors `frontend/components/OnboardingTour.tsx`.
Future<void> showOnboardingTourIfNeeded(
  BuildContext context, {
  required SessionStore store,
  required bool disabled,
  required void Function(AppRoute route) onNavigate,
}) async {
  if (disabled || store.readOnboardingTourStatus() != null) return;
  if (!context.mounted) return;

  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _OnboardingTourDialog(
      onDone: (reason) async {
        await store.writeOnboardingTourStatus(reason);
        if (ctx.mounted) Navigator.of(ctx).pop();
      },
      onNavigate: (route) async {
        await store.writeOnboardingTourStatus('completed');
        if (ctx.mounted) Navigator.of(ctx).pop();
        onNavigate(route);
      },
    ),
  );
}

class _OnboardingTourDialog extends StatefulWidget {
  const _OnboardingTourDialog({
    required this.onDone,
    required this.onNavigate,
  });

  final Future<void> Function(String reason) onDone;
  final Future<void> Function(AppRoute route) onNavigate;

  @override
  State<_OnboardingTourDialog> createState() => _OnboardingTourDialogState();
}

class _OnboardingTourDialogState extends State<_OnboardingTourDialog> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    final step = _tourSteps[_index];
    final isLast = _index == _tourSteps.length - 1;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      backgroundColor: palette.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(color: palette.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: palette.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(step.icon, color: palette.primary),
                ),
                const SizedBox(width: 12),
                Expanded(child: Eyebrow(step.eyebrow)),
                IconButton(
                  tooltip: 'Turu atla',
                  onPressed: () => widget.onDone('skipped'),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(step.title, style: context.displayStyle(size: 22)),
            const SizedBox(height: 10),
            Text(
              step.body,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: palette.mutedForeground,
                height: 1.5,
              ),
            ),
            if (step.ctaLabel != null && step.route != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => widget.onNavigate(step.route!),
                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                label: Text(step.ctaLabel!),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                Row(
                  children: List<Widget>.generate(_tourSteps.length, (i) {
                    final active = i == _index;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.only(right: 5),
                      width: active ? 18 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: active ? palette.primary : palette.muted,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    );
                  }),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => widget.onDone('skipped'),
                  child: const Text('Atla'),
                ),
                const SizedBox(width: 6),
                FilledButton(
                  onPressed: () {
                    if (isLast) {
                      widget.onDone('completed');
                    } else {
                      setState(() => _index += 1);
                    }
                  },
                  child: Text(isLast ? 'Başlayalım' : 'Sonraki'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
