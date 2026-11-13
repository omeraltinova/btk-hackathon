import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/core/widgets/money_text.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/features/dashboard/application/dashboard_calculations.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_common.dart';

/// Opens the monthly summary card as a sheet with copy and share actions
/// (web: MonthlySummaryShareCard).
class DashboardShareButton extends StatelessWidget {
  const DashboardShareButton({super.key, required this.summary});

  final TransactionSummary summary;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: OutlinedButton.icon(
        onPressed: () => unawaited(
          showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            showDragHandle: true,
            builder: (sheetContext) => _MonthlySummarySheet(summary: summary),
          ),
        ),
        icon: const Icon(Icons.share_outlined, size: 18),
        label: const Text('Aylık özet kartı'),
      ),
    );
  }
}

class _MonthlySummarySheet extends StatelessWidget {
  const _MonthlySummarySheet({required this.summary});

  final TransactionSummary summary;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final period = dashboardPeriodLabel(summary.periodStart);
    final text = dashboardShareText(summary);
    final title = '$period — Cüzdan Koçu';
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Aylık özet kartı', style: textTheme.headlineSmall),
            const SizedBox(height: 6),
            Text(
              '$period için kısa bir özet kartı. Kopyalayıp paylaşabilirsin.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            _SummaryCard(summary: summary, period: period),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: () => unawaited(_copy(context, text)),
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Metni kopyala'),
                ),
                Builder(
                  builder: (buttonContext) => FilledButton.icon(
                    onPressed: () => unawaited(_share(buttonContext, title, text)),
                    icon: const Icon(Icons.share, size: 18),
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

Future<void> _copy(BuildContext context, String text) async {
  try {
    await Clipboard.setData(ClipboardData(text: text));
  } on PlatformException catch (_) {
    if (!context.mounted) return;
    showAppMessage(context, 'Metin kopyalanamadı, tekrar dener misin?', isError: true);
    return;
  }
  if (!context.mounted) return;
  showAppMessage(context, 'Özet metni panoya kopyalandı.');
}

/// Share sheet first; if sharing is unavailable the text is copied instead (web fallback).
Future<void> _share(BuildContext context, String title, String text) async {
  final origin = _anchorOf(context);
  try {
    await SharePlus.instance.share(
      ShareParams(text: text, title: title, subject: title, sharePositionOrigin: origin),
    );
  } on Exception catch (_) {
    if (!context.mounted) return;
    await _copy(context, text);
  }
}

/// iPad and macOS need the share popover anchored to the tapped control.
Rect? _anchorOf(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary, required this.period});

  final TransactionSummary summary;
  final String period;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final income = Money.fromApi(summary.income);
    final expense = Money.fromApi(summary.expense);
    final balance = Money.fromApi(summary.balance);
    final top = dashboardTopCategories(summary.categoryTotals);
    final biggest = top.isEmpty ? null : top.first;
    final savedRate = income > 0 ? (balance * 100 / income + 0.5).floor() : null;

    return ReceiptTape(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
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
                    DashboardStamp('Cüzdan Koçu', color: palette.primary),
                    const SizedBox(height: 10),
                    Text(period, style: textTheme.headlineMedium),
                    Text('Aile bütçesi özetin', style: textTheme.bodySmall),
                  ],
                ),
              ),
              Icon(Icons.account_balance_wallet_outlined, size: 28, color: palette.primary),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: _FigureTile(
                  label: 'Gelir',
                  kurus: income,
                  color: palette.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _FigureTile(
                  label: 'Gider',
                  kurus: expense,
                  color: palette.accentForeground,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _FigureTile(
                  label: 'Net',
                  kurus: balance,
                  color: balance >= 0 ? palette.primary : palette.destructive,
                ),
              ),
            ],
          ),
          if (biggest != null) ...<Widget>[
            const SizedBox(height: 14),
            DecoratedBox(
              decoration: BoxDecoration(
                color: palette.accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const DashboardEyebrow('Bu ayın en yüksek kategorisi'),
                    const SizedBox(height: 4),
                    Text(
                      '${biggest.categoryName} — ${Money.formatApi(biggest.amount)}',
                      style: textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (top.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            const DashboardEyebrow('Top 3 kategori'),
            const SizedBox(height: 6),
            for (final item in top)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        item.categoryName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${Money.formatApi(item.amount)} (${dashboardPlainPercent(item.percentage)})',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
          ],
          if (savedRate != null) ...<Widget>[
            const SizedBox(height: 14),
            DecoratedBox(
              decoration: BoxDecoration(
                color: palette.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Tasarruf oranı: %$savedRate', style: textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      "Gelirinin yaklaşık ${math.max(0, savedRate)}%'si bu ay kumbarada kaldı.",
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            upperTr('cüzdan koçu · aile bütçe defteri'),
            style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
          ),
        ],
      ),
    );
  }
}

class _FigureTile extends StatelessWidget {
  const _FigureTile({required this.label, required this.kurus, required this.color});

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
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              upperTr(label),
              style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
            ),
            const SizedBox(height: 6),
            MoneyText.kurus(kurus, style: textTheme.titleMedium?.copyWith(color: color), maxLines: 1),
          ],
        ),
      ),
    );
  }
}
