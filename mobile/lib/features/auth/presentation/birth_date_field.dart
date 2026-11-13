import 'dart:async';

import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/features/auth/application/auth_validators.dart';

/// Optional birth date chosen with the Material date picker, which uses the app's
/// Turkish localizations. The picker only offers dates that keep the account 18+.
class BirthDateField extends StatelessWidget {
  const BirthDateField({
    super.key,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final DateTime? value;
  final bool enabled;
  final ValueChanged<DateTime?> onChanged;

  Future<void> _pick(BuildContext context) async {
    final today = istanbulNow();
    final adultCutoff = DateTime(today.year - AuthValidators.minAdultAge, today.month, today.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: value ?? adultCutoff,
      firstDate: DateTime(today.year - AuthValidators.maxAge, today.month, today.day),
      lastDate: adultCutoff,
      helpText: 'Doğum tarihi',
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final date = value;
    return InkWell(
      borderRadius: BorderRadius.circular(palette.radius),
      onTap: enabled ? () => unawaited(_pick(context)) : null,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Doğum tarihi',
          helperText: 'Yaş bilgisi buradan otomatik hesaplanır.',
          suffixIcon: date == null
              ? const Icon(Icons.event_outlined)
              : IconButton(
                  tooltip: 'Doğum tarihini temizle',
                  icon: const Icon(Icons.clear),
                  onPressed: enabled ? () => onChanged(null) : null,
                ),
        ),
        isEmpty: date == null,
        child: date == null
            ? null
            : Text(formatApiDate(toApiDate(date)), style: textTheme.bodyLarge),
      ),
    );
  }
}
