import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/format/money.dart';
import '../../core/models/models.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';

/// Grouped horizontal bar chart comparing income vs expense per family member.
/// Mirrors `FamilyBarComparison` in `frontend/components/FamilyClient.tsx`.
class FamilyBarComparison extends StatelessWidget {
  const FamilyBarComparison({
    super.key,
    required this.members,
  });

  final List<FamilyMemberFinance> members;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    if (members.isEmpty) return const SizedBox.shrink();

    final maxAmount = members.fold<int>(
      1,
      (m, member) => math.max(
        m,
        math.max(amountToKurus(member.income), amountToKurus(member.expense)),
      ),
    );

    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Üye karşılaştırması'),
          const SizedBox(height: 6),
          Text('Gelir ve gider dengesi', style: context.displayStyle(size: 20)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            children: [
              _BarLegendChip(color: palette.primary, label: 'Gelir'),
              _BarLegendChip(color: palette.accent, label: 'Gider'),
            ],
          ),
          const SizedBox(height: 14),
          for (final member in members) ...[
            Builder(
              builder: (context) {
                final incomeKurus = amountToKurus(member.income);
                final expenseKurus = amountToKurus(member.expense);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              member.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          Text(
                            member.role == 'parent' ? 'Ebeveyn' : 'Çocuk',
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      _SingleCompareBar(
                        label: 'Gelir',
                        amountLabel: formatKurus(incomeKurus),
                        fraction: (incomeKurus / maxAmount).clamp(0.0, 1.0),
                        color: palette.primary,
                      ),
                      const SizedBox(height: 5),
                      _SingleCompareBar(
                        label: 'Gider',
                        amountLabel: formatKurus(expenseKurus),
                        fraction: (expenseKurus / maxAmount).clamp(0.0, 1.0),
                        color: palette.accent,
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// Donut chart showing each family member's share of total household expenses.
/// Mirrors `FamilyExpensePie` in `frontend/components/FamilyClient.tsx`.
class FamilyExpensePie extends StatefulWidget {
  const FamilyExpensePie({
    super.key,
    required this.members,
  });

  final List<FamilyMemberFinance> members;

  @override
  State<FamilyExpensePie> createState() => _FamilyExpensePieState();
}

class _FamilyExpensePieState extends State<FamilyExpensePie> {
  int? _selectedIndex;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    final spenders = widget.members.where((m) => amountToKurus(m.expense) > 0).toList();
    final totalKurus = spenders.fold<int>(0, (s, m) => s + amountToKurus(m.expense));

    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Aile gider payı'),
          const SizedBox(height: 6),
          Text('Harcama dağılımı', style: context.displayStyle(size: 20)),
          const SizedBox(height: 14),
          if (spenders.isEmpty)
            Text(
              'Henüz gider kaydı olmadığı için aile pay grafiği boş.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
            )
          else ...[
            Center(
              child: SizedBox(
                width: 190,
                height: 190,
                child: CustomPaint(
                  painter: _FamilyPiePainter(
                    spenders: spenders,
                    colors: List<Color>.generate(spenders.length, (i) => palette.chartColorAt(i)),
                    selectedIndex: _selectedIndex,
                    gapColor: palette.card,
                  ),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Builder(
                        builder: (context) {
                          final selected = _selectedIndex != null && _selectedIndex! < spenders.length
                              ? spenders[_selectedIndex!]
                              : null;
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                selected?.name ?? 'Toplam aile gideri',
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                              ),
                              const SizedBox(height: 4),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  formatKurus(selected != null ? amountToKurus(selected.expense) : totalKurus),
                                  style: context.displayStyle(size: 16).copyWith(
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < spenders.length; i++)
              InkWell(
                onTap: () => setState(() => _selectedIndex = _selectedIndex == i ? null : i),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(color: palette.chartColorAt(i), shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          spenders[i].name,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text(
                        formatKurus(amountToKurus(spenders[i].expense)),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        formatPercentTR(spenders[i].expenseSharePercent),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _BarLegendChip extends StatelessWidget {
  const _BarLegendChip({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class _SingleCompareBar extends StatelessWidget {
  const _SingleCompareBar({
    required this.label,
    required this.amountLabel,
    required this.fraction,
    required this.color,
  });

  final String label;
  final String amountLabel;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    return Row(
      children: [
        SizedBox(
          width: 42,
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
          ),
        ),
        Expanded(
          child: Container(
            height: 9,
            decoration: BoxDecoration(
              color: palette.muted.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(999),
            ),
            clipBehavior: Clip.antiAlias,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: fraction,
                child: Container(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          amountLabel,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _FamilyPiePainter extends CustomPainter {
  const _FamilyPiePainter({
    required this.spenders,
    required this.colors,
    required this.selectedIndex,
    required this.gapColor,
  });

  final List<FamilyMemberFinance> spenders;
  final List<Color> colors;
  final int? selectedIndex;
  final Color gapColor;

  @override
  void paint(Canvas canvas, Size size) {
    final total = spenders.fold<double>(0, (s, m) => s + amountToKurus(m.expense));
    if (total <= 0) return;

    final center = Offset(size.width / 2, size.height / 2);
    final stroke = size.width * 0.16;
    final radius = size.width * 0.36;

    var start = -math.pi / 2;
    for (var i = 0; i < spenders.length; i++) {
      final sweep = (amountToKurus(spenders[i].expense) / total) * math.pi * 2;
      final isSelected = selectedIndex == i;
      final paint = Paint()
        ..color = selectedIndex != null && !isSelected ? colors[i].withValues(alpha: 0.35) : colors[i]
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? stroke + 4 : stroke;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: isSelected ? radius + 2 : radius),
        start,
        sweep,
        false,
        paint,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _FamilyPiePainter oldDelegate) {
    return oldDelegate.selectedIndex != selectedIndex || oldDelegate.spenders.length != spenders.length;
  }
}
