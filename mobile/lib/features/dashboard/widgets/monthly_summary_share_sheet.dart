import 'dart:math' as math;

import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/widgets/app_toast.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/models/finance_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

/// Shareable Monthly Summary Receipt Card matching `MonthlySummaryShareCard.tsx`.
class MonthlySummaryShareButton extends StatelessWidget {
  const MonthlySummaryShareButton({super.key, required this.summary});

  final TransactionSummary? summary;

  @override
  Widget build(BuildContext context) {
    if (summary == null) return const SizedBox.shrink();
    final c = context.colors;

    return Align(
      alignment: Alignment.centerRight,
      child: FilledButton.tonalIcon(
        style: FilledButton.styleFrom(
          backgroundColor: c.secondary,
          foregroundColor: c.secondaryForeground,
        ),
        onPressed: () {
          showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            backgroundColor: Colors.transparent,
            builder: (_) => _MonthlySummaryShareSheet(summary: summary!),
          );
        },
        icon: const Icon(LucideIcons.share2, size: 16),
        label: const Text('Aylık özet kartı'),
      ),
    );
  }
}

class _MonthlySummaryShareSheet extends StatelessWidget {
  const _MonthlySummaryShareSheet({required this.summary});

  final TransactionSummary summary;

  String _buildShareText(
    String period,
    int incomeKurus,
    int expenseKurus,
    int balanceKurus,
    int? savedRate,
    List<TransactionCategoryTotal> topCategories,
  ) {
    final lines = <String>[
      '$period — Cüzdan Koçu özeti',
      'Gelir: ${formatKurus(incomeKurus)}',
      'Gider: ${formatKurus(expenseKurus)}',
      'Net: ${formatKurus(balanceKurus)}',
    ];
    if (savedRate != null) {
      lines.add('Tasarruf oranı: %$savedRate');
    }
    if (topCategories.isNotEmpty) {
      final biggest = topCategories.first;
      lines.add(
        'En yüksek kategori: ${biggest.categoryName} — ${formatKurus(amountToKurus(biggest.amount))}',
      );
      lines.add('Top kategoriler:');
      for (final item in topCategories) {
        lines.add(
          '• ${item.categoryName}: ${formatKurus(amountToKurus(item.amount))} (${formatPlainPercentTR(item.percentage)})',
        );
      }
    }
    return lines.join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final period = formatMonthYearTR(summary.periodStart);
    final incomeKurus = amountToKurus(summary.income);
    final expenseKurus = amountToKurus(summary.expense);
    final balanceKurus = amountToKurus(summary.balance);
    final topCategories =
        List<TransactionCategoryTotal>.from(summary.categoryTotals)..sort(
          (a, b) => amountToKurus(b.amount).compareTo(amountToKurus(a.amount)),
        );
    final top3 = topCategories.take(3).toList();
    final biggest = top3.isNotEmpty ? top3.first : null;
    final savedRate = incomeKurus > 0
        ? ((balanceKurus / incomeKurus) * 100).round()
        : null;

    final shareText = _buildShareText(
      period,
      incomeKurus,
      expenseKurus,
      balanceKurus,
      savedRate,
      top3,
    );

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: c.border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Aylık özet kartı',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(LucideIcons.x, size: 20),
                ),
              ],
            ),
            Text(
              '$period için kısa bir özet kartı. Kopyalayıp paylaşabilirsin.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            ReceiptTapeCard(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const StampLabel(
                              text: 'Cüzdan Koçu',
                              icon: LucideIcons.sparkles,
                              rotate: false,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              period,
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            Text(
                              'Aile bütçesi özetin',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Icon(LucideIcons.wallet, size: 28, color: c.primary),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _MiniStat(
                          label: 'GELİR',
                          value: formatKurus(incomeKurus),
                          valueColor: c.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MiniStat(
                          label: 'GİDER',
                          value: formatKurus(expenseKurus),
                          valueColor: c.foreground,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MiniStat(
                          label: 'NET',
                          value: formatKurus(balanceKurus),
                          valueColor: balanceKurus >= 0
                              ? c.primary
                              : c.destructive,
                        ),
                      ),
                    ],
                  ),
                  if (biggest != null) ...<Widget>[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.accent.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            LucideIcons.crown,
                            size: 18,
                            color: c.foreground,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'BU AYIN EN YÜKSEK KATEGORİSİ',
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(fontSize: 10),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${biggest.categoryName} — ${formatKurus(amountToKurus(biggest.amount))}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (top3.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 14),
                    Text(
                      'TOP 3 KATEGORİ',
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(fontSize: 10.5),
                    ),
                    const SizedBox(height: 8),
                    for (final item in top3)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                item.categoryName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ),
                            MoneyText(
                              '${formatKurus(amountToKurus(item.amount))} (${formatPlainPercentTR(item.percentage)})',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                  ],
                  if (savedRate != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.primary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Tasarruf oranı: %$savedRate',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(color: c.primary),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            "Gelirinin yaklaşık ${math.max(0, savedRate)}%'si bu ay kumbarada kaldı.",
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Divider(color: c.border),
                  Text(
                    'CÜZDAN KOÇU · AİLE BÜTÇE DEFTERİ',
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(fontSize: 10),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: shareText));
                      if (context.mounted) {
                        showAppToast(context, 'Özet metni panoya kopyalandı.');
                      }
                    },
                    icon: const Icon(LucideIcons.copy, size: 16),
                    label: const Text('Metni kopyala'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () async {
                      try {
                        await SharePlus.instance.share(
                          ShareParams(
                            text: shareText,
                            subject: '$period — Cüzdan Koçu',
                          ),
                        );
                      } catch (_) {
                        await Clipboard.setData(ClipboardData(text: shareText));
                        if (context.mounted) {
                          showAppToast(
                            context,
                            'Özet metni panoya kopyalandı.',
                          );
                        }
                      }
                    },
                    icon: const Icon(LucideIcons.share2, size: 16),
                    label: const Text('Paylaş'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.background.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(fontSize: 9.5),
          ),
          const SizedBox(height: 4),
          MoneyText(
            value,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(color: valueColor, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }
}
