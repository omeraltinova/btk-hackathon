import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/auth/kid_mode.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/core/widgets/section_header.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/one_time_entry_form.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/receipt_entry_panel.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/recurring_entry_form.dart';

enum _EntryMode { oneTime, recurring, receipt }

/// Ledger card at the top of İşlemler: the entry mode switch and the active form.
class TransactionEntryCard extends ConsumerStatefulWidget {
  const TransactionEntryCard({super.key});

  @override
  ConsumerState<TransactionEntryCard> createState() => _TransactionEntryCardState();
}

class _TransactionEntryCardState extends ConsumerState<TransactionEntryCard> {
  _EntryMode _mode = _EntryMode.oneTime;

  @override
  Widget build(BuildContext context) {
    final isKid = ref.watch(isKidModeProvider);
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    // Kid lite mode has no recurring entries; the web falls back to one-time.
    final mode = isKid && _mode == _EntryMode.recurring ? _EntryMode.oneTime : _mode;
    final options = isKid
        ? const <_ModeOption>[
            _ModeOption(_EntryMode.oneTime, 'Hareket', Icons.receipt_long),
            _ModeOption(_EntryMode.receipt, 'Fiş tara', Icons.add_photo_alternate_outlined),
          ]
        : const <_ModeOption>[
            _ModeOption(_EntryMode.oneTime, 'Tek seferlik', Icons.receipt_long),
            _ModeOption(_EntryMode.recurring, 'Tekrarlayan', Icons.repeat),
            _ModeOption(_EntryMode.receipt, 'Fiş tara', Icons.add_photo_alternate_outlined),
          ];

    return LedgerSheet(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionHeader(
            eyebrow: isKid ? 'YENİ HAREKET' : 'KAYIT GİRİŞİ',
            title: isKid ? 'Bir şey ekleyelim mi?' : 'Yeni kayıt ekle',
          ),
          const SizedBox(height: 8),
          Text(
            isKid
                ? 'Aldığın harçlığı, yaptığın alışverişi veya fişini bu sayfadan ekleyebilirsin.'
                : 'Tek seferlik gelir/gider, tekrarlayan kayıt ve fiş tarama aynı ekrandan eklenir.',
            style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
          ),
          const SizedBox(height: 16),
          _ModeSwitch(
            options: options,
            selected: mode,
            onSelected: (next) => setState(() => _mode = next),
          ),
          const SizedBox(height: 18),
          switch (mode) {
            _EntryMode.oneTime => const OneTimeEntryForm(),
            _EntryMode.recurring => const RecurringEntryForm(),
            _EntryMode.receipt => const ReceiptEntryPanel(),
          },
        ],
      ),
    );
  }
}

class _ModeOption {
  const _ModeOption(this.mode, this.label, this.icon);

  final _EntryMode mode;
  final String label;
  final IconData icon;
}

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.options, required this.selected, required this.onSelected});

  final List<_ModeOption> options;
  final _EntryMode selected;
  final ValueChanged<_EntryMode> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(palette.radius + 6),
        border: Border.all(color: palette.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: <Widget>[
            for (final option in options)
              Expanded(
                child: _ModeButton(
                  option: option,
                  isSelected: option.mode == selected,
                  onTap: () => onSelected(option.mode),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({required this.option, required this.isSelected, required this.onTap});

  final _ModeOption option;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final foreground = isSelected ? palette.primaryForeground : palette.mutedForeground;
    return Material(
      color: isSelected ? palette.primary : Colors.transparent,
      borderRadius: BorderRadius.circular(palette.radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(palette.radius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(option.icon, size: 18, color: foreground),
              const SizedBox(height: 4),
              Text(
                option.label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(color: foreground),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
