import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/features/family/presentation/family_format.dart';

/// Inline error note, the web's `ErrorNote`. Shown above forms and below the header.
class FamilyErrorNote extends StatelessWidget {
  const FamilyErrorNote({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.destructive.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(palette.radius),
        border: Border.all(color: palette.destructive.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text(message, style: Theme.of(context).textTheme.labelMedium),
      ),
    );
  }
}

/// Birth date field. The web uses a native date input; this opens the Material picker in
/// Turkish. Values are `yyyy-MM-dd`, the API format.
class FamilyBirthDateField extends StatelessWidget {
  const FamilyBirthDateField({super.key, required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  Future<void> _pick(BuildContext context) async {
    final today = istanbulNow();
    final firstDate = DateTime(today.year - 120, today.month, today.day);
    final lastDate = DateTime(today.year, today.month, today.day);
    final current = DateTime.tryParse(value) ?? lastDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: _clamp(current, firstDate, lastDate),
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked == null || !context.mounted) return;
    onChanged(toApiDate(picked));
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      borderRadius: BorderRadius.circular(palette.radius),
      onTap: () => _pick(context),
      child: InputDecorator(
        isEmpty: false,
        decoration: const InputDecoration(
          labelText: 'Doğum tarihi',
          suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
        ),
        child: Text(value.isEmpty ? 'gg.aa.yyyy' : formatApiDate(value)),
      ),
    );
  }
}

/// Koç dili picker with the web's four options, in the web's order.
class FamilyFinanceLevelField extends StatelessWidget {
  const FamilyFinanceLevelField({super.key, required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      isEmpty: false,
      decoration: const InputDecoration(labelText: 'Koç dili'),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          items: <DropdownMenuItem<String>>[
            for (final entry in financeLevelLabels.entries)
              DropdownMenuItem<String>(value: entry.key, child: Text(entry.value)),
          ],
          onChanged: (next) {
            if (next != null) onChanged(next);
          },
        ),
      ),
    );
  }
}

DateTime _clamp(DateTime date, DateTime min, DateTime max) {
  if (date.isBefore(min)) return min;
  if (date.isAfter(max)) return max;
  return date;
}
