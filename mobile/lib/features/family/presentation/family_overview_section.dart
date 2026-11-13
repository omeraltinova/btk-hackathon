import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/models/family_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/cash_envelope.dart';
import 'package:cuzdan_kocu/core/widgets/money_text.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/core/widgets/section_header.dart';
import 'package:cuzdan_kocu/core/widgets/stamp_label.dart';
import 'package:cuzdan_kocu/features/family/application/family_calculations.dart';
import 'package:cuzdan_kocu/features/family/presentation/family_charts.dart';
import 'package:cuzdan_kocu/features/family/presentation/family_format.dart';

/// Parent finance summary: family totals, highlights and one card per member. The
/// "Kişi detayını aç" toggle adds the deeper figures and charts. The summary cards stay.
class FamilyOverviewSection extends StatefulWidget {
  const FamilyOverviewSection({super.key, required this.overview});

  final FamilyOverview overview;

  @override
  State<FamilyOverviewSection> createState() => _FamilyOverviewSectionState();
}

class _FamilyOverviewSectionState extends State<FamilyOverviewSection> {
  bool _showDetails = false;

  @override
  Widget build(BuildContext context) {
    final members = widget.overview.members;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Header(
          showDetails: _showDetails,
          onToggle: () => setState(() => _showDetails = !_showDetails),
        ),
        const SizedBox(height: 16),
        _MetricGrid(overview: widget.overview),
        const SizedBox(height: 16),
        for (final highlight in buildHighlights(members)) ...<Widget>[
          _HighlightCard(highlight: highlight),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 4),
        for (final member in members) ...<Widget>[
          _MemberFinanceCard(member: member, showDetails: _showDetails),
          const SizedBox(height: 12),
        ],
        if (_showDetails) ...<Widget>[const SizedBox(height: 8), _DetailCharts(members: members)],
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.showDetails, required this.onToggle});

  final bool showDetails;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SectionHeader(eyebrow: upperTr('Aile finans özeti'), title: 'Ebeveyn görünümü'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            OutlinedButton(
              onPressed: onToggle,
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
              child: Text(showDetails ? 'Kişi detayını gizle' : 'Kişi detayını aç'),
            ),
            StampLabel(upperTr('Yalnızca ebeveyn'), color: palette.mutedForeground),
          ],
        ),
      ],
    );
  }
}

class _Metric {
  const _Metric({required this.label, required this.value, required this.detail});

  final String label;
  final String value;
  final String detail;
}

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.overview});

  final FamilyOverview overview;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _metricPair(
          _Metric(
            label: 'Aile geliri',
            value: overview.totalIncome,
            detail: 'Bu ay görünen toplam gelir',
          ),
          _Metric(
            label: 'Aile gideri',
            value: overview.totalExpense,
            detail: 'Bu ay görünen toplam gider',
          ),
        ),
        const SizedBox(height: 12),
        _metricPair(
          _Metric(
            label: 'Net aile durumu',
            value: overview.totalBalance,
            detail: 'Gelir eksi gider',
          ),
          _Metric(
            label: 'Aylık tekrar',
            value: overview.totalRecurringMonthly,
            detail: 'Aktif abonelik ve faturalar',
          ),
        ),
      ],
    );
  }
}

Widget _metricPair(_Metric first, _Metric second) => IntrinsicHeight(
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Expanded(child: _MetricCard(metric: first)),
      const SizedBox(width: 12),
      Expanded(child: _MetricCard(metric: second)),
    ],
  ),
);

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.metric});

  final _Metric metric;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return CashEnvelope(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            metric.label,
            style: textTheme.labelLarge?.copyWith(
              color: palette.secondaryForeground.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: MoneyText.api(metric.value, style: textTheme.headlineSmall),
          ),
          const SizedBox(height: 8),
          Text(metric.detail, style: textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _HighlightCard extends StatelessWidget {
  const _HighlightCard({required this.highlight});

  final FamilyHighlight highlight;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return ReceiptTape(
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: palette.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(Icons.emoji_events_outlined, size: 20, color: palette.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  upperTr(highlight.label),
                  style: textTheme.labelSmall?.copyWith(
                    color: palette.mutedForeground,
                    letterSpacing: 1.6,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  highlight.name,
                  style: textTheme.titleLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  highlight.detail,
                  style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MemberFinanceCard extends StatelessWidget {
  const _MemberFinanceCard({required this.member, required this.showDetails});

  final FamilyMemberFinance member;
  final bool showDetails;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final isParent = member.role == 'parent';
    return ReceiptTape(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    StampLabel(upperTr(isParent ? 'Ebeveyn' : 'Çocuk')),
                    const SizedBox(height: 10),
                    Text(
                      member.name,
                      style: textTheme.titleLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(overviewSubtitle(member), style: textTheme.bodyMedium),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    upperTr('Net'),
                    style: textTheme.labelSmall?.copyWith(
                      color: palette.mutedForeground,
                      letterSpacing: 1.6,
                    ),
                  ),
                  const SizedBox(height: 4),
                  MoneyText.api(member.balance, style: textTheme.titleMedium),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Expanded(
                child: _Figure(
                  label: 'Gelir',
                  child: MoneyText.api(member.income, style: textTheme.titleMedium),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Figure(
                  label: 'Gider',
                  child: MoneyText.api(member.expense, style: textTheme.titleMedium),
                ),
              ),
            ],
          ),
          if (showDetails) ...<Widget>[
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: _Figure(
                    label: 'Gider payı',
                    child: Text(
                      formatExpenseShare(member.expenseSharePercent),
                      style: textTheme.titleMedium,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Figure(
                    label: 'Fiş işlemi',
                    child: Text('${member.receiptTransactionCount}', style: textTheme.titleMedium),
                  ),
                ),
              ],
            ),
            Divider(height: 28, color: palette.border),
            Row(
              children: <Widget>[
                Expanded(
                  child: _Figure(
                    label: 'Aylık tekrar',
                    child: MoneyText.api(member.recurringMonthly, style: textTheme.titleMedium),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Figure(
                    label: 'Aktif tekrar',
                    child: Text('${member.recurringCount}', style: textTheme.titleMedium),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _LastMovement(text: latestTransactionText(member)),
          ],
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(color: palette.mutedForeground),
        ),
        const SizedBox(height: 4),
        child,
      ],
    );
  }
}

class _LastMovement extends StatelessWidget {
  const _LastMovement({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(palette.radius),
        border: Border.all(color: palette.border.withValues(alpha: 0.65)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Son hareket',
              style: textTheme.labelMedium?.copyWith(color: palette.mutedForeground),
            ),
            const SizedBox(height: 2),
            Text(text, style: textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

class _DetailCharts extends StatelessWidget {
  const _DetailCharts({required this.members});

  final List<FamilyMemberFinance> members;

  @override
  Widget build(BuildContext context) {
    final bars = buildBarPoints(members);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FamilyBarComparisonCard(points: bars),
        const SizedBox(height: 16),
        FamilyExpensePieCard(slices: buildExpenseSlices(bars)),
        const SizedBox(height: 16),
        FamilyCategoryBreakdownCard(members: members),
      ],
    );
  }
}
