import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/features/income_expense/application/income_expense_range.dart';
import 'package:cuzdan_kocu/features/income_expense/presentation/income_expense_widgets.dart';

const List<(DateRangePreset, String)> _presets = <(DateRangePreset, String)>[
  (DateRangePreset.thisMonth, 'Bu ay'),
  (DateRangePreset.lastMonth, 'Geçen ay'),
  (DateRangePreset.last3Months, 'Son 3 ay'),
  (DateRangePreset.all, 'Tüm kayıtlar'),
];

/// Shared date range control. One range drives totals, the pie, the list, the
/// monthly breakdown and the recurring history.
class IncomeExpenseRangeCard extends StatelessWidget {
  const IncomeExpenseRangeCard({
    super.key,
    required this.range,
    required this.now,
    required this.onChanged,
  });

  final IncomeExpenseDateRange range;
  final DateTime now;
  final ValueChanged<IncomeExpenseDateRange> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ReceiptTape(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          IncomeExpenseSectionHead(
            eyebrow: 'Tarih aralığı',
            title: 'Defterin hangi günlerini görmek istiyorsun?',
            subtitle: rangeSummaryText(range),
            trailing: Icon(Icons.calendar_month, color: palette.primary),
          ),
          if (range.isInverted) ...<Widget>[
            const SizedBox(height: 12),
            const IncomeExpenseErrorNote(
              message: 'Başlangıç tarihi, bitiş tarihinden sonra olamaz.',
            ),
          ],
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: _DateField(
                  label: 'Başlangıç',
                  value: range.start,
                  onPicked: (picked) => onChanged(range.copyWith(start: picked)),
                  onClear: () => onChanged(range.copyWith(start: '')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _DateField(
                  label: 'Bitiş',
                  value: range.end,
                  onPicked: (picked) => onChanged(range.copyWith(end: picked)),
                  onClear: () => onChanged(range.copyWith(end: '')),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => onChanged(const IncomeExpenseDateRange()),
              child: const Text('Temizle'),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final (preset, label) in _presets)
                _PresetChip(
                  label: label,
                  presetRange: dateRangeForPreset(preset, now),
                  current: range,
                  onSelected: onChanged,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.presetRange,
    required this.current,
    required this.onSelected,
  });

  final String label;
  final IncomeExpenseDateRange presetRange;
  final IncomeExpenseDateRange current;
  final ValueChanged<IncomeExpenseDateRange> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final isSelected = presetRange == current;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      showCheckmark: false,
      onSelected: (_) => onSelected(presetRange),
      selectedColor: palette.primary,
      backgroundColor: palette.background.withValues(alpha: 0.7),
      side: BorderSide(color: isSelected ? palette.primary : palette.border),
      labelStyle: textTheme.labelMedium?.copyWith(
        color: isSelected ? palette.primaryForeground : palette.mutedForeground,
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.onPicked,
    required this.onClear,
  });

  final String label;

  /// `yyyy-MM-dd`, or empty for an open side.
  final String value;
  final ValueChanged<String> onPicked;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final hasValue = value.isNotEmpty;
    final radius = BorderRadius.circular(palette.radius);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: textTheme.labelMedium),
        const SizedBox(height: 6),
        Material(
          color: palette.card,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: () async {
              final picked = await _pickDate(context, value);
              if (picked == null || !context.mounted) return;
              onPicked(picked);
            },
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: palette.input),
              ),
              child: SizedBox(
                height: 52,
                child: Row(
                  children: <Widget>[
                    const SizedBox(width: 12),
                    Icon(Icons.calendar_today, size: 16, color: palette.mutedForeground),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        hasValue ? formatApiDate(value) : 'Tarih seç',
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyLarge?.copyWith(
                          color: hasValue ? palette.foreground : palette.mutedForeground,
                        ),
                      ),
                    ),
                    if (hasValue)
                      IconButton(
                        tooltip: 'Temizle',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.close, size: 18, color: palette.mutedForeground),
                        onPressed: onClear,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Future<String?> _pickDate(BuildContext context, String current) async {
  final today = istanbulNow();
  final initial = DateTime.tryParse(current) ?? DateTime(today.year, today.month, today.day);
  final picked = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(2000),
    lastDate: DateTime(2100),
  );
  return picked == null ? null : toApiDate(picked);
}
