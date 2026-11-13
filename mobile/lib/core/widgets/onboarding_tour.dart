import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuzdan_kocu/core/auth/kid_mode.dart';
import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/storage/app_preferences.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';

/// Where the "seen" flag lives: one key per device, as on the web. The stored value is
/// `completed` or `skipped`.
const String onboardingTourStorageKey = 'cuzdan-kocu.onboarding-tour';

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
  final String? route;
}

const List<_TourStep> _steps = <_TourStep>[
  _TourStep(
    eyebrow: 'Hoş geldin',
    title: "Cüzdan Koçu'nun mini turuna hazır mısın?",
    body:
        '30 saniyede uygulamanın 4 ana parçasını gezeceğiz: işlemler, koç sohbeti, hedefler ve dersler. İstediğin an atlayabilirsin.',
    icon: Icons.auto_awesome,
  ),
  _TourStep(
    eyebrow: '1. İşlemler',
    title: 'Gelir, gider ve fiş tek yerde toplanır',
    body:
        'Tek seferlik harcamayı, tekrarlayan ödemeyi veya bir fişin fotoğrafını İşlemler ekranından girersin. OCR fişi otomatik kategorize eder.',
    icon: Icons.receipt_long_outlined,
    ctaLabel: 'İşlemlere git',
    route: '/transactions',
  ),
  _TourStep(
    eyebrow: '2. Koç sohbeti',
    title: 'Soru sor — koç verine bakarak cevaplar',
    body:
        "Sohbette 'Bu ay markete ne kadar harcadım?', 'Hedeflerimi göster' gibi sorular yazabilirsin. Koç senin verine erişir, başkasınınkine değil.",
    icon: Icons.chat_bubble_outline,
    ctaLabel: 'Sohbete git',
    route: '/chat',
  ),
  _TourStep(
    eyebrow: '3. Hedefler ve zarflar',
    title: 'Tatil, eğitim, market — her hedef ve zarf burada',
    body:
        'Birikim hedefi belirli bir tutara ulaşmak için para ayırır; tasarruf hedefi bir gider kategorisini kontrollü azaltır. Zarflar ay başı bütçeyi parçalara böler.',
    icon: Icons.flag_outlined,
    ctaLabel: 'Hedeflere git',
    route: '/goals',
  ),
  _TourStep(
    eyebrow: '4. Dersler',
    title: 'Finans Okulu kısa, somut anlatımlarla yanında',
    body:
        'Faiz, enflasyon, asgari ödeme gibi başlıkları sohbet üzerinden açar; çocuk modunda kumbara ve harçlık örnekleriyle gelir. Bu hafta sorusu da burada.',
    icon: Icons.menu_book_outlined,
    ctaLabel: 'Dersleri aç',
    route: '/learn',
  ),
];

/// Opens the tour once per device, a moment after the page is shown. The Panel and İşlemler
/// both mount it, as the web mounts `OnboardingTour` on both dashboard views. Kids never see it.
class OnboardingTourHost extends ConsumerStatefulWidget {
  const OnboardingTourHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<OnboardingTourHost> createState() => _OnboardingTourHostState();
}

class _OnboardingTourHostState extends ConsumerState<OnboardingTourHost> {
  static const Duration _delay = Duration(milliseconds: 600);

  Timer? _timer;
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _schedule();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _schedule() {
    if (_scheduled || ref.read(isKidModeProvider)) return;
    final preferences = ref.read(sharedPreferencesProvider);
    if (preferences.getString(onboardingTourStorageKey) != null) return;
    _scheduled = true;
    _timer = Timer(_delay, () {
      if (!mounted) return;
      unawaited(
        showOnboardingTour(
          context: context,
          preferences: preferences,
          storageKey: onboardingTourStorageKey,
          onOpenRoute: (route) {
            if (mounted) context.go(route);
          },
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Opens the five-step tour. It cannot be dismissed by tapping outside; closing,
/// skipping or finishing records the choice. [onOpenRoute] runs for the step CTAs.
Future<void> showOnboardingTour({
  required BuildContext context,
  required SharedPreferences preferences,
  required String storageKey,
  required void Function(String route) onOpenRoute,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => _OnboardingTourDialog(
      preferences: preferences,
      storageKey: storageKey,
      onOpenRoute: onOpenRoute,
    ),
  );
}

class _OnboardingTourDialog extends StatefulWidget {
  const _OnboardingTourDialog({
    required this.preferences,
    required this.storageKey,
    required this.onOpenRoute,
  });

  final SharedPreferences preferences;
  final String storageKey;
  final void Function(String route) onOpenRoute;

  @override
  State<_OnboardingTourDialog> createState() => _OnboardingTourDialogState();
}

class _OnboardingTourDialogState extends State<_OnboardingTourDialog> {
  int _stepIndex = 0;

  void _finish(String reason, {String? route}) {
    unawaited(widget.preferences.setString(widget.storageKey, reason));
    Navigator.of(context).pop();
    if (route != null) widget.onOpenRoute(route);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final step = _steps[_stepIndex];
    final isLast = _stepIndex == _steps.length - 1;
    final ctaLabel = step.ctaLabel;
    final route = step.route;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _finish('skipped');
      },
      child: Dialog(
        insetPadding: const EdgeInsets.all(20),
        backgroundColor: palette.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(palette.radiusLarge)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 12, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: palette.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(step.icon, color: palette.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          upperTr(step.eyebrow),
                          style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                        ),
                        const SizedBox(height: 4),
                        Text(step.title, style: textTheme.titleLarge),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Turu kapat',
                    onPressed: () => _finish('skipped'),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                step.body,
                style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
              ),
              const SizedBox(height: 18),
              Row(
                children: <Widget>[
                  for (var index = 0; index < _steps.length; index++) ...<Widget>[
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: index == _stepIndex ? 22 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: index == _stepIndex
                            ? palette.primary
                            : palette.mutedForeground.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  if (ctaLabel != null && route != null)
                    OutlinedButton(
                      onPressed: () => _finish('completed', route: route),
                      child: Text(ctaLabel),
                    ),
                  if (isLast)
                    FilledButton(
                      onPressed: () => _finish('completed'),
                      child: const Text('Turu bitir'),
                    )
                  else
                    FilledButton(
                      onPressed: () => setState(() => _stepIndex += 1),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text('Sonraki'),
                          SizedBox(width: 6),
                          Icon(Icons.arrow_forward, size: 16),
                        ],
                      ),
                    ),
                ],
              ),
              if (_stepIndex == 0)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => _finish('skipped'),
                    child: const Text('Şimdi atla'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
