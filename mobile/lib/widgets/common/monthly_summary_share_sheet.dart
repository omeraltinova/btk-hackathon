import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/format/datetime_tr.dart';
import '../../core/format/money.dart';
import '../../core/models/models.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';

/// Shareable monthly financial summary receipt card + preview sheet.
/// Mirrors `frontend/components/MonthlySummaryShareCard.tsx`.
class MonthlySummaryShareCard extends StatelessWidget {
  const MonthlySummaryShareCard({
    super.key,
    required this.summary,
  });

  final TransactionSummary? summary;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    if (s == null) return const SizedBox.shrink();

    final period = formatMonthYearFromStringTR(s.periodStart);
    final palette = context.ledger;

    return LedgerSheet(
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: palette.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.share_rounded, color: palette.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow('Paylaşılabilir özet'),
                const SizedBox(height: 3),
                Text('$period özet kartı', style: context.displayStyle(size: 18)),
                const SizedBox(height: 2),
                Text(
                  'Ailenle veya kendine aylık defter özetini metin olarak paylaş.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonal(
            onPressed: () => _openShareSheet(context, s, period),
            child: const Text('Kartı aç'),
          ),
        ],
      ),
    );
  }

  void _openShareSheet(BuildContext context, TransactionSummary summary, String period) {
    final incomeKurus = amountToKurus(summary.income);
    final expenseKurus = amountToKurus(summary.expense);
    final balanceKurus = amountToKurus(summary.balance);
    final savedRate = incomeKurus > 0 ? ((balanceKurus / incomeKurus) * 100).round() : null;
    final topCategories = List<TransactionCategoryTotal>.from(summary.categoryTotals)
      ..sort((a, b) => amountToKurus(b.amount).compareTo(amountToKurus(a.amount)));
    final top3 = topCategories.take(3).toList();
    final biggest = top3.isNotEmpty ? top3.first : null;

    final shareLines = <String>[
      '$period — Cüzdan Koçu özeti',
      'Gelir: ${formatKurus(incomeKurus)}',
      'Gider: ${formatKurus(expenseKurus)}',
      'Net: ${formatKurus(balanceKurus)}',
      if (savedRate != null) 'Tasarruf oranı: %$savedRate',
      if (biggest != null)
        'En yüksek kategori: ${biggest.categoryName} — ${formatKurus(amountToKurus(biggest.amount))}',
      if (top3.isNotEmpty) 'Top kategoriler:',
      for (final item in top3)
        '• ${item.categoryName}: ${formatKurus(amountToKurus(item.amount))} (${formatPercentTR(item.percentage)})',
    ];
    final shareText = shareLines.join('\n');

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: context.ledger.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) {
        final palette = context.ledger;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Eyebrow('Aylık defter kartı'),
                const SizedBox(height: 4),
                Text('$period özeti', style: context.displayStyle(size: 22)),
                const SizedBox(height: 14),
                ReceiptTape(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.account_balance_wallet_rounded, size: 18, color: palette.primary),
                          const SizedBox(width: 8),
                          Text('Cüzdan Koçu · $period', style: context.displayStyle(size: 16)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _SummaryReceiptRow(label: 'Gelir', value: formatKurus(incomeKurus)),
                      _SummaryReceiptRow(label: 'Gider', value: formatKurus(expenseKurus)),
                      _SummaryReceiptRow(
                        label: 'Net kalan',
                        value: formatKurus(balanceKurus),
                        highlight: balanceKurus >= 0 ? palette.primary : palette.destructive,
                      ),
                      if (savedRate != null)
                        _SummaryReceiptRow(label: 'Tasarruf oranı', value: '%$savedRate'),
                      if (top3.isNotEmpty) ...[
                        const Divider(height: 20),
                        Text(
                          'EN BÜYÜK KATEGORİLER',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            letterSpacing: 1.2,
                            color: palette.mutedForeground,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final item in top3)
                          _SummaryReceiptRow(
                            label: '${item.categoryName} (${formatPercentTR(item.percentage)})',
                            value: formatKurus(amountToKurus(item.amount)),
                          ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: shareText));
                          if (sheetCtx.mounted) {
                            ScaffoldMessenger.of(sheetCtx).showSnackBar(
                              const SnackBar(content: Text('Özet metni panoya kopyalandı.')),
                            );
                          }
                        },
                        icon: const Icon(Icons.copy_rounded, size: 17),
                        label: const Text('Metni kopyala'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () async {
                          await SharePlus.instance.share(
                            ShareParams(text: shareText, subject: '$period — Cüzdan Koçu'),
                          );
                        },
                        icon: const Icon(Icons.share_rounded, size: 17),
                        label: const Text('Paylaş'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SummaryReceiptRow extends StatelessWidget {
  const _SummaryReceiptRow({
    required this.label,
    required this.value,
    this.highlight,
  });

  final String label;
  final String value;
  final Color? highlight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
          ),
          Text(
            value,
            style: context.displayStyle(size: 16, color: highlight).copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
