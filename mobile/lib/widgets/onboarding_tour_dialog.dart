// First-visit 5-step guided onboarding dialog mirroring `OnboardingTour.tsx`.
// Automatically skipped when `isKidMode == true` or once completed/skipped.

import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/theme.dart';

class _OnboardingStep {
  const _OnboardingStep({
    required this.eyebrow,
    required this.title,
    required this.body,
    required this.icon,
    this.ctaLabel,
    this.destination,
  });

  final String eyebrow;
  final String title;
  final String body;
  final IconData icon;
  final String? ctaLabel;
  final AppDestination? destination;
}

const List<_OnboardingStep> _kTourSteps = <_OnboardingStep>[
  _OnboardingStep(
    eyebrow: 'Hoş geldin',
    title: "Cüzdan Koçu'nun mini turuna hazır mısın?",
    body: '30 saniyede uygulamanın 4 ana parçasını gezeceğiz: işlemler, koç sohbeti, hedefler ve dersler. İstediğin an atlayabilirsin.',
    icon: Icons.auto_awesome_rounded,
  ),
  _OnboardingStep(
    eyebrow: '1. İşlemler',
    title: 'Gelir, gider ve fiş tek yerde toplanır',
    body: 'Tek seferlik harcamayı, tekrarlayan ödemeyi veya bir fişin fotoğrafını İşlemler ekranından girersin. OCR fişi otomatik kategorize eder.',
    icon: Icons.receipt_long_rounded,
    ctaLabel: 'İşlemlere git',
    destination: AppDestination.transactions,
  ),
  _OnboardingStep(
    eyebrow: '2. Koç sohbeti',
    title: 'Soru sor — koç verine bakarak cevaplar',
    body: "Sohbette 'Bu ay markete ne kadar harcadım?', 'Hedeflerimi göster' gibi sorular yazabilirsin. Koç senin verine erişir, başkasınınkine değil.",
    icon: Icons.forum_outlined,
    ctaLabel: 'Sohbete git',
    destination: AppDestination.chat,
  ),
  _OnboardingStep(
    eyebrow: '3. Hedefler ve zarflar',
    title: 'Tatil, eğitim, market — her hedef ve zarf burada',
    body: 'Birikim hedefi belirli bir tutara ulaşmak için para ayırır; tasarruf hedefi bir gider kategorisini kontrollü azaltır. Zarflar ay başı bütçeyi parçalara böler.',
    icon: Icons.track_changes_rounded,
    ctaLabel: 'Hedeflere git',
    destination: AppDestination.goals,
  ),
  _OnboardingStep(
    eyebrow: '4. Dersler',
    title: 'Finans Okulu kısa, somut anlatımlarla yanında',
    body: 'Faiz, enflasyon, asgari ödeme gibi başlıkları sohbet üzerinden açar; çocuk modunda kumbara ve harçlık örnekleriyle gelir. Bu hafta sorusu da burada.',
    icon: Icons.menu_book_rounded,
    ctaLabel: 'Dersleri aç',
    destination: AppDestination.learn,
  ),
];

class OnboardingTourLauncher extends StatefulWidget {
  const OnboardingTourLauncher({
    super.key,
    required this.disabled,
    required this.child,
  });

  final bool disabled;
  final Widget child;

  @override
  State<OnboardingTourLauncher> createState() => _OnboardingTourLauncherState();
}

class _OnboardingTourLauncherState extends State<OnboardingTourLauncher> {
  Timer? _openTimer;
  bool _shownInSession = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybeScheduleTour();
  }

  @override
  void didUpdateWidget(covariant OnboardingTourLauncher oldWidget) {
    super.didUpdateWidget(oldWidget);
    _maybeScheduleTour();
  }

  void _maybeScheduleTour() {
    if (widget.disabled || _shownInSession) return;
    final state = AppStateScope.of(context);
    if (state.isKidMode || state.hasCompletedOnboarding) return;

    _openTimer?.cancel();
    _openTimer = Timer(const Duration(milliseconds: 650), () {
      if (!mounted || _shownInSession) return;
      final currentState = AppStateScope.of(context);
      if (currentState.isKidMode || currentState.hasCompletedOnboarding) return;
      _shownInSession = true;
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (BuildContext ctx) => const _OnboardingTourSheet(),
      );
    });
  }

  @override
  void dispose() {
    _openTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _OnboardingTourSheet extends StatefulWidget {
  const _OnboardingTourSheet();

  @override
  State<_OnboardingTourSheet> createState() => _OnboardingTourSheetState();
}

class _OnboardingTourSheetState extends State<_OnboardingTourSheet> {
  int _stepIndex = 0;

  Future<void> _finish(String reason, [AppDestination? jumpTo]) async {
    final state = AppStateScope.of(context);
    await state.markOnboardingDone(reason);
    if (!mounted) return;
    Navigator.of(context).pop();
    if (jumpTo != null) {
      state.navigateTo(jumpTo);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final step = _kTourSteps[_stepIndex];
    final isLast = _stepIndex == _kTourSteps.length - 1;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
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
                  color: tokens.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(step.icon, color: tokens.primary, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      step.eyebrow.toUpperCase(),
                      style: context.eyebrowStyle(),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      step.title,
                      style: context.displayStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Turu kapat',
                onPressed: () => _finish('skipped'),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            step.body,
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: tokens.mutedForeground,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: <Widget>[
              Row(
                children: List<Widget>.generate(_kTourSteps.length, (int idx) {
                  final active = idx == _stepIndex;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.only(right: 6),
                    height: 6,
                    width: active ? 24 : 6,
                    decoration: BoxDecoration(
                      color: active
                          ? tokens.primary
                          : tokens.mutedForeground.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  );
                }),
              ),
              const Spacer(),
              if (step.ctaLabel != null &&
                  step.destination != null) ...<Widget>[
                OutlinedButton(
                  onPressed: () => _finish('completed', step.destination),
                  child: Text(step.ctaLabel!),
                ),
                const SizedBox(width: 8),
              ],
              FilledButton(
                onPressed: isLast
                    ? () => _finish('completed')
                    : () => setState(() => _stepIndex += 1),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(isLast ? 'Turu bitir' : 'Sonraki'),
                    if (!isLast) ...<Widget>[
                      const SizedBox(width: 6),
                      const Icon(Icons.arrow_forward_rounded, size: 16),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (_stepIndex == 0) ...<Widget>[
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => _finish('skipped'),
              child: const Text('Şimdi atla'),
            ),
          ],
        ],
      ),
    );
  }
}
