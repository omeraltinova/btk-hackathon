import 'dart:convert';

import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/models/json_readers.dart';
import 'package:cuzdan_kocu/core/models/misc_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/features/account/presentation/account_widgets.dart';

/// One `agent_memory` row: its key, a readable summary of the stored value and the last update.
class MemoryEntryCard extends StatelessWidget {
  const MemoryEntryCard({
    super.key,
    required this.entry,
    required this.isDeleting,
    required this.onDelete,
  });

  final MemoryEntry entry;
  final bool isDeleting;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return LedgerSheet(
      padding: const EdgeInsets.fromLTRB(60, 16, 16, 16),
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
                    Text(
                      'ANAHTAR',
                      style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                    ),
                    const SizedBox(height: 2),
                    Text(entry.key, style: textTheme.titleMedium),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: isDeleting ? null : onDelete,
                style: TextButton.styleFrom(foregroundColor: palette.destructive),
                icon: isDeleting
                    ? const AccountButtonSpinner()
                    : const Icon(Icons.delete_outline, size: 18),
                label: const Text('Sil'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _MemoryValueSummary(value: entry.value),
          const SizedBox(height: 10),
          Text('Son güncelleme: ${formatDate(entry.updatedAt)}', style: textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _MemoryValueSummary extends StatelessWidget {
  const _MemoryValueSummary({required this.value});

  final JsonMap value;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(palette.radius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: value.isEmpty
            ? Text('{}', style: textTheme.bodyMedium)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (final line in value.entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text.rich(
                        TextSpan(
                          children: <InlineSpan>[
                            TextSpan(text: '${line.key}: ', style: textTheme.labelMedium),
                            TextSpan(
                              text: memoryValueText(line.value),
                              style: textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

/// Plain-language text for one stored value; nested objects stay as compact JSON.
String memoryValueText(Object? value) => switch (value) {
  null => '—',
  String text => text,
  bool flag => flag ? 'Evet' : 'Hayır',
  num number => number.toString(),
  _ => jsonEncode(value),
};
