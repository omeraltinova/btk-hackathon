import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/features/income_expense/application/income_expense_type.dart';
import 'package:cuzdan_kocu/features/income_expense/application/income_expense_view.dart';
import 'package:cuzdan_kocu/features/income_expense/presentation/income_expense_charts.dart';
import 'package:cuzdan_kocu/features/income_expense/presentation/income_expense_widgets.dart';

/// Category share of the range. Tap a slice or a legend row to read its details;
/// tap empty space to clear.
class IncomeExpenseCategoryPie extends StatefulWidget {
  const IncomeExpenseCategoryPie({
    super.key,
    required this.view,
    required this.type,
    required this.rangeSummary,
  });

  final IncomeExpenseView view;
  final IncomeExpenseType type;
  final String rangeSummary;

  @override
  State<IncomeExpenseCategoryPie> createState() => _IncomeExpenseCategoryPieState();
}

class _IncomeExpenseCategoryPieState extends State<IncomeExpenseCategoryPie> {
  int _selectedIndex = -1;

  void _selectSlice(int index) {
    if (index == _selectedIndex) return;
    setState(() => _selectedIndex = index);
  }

  void _toggleRow(int index) {
    setState(() => _selectedIndex = _selectedIndex == index ? -1 : index);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final shares = widget.view.categoryShares;
    final selectedIndex = _selectedIndex < shares.length ? _selectedIndex : -1;
    final isIncome = widget.type == IncomeExpenseType.income;
    return ReceiptTape(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          IncomeExpenseSectionHead(
            eyebrow: 'Seçili aralık',
            title: 'Kategori dağılımı',
            subtitle: widget.rangeSummary,
            trailing: Icon(Icons.receipt_long, color: palette.primary),
          ),
          const SizedBox(height: 16),
          if (shares.isEmpty)
            IncomeExpenseEmptyNote(
              title: 'Dağılım için kayıt yok',
              message:
                  'Seçili tarihlerde ${isIncome ? 'gelir' : 'gider'} yok. Aralığı değiştirdiğinde grafik de birlikte güncellenir.',
            )
          else ...<Widget>[
            SizedBox(
              height: 220,
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  CategoryPieChart(
                    shares: shares,
                    selectedIndex: selectedIndex,
                    onSelected: _selectSlice,
                  ),
                  IgnorePointer(
                    child: _PieCenter(
                      share: selectedIndex < 0 ? null : shares[selectedIndex],
                      color: selectedIndex < 0 ? null : chartColorFor(palette, selectedIndex),
                      totalKurus: widget.view.rangeTotalKurus,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            for (var index = 0; index < shares.length; index++)
              _LegendRow(
                share: shares[index],
                color: chartColorFor(palette, index),
                isSelected: index == selectedIndex,
                onTap: () => _toggleRow(index),
              ),
          ],
        ],
      ),
    );
  }
}

class _PieCenter extends StatelessWidget {
  const _PieCenter({required this.share, required this.color, required this.totalKurus});

  final CategoryShare? share;
  final Color? color;
  final int totalKurus;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final current = share;
    return SizedBox(
      width: 112,
      child: current == null
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'Toplam',
                  style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(Money.formatKurus(totalKurus), style: textTheme.titleMedium),
                ),
              ],
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(height: 6),
                Text(
                  current.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelLarge,
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(Money.formatKurus(current.kurus), style: textTheme.titleMedium),
                ),
                Text(
                  'Dağılım payı %${current.percent}',
                  style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                ),
              ],
            ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.share,
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  final CategoryShare share;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: isSelected
            ? palette.primary.withValues(alpha: 0.1)
            : palette.background.withValues(alpha: 0.7),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(palette.radius),
          side: BorderSide(color: isSelected ? palette.primary : Colors.transparent),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: <Widget>[
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    share.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${Money.formatKurus(share.kurus)} / %${share.percent}',
                  style: textTheme.labelLarge,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
