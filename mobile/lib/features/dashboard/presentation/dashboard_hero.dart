import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/core/widgets/money_text.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_common.dart';

/// Adult header: the ledger card that frames the overview (web: "Gerçek veri defteri").
class DashboardLedgerHero extends StatelessWidget {
  const DashboardLedgerHero({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = context.palette.foreground.withValues(alpha: 0.78);
    return LedgerSheet(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const DashboardStamp('Gerçek veri defteri'),
          const SizedBox(height: 14),
          Text('Bütçe sayfası artık kategorili.', style: textTheme.headlineMedium),
          const SizedBox(height: 10),
          Text(
            'Özet burada kalır; tek seferlik işlem, tekrarlayan kayıt ve fiş tarama aynı İşlemler ekranından yönetilir. Böylece kayıt ekleme akışı tek yerde kalır.',
            style: textTheme.bodyMedium?.copyWith(color: muted),
          ),
        ],
      ),
    );
  }
}

/// Kid header: the kumbara (piggy bank) bubble with this month's totals and badges.
class DashboardKidBubble extends StatelessWidget {
  const DashboardKidBubble({
    super.key,
    required this.incomeKurus,
    required this.expenseKurus,
    required this.badges,
  });

  final int incomeKurus;
  final int expenseKurus;
  final Widget badges;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const DashboardStamp('Kumbaranın özeti'),
          const SizedBox(height: 12),
          Text(
            'Merhaba! Cüzdanın bugün nasıl görünüyor?',
            style: textTheme.headlineSmall,
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _KidFigure(
                  label: 'Bu ay kumbarana giren',
                  kurus: incomeKurus,
                  color: palette.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _KidFigure(
                  label: 'Bu ay kumbarandan çıkan',
                  kurus: expenseKurus,
                  color: palette.accentForeground,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Yeni bir harçlık ya da gider eklemek için alttaki Hareketler sekmesini kullanabilirsin.',
            style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
          ),
          const SizedBox(height: 16),
          badges,
        ],
      ),
    );
  }
}

class _KidFigure extends StatelessWidget {
  const _KidFigure({required this.label, required this.kurus, required this.color});

  final String label;
  final int kurus;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: textTheme.bodySmall),
            const SizedBox(height: 8),
            MoneyText.kurus(
              kurus,
              style: textTheme.headlineSmall?.copyWith(color: color),
              maxLines: 1,
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown when there are no transactions or subscriptions yet (web: EmptyDashboardHero).
class DashboardEmptyHero extends StatelessWidget {
  const DashboardEmptyHero({super.key, required this.isKid});

  final bool isKid;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    if (isKid) {
      return LedgerSheet(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const DashboardStamp('Hoş geldin'),
            const SizedBox(height: 12),
            Text('Kumbara burada başlıyor!', style: textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'İlk harçlığını veya bir alışverişini ekle, kumbaran hemen şekillenmeye başlar.',
              style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.icon(
                  onPressed: () => context.go('/transactions'),
                  icon: const Icon(Icons.add),
                  label: const Text('Hareket ekle'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.go('/chat'),
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: const Text('Koça sor'),
                ),
              ],
            ),
          ],
        ),
      );
    }
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          DashboardStamp('Yeni başlangıç', color: palette.primary),
          const SizedBox(height: 12),
          Text(
            'Cüzdan Koçu seni dinlemeye hazır. Hadi ilk veriyi girelim.',
            style: textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Bir işlem, bir fiş ya da sohbette tek soru — koç o veriden başlayarak senin için harcamayı kategorize eder ve proaktif notlar üretir.',
            style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              FilledButton.icon(
                onPressed: () => context.go('/transactions'),
                icon: const Icon(Icons.add),
                label: const Text('İşlem ekle'),
              ),
              OutlinedButton.icon(
                onPressed: () => context.go('/transactions'),
                icon: const Icon(Icons.receipt_long_outlined),
                label: const Text('Fiş tara'),
              ),
              OutlinedButton.icon(
                onPressed: () => context.go('/chat'),
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Sohbette sor'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Kid lower card: a small nudge towards the coach (web: "Koçun mini önerisi").
class DashboardKidSuggestion extends StatelessWidget {
  const DashboardKidSuggestion({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const DashboardStamp('Koçun mini önerisi'),
          const SizedBox(height: 12),
          Text('Para biriktirmek aslında oyun gibi.', style: textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            'Bir sonraki harçlığında kumbaranın için küçük bir hedef seçmek ister misin? Koç sekmesinden sorabilirsin.',
            style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => context.go('/chat'),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text('Koçla sohbet et'),
                SizedBox(width: 8),
                Icon(Icons.arrow_forward, size: 18),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
