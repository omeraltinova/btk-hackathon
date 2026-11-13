import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/cash_envelope.dart';
import 'package:cuzdan_kocu/core/widgets/money_text.dart';
import 'package:cuzdan_kocu/features/dashboard/application/dashboard_calculations.dart';

/// Monthly figures in cash-envelope cards. Adults get the budget and recurring
/// figures; kids get the three kumbara figures (web: the stats grid in dashboard-client).
class DashboardStatGrid extends StatelessWidget {
  const DashboardStatGrid({
    super.key,
    required this.summary,
    required this.recurring,
    required this.isKid,
  });

  final TransactionSummary summary;

  /// Null while subscriptions are loading or unavailable.
  final DashboardRecurringTotals? recurring;
  final bool isKid;

  @override
  Widget build(BuildContext context) {
    final tiles = isKid ? _kidTiles(context) : _adultTiles(context);
    final rows = <Widget>[];
    for (var index = 0; index < tiles.length; index += 2) {
      final first = tiles[index];
      final hasSecond = index + 1 < tiles.length;
      rows.add(
        hasSecond
            ? IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(child: first),
                    const SizedBox(width: 12),
                    Expanded(child: tiles[index + 1]),
                  ],
                ),
              )
            : first,
      );
      rows.add(const SizedBox(height: 12));
    }
    return Column(mainAxisSize: MainAxisSize.min, children: rows);
  }

  List<Widget> _adultTiles(BuildContext context) {
    final risky = summary.riskyCategory;
    final net = recurring;
    return <Widget>[
      _DashboardStatTile(
        label: 'Bu ay bütçelenen',
        value: MoneyText.api(summary.budgetedMonth, style: _valueStyle(context)),
        detail: 'Zarf limitlerinin toplamı',
      ),
      _DashboardStatTile(
        label: 'Bu ay harcanan',
        value: MoneyText.api(summary.spentMonth, style: _valueStyle(context)),
        detail: 'Toplam aylık gider',
      ),
      _DashboardStatTile(
        label: 'Kalan bütçe',
        value: MoneyText.api(summary.remainingBudget, style: _valueStyle(context)),
        detail: 'Ay sonuna kadar kullanılabilir',
      ),
      _DashboardStatTile(
        label: 'Tekrarlayan net',
        value: Text(
          net == null ? '—' : Money.formatKurus(net.netKurus),
          style: _valueStyle(context),
        ),
        detail: net == null
            ? 'Tekrarlayan kayıtlar bekleniyor'
            : 'Gelir ${Money.formatKurus(net.incomeKurus)} / gider ${Money.formatKurus(net.expenseKurus)}',
      ),
      _DashboardStatTile(
        label: 'Riskli kategori',
        value: Text(summary.riskyCategory?.label ?? 'Riskli zarf yok', style: _valueStyle(context)),
        detail: risky == null
            ? 'Bütçe aşımı görünmüyor'
            : '${Money.formatApi(risky.spent)} / ${Money.formatApi(risky.budget)}',
      ),
    ];
  }

  List<Widget> _kidTiles(BuildContext context) {
    return <Widget>[
      _DashboardStatTile(
        label: 'Bu ay biriktirdiğin',
        value: MoneyText.api(summary.income, style: _valueStyle(context)),
        detail: 'Harçlık ve hediye toplamı',
      ),
      _DashboardStatTile(
        label: 'Bu ay harcadığın',
        value: MoneyText.api(summary.expense, style: _valueStyle(context)),
        detail: 'Alışveriş ve eğlence',
      ),
      _DashboardStatTile(
        label: 'Cüzdanda kalan',
        value: MoneyText.api(summary.balance, style: _valueStyle(context)),
        detail: 'Biriktirebileceğin tutar',
      ),
    ];
  }

  TextStyle? _valueStyle(BuildContext context) {
    return Theme.of(context).textTheme.headlineSmall?.copyWith(
      color: context.palette.foreground,
    );
  }
}

class _DashboardStatTile extends StatelessWidget {
  const _DashboardStatTile({required this.label, required this.value, required this.detail});

  final String label;
  final Widget value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final palette = context.palette;
    return CashEnvelope(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: textTheme.labelMedium?.copyWith(
              color: palette.secondaryForeground.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 10),
          value,
          const SizedBox(height: 6),
          Text(detail, style: textTheme.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
