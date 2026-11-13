import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/core/widgets/money_text.dart';
import 'package:cuzdan_kocu/features/dashboard/application/dashboard_calculations.dart';
import 'package:cuzdan_kocu/features/dashboard/presentation/dashboard_common.dart';

/// Compact budget envelope summary (web: BudgetEnvelopeBoard). Most urgent first;
/// rows open that envelope in Hedefler, and a link opens the full list.
class DashboardEnvelopeBoard extends StatelessWidget {
  const DashboardEnvelopeBoard({super.key, required this.summary});

  final TransactionSummary summary;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final funded = dashboardOrderedEnvelopes(summary.envelopes);
    final savings = _savingsEnvelope(funded);
    final preview = funded.take(dashboardEnvelopePreviewLimit).toList(growable: false);
    final hidden = math.max(funded.length - preview.length, 0);

    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const DashboardEyebrow('Zarf özeti'),
          const SizedBox(height: 6),
          Text('Aylık sınırlar kısa görünümde', style: textTheme.headlineSmall),
          if (savings != null) ...<Widget>[
            const SizedBox(height: 10),
            DashboardPill(
              label: 'Birikim hedefi ${Money.formatApi(savings.budget)}',
              icon: Icons.savings_outlined,
              background: palette.primary.withValues(alpha: 0.1),
              foreground: palette.primary,
              border: palette.primary.withValues(alpha: 0.4),
            ),
          ],
          const SizedBox(height: 16),
          if (preview.isEmpty)
            DecoratedBox(
              decoration: BoxDecoration(
                color: palette.background.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(palette.radius),
                border: Border.all(color: palette.border.withValues(alpha: 0.7)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  'Zarf verisi oluşunca burada kısa bir liste görünür.',
                  style: textTheme.bodyMedium,
                ),
              ),
            )
          else
            for (final envelope in preview) ...<Widget>[
              _EnvelopeRow(envelope: envelope),
              const SizedBox(height: 10),
            ],
          if (funded.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            OutlinedButton(
              onPressed: () => context.go('/goals?sekme=zarflar'),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Text('Tüm zarfları göster'),
                  if (hidden > 0) Text(' (+$hidden)'),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward, size: 18),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

TransactionBudgetEnvelope? _savingsEnvelope(List<TransactionBudgetEnvelope> envelopes) {
  for (final envelope in envelopes) {
    if (envelope.isSavingsGoal) return envelope;
  }
  return null;
}

class _EnvelopeRow extends StatelessWidget {
  const _EnvelopeRow({required this.envelope});

  final TransactionBudgetEnvelope envelope;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final budget = Money.fromApi(envelope.budget);
    final spent = Money.fromApi(envelope.spent);
    final remaining = Money.fromApi(envelope.remaining);
    final safeDaily = Money.fromApi(envelope.safeDailyAmount);
    final progress = budget > 0 ? spent / budget : 0.0;
    final barColor = envelope.isSavingsGoal
        ? palette.primary
        : switch (envelope.status) {
            'over' => palette.destructive,
            'watch' => palette.accent,
            _ => palette.mutedForeground.withValues(alpha: 0.45),
          };

    return Material(
      color: palette.background.withValues(alpha: 0.7),
      borderRadius: BorderRadius.circular(palette.radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(palette.radius),
        onTap: () => context.go('/goals?zarf=${Uri.encodeQueryComponent(envelope.slug)}'),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(palette.radius),
            border: Border.all(color: palette.border.withValues(alpha: 0.7)),
          ),
          padding: const EdgeInsets.all(14),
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
                        Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                envelope.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleMedium,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _statusPill(envelope, palette),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          dashboardUsedPercentLabel(envelope.usedPercent),
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Text(
                        'Kalan',
                        style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                      ),
                      MoneyText.kurus(
                        remaining,
                        maxLines: 1,
                        style: textTheme.titleMedium?.copyWith(
                          color: remaining < 0 ? palette.destructive : palette.foreground,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DashboardTrack(fraction: progress, color: barColor),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: <Widget>[
                  Text('Bütçe ${Money.formatKurus(budget)}', style: textTheme.labelSmall),
                  Text('Harcanan ${Money.formatKurus(spent)}', style: textTheme.labelSmall),
                  Text(
                    '${envelope.isSavingsGoal ? 'Günlük hedef' : 'Güvenli günlük'} ${Money.formatKurus(safeDaily)}',
                    style: textTheme.labelSmall,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusPill(TransactionBudgetEnvelope envelope, AppPalette palette) {
    if (envelope.isSavingsGoal) {
      return DashboardPill(
        label: 'Birikim',
        background: palette.primary.withValues(alpha: 0.1),
        foreground: palette.primary,
        border: palette.primary.withValues(alpha: 0.4),
      );
    }
    return switch (envelope.status) {
      'over' => DashboardPill(
        label: 'Aşıldı',
        background: palette.destructive,
        foreground: palette.destructiveForeground,
      ),
      'watch' => DashboardPill(
        label: 'Dikkat',
        background: palette.accent,
        foreground: palette.accentForeground,
      ),
      _ => DashboardPill(
        label: 'Rahat',
        background: palette.muted,
        foreground: palette.foreground,
        border: palette.border,
      ),
    };
  }
}
