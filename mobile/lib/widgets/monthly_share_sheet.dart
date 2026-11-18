// Monthly summary share button & bottom sheet mirroring `MonthlySummaryShareCard.tsx`.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/models.dart';
import 'ledger_primitives.dart';

class MonthlySummaryShareButton extends StatelessWidget {
  const MonthlySummaryShareButton({super.key, required this.summary});

  final TransactionSummary? summary;

  @override
  Widget build(BuildContext context) {
    if (summary == null) return const SizedBox.shrink();

    return OutlinedButton.icon(
      onPressed: () {
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (BuildContext ctx) =>
              _MonthlySummaryShareSheet(summary: summary!),
        );
      },
      icon: const Icon(Icons.ios_share_rounded, size: 17),
      label: const Text('Aylık özet kartı'),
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
    TransactionCategoryTotal? biggest,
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
    if (biggest != null) {
      lines.add(
        'En yüksek kategori: ${biggest.categoryName} — ${formatKurus(amountToKurus(biggest.amount))}',
      );
    }
    if (topCategories.isNotEmpty) {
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
    final tokens = context.ledger;
    final period = formatMonthYearTR(summary.periodStart);
    final incomeKurus = amountToKurus(summary.income);
    final expenseKurus = amountToKurus(summary.expense);
    final balanceKurus = amountToKurus(summary.balance);
    final topCategories =
        List<TransactionCategoryTotal>.from(summary.categoryTotals)..sort(
          (TransactionCategoryTotal a, TransactionCategoryTotal b) =>
              amountToKurus(b.amount).compareTo(amountToKurus(a.amount)),
        );
    final topThree = topCategories.take(3).toList();
    final biggest = topThree.isNotEmpty ? topThree.first : null;
    final savedRate = incomeKurus > 0
        ? ((balanceKurus / incomeKurus) * 100).round()
        : null;

    final shareText = _buildShareText(
      period,
      incomeKurus,
      expenseKurus,
      balanceKurus,
      savedRate,
      biggest,
      topThree,
    );

    Future<void> copyText() async {
      await Clipboard.setData(ClipboardData(text: shareText));
      if (!context.mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Özet metni panoya kopyalandı.')),
      );
    }

    Future<void> shareSummary() async {
      try {
        await SharePlus.instance.share(
          ShareParams(text: shareText, title: '$period — Cüzdan Koçu'),
        );
      } catch (_) {
        await copyText();
      }
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Aylık özet kartı',
                      style: context.displayStyle(fontSize: 23),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$period için kısa aile bütçesi özeti.',
                      style: TextStyle(
                        fontSize: 13,
                        color: tokens.mutedForeground,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
                tooltip: 'Kapat',
              ),
            ],
          ),
          const SizedBox(height: 14),
          ReceiptTapeCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const StampBadge(
                            label: 'Cüzdan Koçu',
                            icon: Icons.auto_awesome_rounded,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            period,
                            style: context.displayStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            'Aile bütçesi özetin',
                            style: TextStyle(
                              fontSize: 13,
                              color: tokens.mutedForeground,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.account_balance_wallet_rounded,
                      size: 32,
                      color: tokens.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _MetricTile(
                        label: 'GELİR',
                        value: formatKurus(incomeKurus),
                        color: tokens.primary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MetricTile(
                        label: 'GİDER',
                        value: formatKurus(expenseKurus),
                        color: tokens.accentForeground,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MetricTile(
                        label: 'NET',
                        value: formatKurus(balanceKurus),
                        color: balanceKurus >= 0
                            ? tokens.primary
                            : tokens.destructive,
                      ),
                    ),
                  ],
                ),
                if (biggest != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: tokens.accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.workspace_premium_rounded,
                          color: tokens.accentForeground,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'BU AYIN EN YÜKSEK KATEGORİSİ',
                                style: context.eyebrowStyle(),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${biggest.categoryName} — ${formatKurus(amountToKurus(biggest.amount))}',
                                style: context.displayStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (topThree.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  Text('TOP 3 KATEGORİ', style: context.eyebrowStyle()),
                  const SizedBox(height: 6),
                  ...topThree.map((TransactionCategoryTotal item) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              item.categoryName,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            '${formatKurus(amountToKurus(item.amount))} (${formatPlainPercentTR(item.percentage)})',
                            style: TextStyle(
                              fontSize: 13,
                              color: tokens.mutedForeground,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
                if (savedRate != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: tokens.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Tasarruf oranı: %$savedRate',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: tokens.primary,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Gelirinin yaklaşık %${savedRate < 0 ? 0 : savedRate} kadarı bu ay kumbarada kaldı.',
                          style: TextStyle(
                            fontSize: 12,
                            color: tokens.mutedForeground,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Divider(color: tokens.border),
                Text(
                  'CÜZDAN KOÇU · AİLE BÜTÇE DEFTERİ',
                  style: context.eyebrowStyle(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: copyText,
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: const Text('Metni kopyala'),
              ),
              const SizedBox(width: 10),
              FilledButton.icon(
                onPressed: shareSummary,
                icon: const Icon(Icons.share_rounded, size: 16),
                label: const Text('Paylaş'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: tokens.background.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: context.eyebrowStyle()),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: context.displayStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: color,
                tabular: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
