import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/features/income_expense/application/income_expense_range.dart';
import 'package:cuzdan_kocu/features/income_expense/application/income_expense_type.dart';
import 'package:cuzdan_kocu/core/format/text_case.dart';

/// Range line under panel titles, same wording as the web's `dateRangeSummary`.
String rangeSummaryText(IncomeExpenseDateRange range) {
  if (range.isInverted) return 'Tarih aralığını düzelt';
  if (range.isUnbounded) return 'Tüm kayıtlar';
  if (range.start.isNotEmpty && range.end.isNotEmpty) {
    return '${formatApiDate(range.start)} - ${formatApiDate(range.end)}';
  }
  if (range.start.isNotEmpty) return '${formatApiDate(range.start)} sonrası';
  return '${formatApiDate(range.end)} öncesi';
}

/// Outflows read as negative, as the web prints recurring amounts.
String signedKurusText(int kurus, {required bool isIncome}) =>
    Money.formatKurus(isIncome ? kurus : -kurus);

/// Ledger stamp (web `stamp-label`). Uses Turkish uppercase so `i` becomes `İ`.
class IncomeExpenseStamp extends StatelessWidget {
  const IncomeExpenseStamp(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final style = Theme.of(context).textTheme.labelSmall;
    final label = Text(
      upperTr(text),
      style: style?.copyWith(color: palette.isKid ? palette.accentForeground : palette.primary),
    );
    return Transform.rotate(
      angle: palette.isKid ? 0 : -1.5 * math.pi / 180,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.isKid
              ? palette.accent.withValues(alpha: 0.32)
              : palette.background.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(999),
          border: palette.isKid ? null : Border.all(color: palette.primary.withValues(alpha: 0.7)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: label,
        ),
      ),
    );
  }
}

/// Eyebrow, heading, optional range line and trailing badge at the top of each panel.
class IncomeExpenseSectionHead extends StatelessWidget {
  const IncomeExpenseSectionHead({
    super.key,
    required this.eyebrow,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String eyebrow;
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                upperTr(eyebrow),
                style: textTheme.labelSmall?.copyWith(
                  color: palette.mutedForeground,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 6),
              Text(title, style: textTheme.titleLarge),
              if (subtitle != null) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  subtitle!,
                  style: textTheme.labelMedium?.copyWith(color: palette.mutedForeground),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...<Widget>[const SizedBox(width: 12), trailing!],
      ],
    );
  }
}

/// Soft note for empty lists and charts (web's dashed "kayıt yok" boxes).
class IncomeExpenseEmptyNote extends StatelessWidget {
  const IncomeExpenseEmptyNote({super.key, required this.message, this.title});

  final String message;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return SizedBox(
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.background.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(palette.radiusLarge),
          border: Border.all(color: palette.primary.withValues(alpha: 0.3)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (title != null) ...<Widget>[
                Text(title!, style: textTheme.titleMedium),
                const SizedBox(height: 6),
              ],
              Text(message, style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Inline destructive banner, used for validation and failed refreshes.
class IncomeExpenseErrorNote extends StatelessWidget {
  const IncomeExpenseErrorNote({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return SizedBox(
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.destructive.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(palette.radius),
          border: Border.all(color: palette.destructive.withValues(alpha: 0.35)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Text(message, style: textTheme.labelMedium?.copyWith(color: palette.foreground)),
        ),
      ),
    );
  }
}

/// Gider / Gelir switch. Expense comes first, as on the web.
class IncomeExpenseTypeToggle extends StatelessWidget {
  const IncomeExpenseTypeToggle({super.key, required this.selected, required this.onSelected});

  final IncomeExpenseType selected;
  final ValueChanged<IncomeExpenseType> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(palette.radiusLarge),
        border: Border.all(color: palette.border.withValues(alpha: 0.7)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: <Widget>[
            for (final type in IncomeExpenseType.values)
              Expanded(
                child: _ToggleSegment(
                  type: type,
                  isSelected: type == selected,
                  onTap: () => onSelected(type),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ToggleSegment extends StatelessWidget {
  const _ToggleSegment({required this.type, required this.isSelected, required this.onTap});

  final IncomeExpenseType type;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final isIncome = type == IncomeExpenseType.income;
    final ink = isSelected ? palette.primaryForeground : palette.mutedForeground;
    final radius = BorderRadius.circular(palette.radius + 2);
    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        color: isSelected ? palette.primary : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: SizedBox(
            height: 48,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(isIncome ? Icons.north_east : Icons.south_east, size: 18, color: ink),
                const SizedBox(width: 8),
                Text(
                  isIncome ? 'Gelirler' : 'Giderler',
                  style: textTheme.labelLarge?.copyWith(color: ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
