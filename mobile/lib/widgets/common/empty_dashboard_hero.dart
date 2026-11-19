import 'package:flutter/material.dart';

import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';

/// Onboarding card displayed on the dashboard when a user has no transactions yet.
/// Mirrors `frontend/components/EmptyDashboardHero.tsx`.
class EmptyDashboardHero extends StatelessWidget {
  const EmptyDashboardHero({
    super.key,
    required this.onScanReceipt,
    required this.onAddTransaction,
    required this.onOpenChat,
    this.isKid = false,
  });

  final VoidCallback onScanReceipt;
  final VoidCallback onAddTransaction;
  final VoidCallback onOpenChat;
  final bool isKid;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;

    return LedgerSheet(
      accentShadow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(isKid ? 'Kumbaran hazır' : 'Defterin açık'),
          const SizedBox(height: 6),
          Text(
            isKid
                ? 'İlk harçlık veya harcamanı kaydet!'
                : 'İlk kaydını ekle — Cüzdan Koçu canlansın.',
            style: context.displayStyle(size: 22),
          ),
          const SizedBox(height: 8),
          Text(
            isKid
                ? 'İstersen hızlıca bir işlem ekle ya da koça kumbaranla ilgili ilk sorunu sor.'
                : 'Bir fiş fotoğrafı yükle, hızlı bir işlem ekle ya da doğrudan Koç ile konuş. İlk hareketinden sonra grafikler, zarflar ve uyarılar kendiliğinden dolar.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: onScanReceipt,
                icon: const Icon(Icons.photo_camera_outlined, size: 17),
                label: const Text('Fiş tara'),
              ),
              FilledButton.tonalIcon(
                onPressed: onAddTransaction,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('İşlem ekle'),
              ),
              OutlinedButton.icon(
                onPressed: onOpenChat,
                icon: const Icon(Icons.forum_outlined, size: 17),
                label: const Text('Koçla konuş'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
