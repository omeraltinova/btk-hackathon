import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class _TourStep {
  const _TourStep({
    required this.eyebrow,
    required this.title,
    required this.body,
    required this.icon,
    this.ctaLabel,
    this.ctaRoute,
  });

  final String eyebrow;
  final String title;
  final String body;
  final IconData icon;
  final String? ctaLabel;
  final String? ctaRoute;
}

const List<_TourStep> _tourSteps = <_TourStep>[
  _TourStep(
    eyebrow: 'Hoş geldin',
    title: "Cüzdan Koçu'nun mini turuna hazır mısın?",
    body: '30 saniyede uygulamanın 4 ana parçasını gezeceğiz: işlemler, koç sohbeti, hedefler ve dersler. İstediğin an atlayabilirsin.',
    icon: LucideIcons.sparkles,
  ),
  _TourStep(
    eyebrow: '1. İşlemler',
    title: 'Gelir, gider ve fiş tek yerde toplanır',
    body: 'Tek seferlik harcamayı, tekrarlayan ödemeyi veya bir fişin fotoğrafını İşlemler ekranından girersin. OCR fişi otomatik kategorize eder.',
    icon: LucideIcons.receiptText,
    ctaLabel: 'İşlemlere git',
    ctaRoute: '/transactions',
  ),
  _TourStep(
    eyebrow: '2. Koç sohbeti',
    title: 'Soru sor — koç verine bakarak cevaplar',
    body: "Sohbette 'Bu ay markete ne kadar harcadım?', 'Hedeflerimi göster' gibi sorular yazabilirsin. Koç senin verine erişir, başkasınınkine değil.",
    icon: LucideIcons.messageSquare,
    ctaLabel: 'Sohbete git',
    ctaRoute: '/chat',
  ),
  _TourStep(
    eyebrow: '3. Hedefler ve zarflar',
    title: 'Tatil, eğitim, market — her hedef ve zarf burada',
    body: 'Birikim hedefi belirli bir tutara ulaşmak için para ayırır; tasarruf hedefi bir gider kategorisini kontrollü azaltır. Zarflar ay başı bütçeyi parçalara böler.',
    icon: LucideIcons.target,
    ctaLabel: 'Hedeflere git',
    ctaRoute: '/goals',
  ),
  _TourStep(
    eyebrow: '4. Dersler',
    title: 'Finans Okulu kısa, somut anlatımlarla yanında',
    body: 'Faiz, enflasyon, asgari ödeme gibi başlıkları sohbet üzerinden açar; çocuk modunda kumbara ve harçlık örnekleriyle gelir. Bu hafta sorusu da burada.',
    icon: LucideIcons.bookOpen,
    ctaLabel: 'Dersleri aç',
    ctaRoute: '/learn',
  ),
];

/// Adult-only 5-step guided onboarding tour matching `OnboardingTour.tsx`.
class OnboardingTourDialog extends StatefulWidget {
  const OnboardingTourDialog({super.key, required this.onFinished});

  final void Function(String reason) onFinished;

  @override
  State<OnboardingTourDialog> createState() => _OnboardingTourDialogState();
}

class _OnboardingTourDialogState extends State<OnboardingTourDialog> {
  int _index = 0;

  void _complete(String reason, {String? navigateTo}) {
    widget.onFinished(reason);
    Navigator.of(context).pop();
    if (navigateTo != null) {
      context.go(navigateTo);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final step = _tourSteps[_index];
    final isLast = _index == _tourSteps.length - 1;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: c.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(step.icon, size: 22, color: c.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        step.eyebrow.toUpperCase(),
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        step.title,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Turu kapat',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _complete('skipped'),
                  icon: const Icon(LucideIcons.x, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              step.body,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: c.mutedForeground, height: 1.5),
            ),
            const SizedBox(height: 20),
            Row(
              children: <Widget>[
                Row(
                  children: List<Widget>.generate(_tourSteps.length, (i) {
                    final active = i == _index;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.only(right: 6),
                      width: active ? 22 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: active
                            ? c.primary
                            : c.mutedForeground.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    );
                  }),
                ),
                const Spacer(),
                if (step.ctaRoute != null && step.ctaLabel != null) ...<Widget>[
                  OutlinedButton(
                    onPressed: () =>
                        _complete('completed', navigateTo: step.ctaRoute),
                    child: Text(step.ctaLabel!),
                  ),
                  const SizedBox(width: 8),
                ],
                FilledButton(
                  onPressed: isLast
                      ? () => _complete('completed')
                      : () => setState(() => _index += 1),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(isLast ? 'Turu bitir' : 'Sonraki'),
                      if (!isLast) ...<Widget>[
                        const SizedBox(width: 6),
                        const Icon(LucideIcons.arrowRight, size: 16),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (_index == 0) ...<Widget>[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => _complete('skipped'),
                child: const Text('Şimdi atla'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
