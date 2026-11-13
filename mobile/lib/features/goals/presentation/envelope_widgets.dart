import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/cash_envelope.dart';
import 'package:cuzdan_kocu/core/widgets/money_text.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/core/widgets/stamp_label.dart';
import 'package:cuzdan_kocu/features/goals/presentation/envelope_dashed_box.dart';
import 'package:cuzdan_kocu/features/goals/presentation/envelope_format.dart';

final FilteringTextInputFormatter _amountFormatter = FilteringTextInputFormatter.allow(
  RegExp(r'[0-9.,]'),
);

/// Header of the tab: the web's "Yeni zarf ekle" intro with the month totals.
class EnvelopeSummaryCard extends StatelessWidget {
  const EnvelopeSummaryCard({
    super.key,
    required this.summary,
    required this.openCount,
    required this.safeDailyKurus,
  });

  final TransactionSummary summary;
  final int openCount;
  final int safeDailyKurus;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final valueStyle = textTheme.titleMedium;
    final remainingNegative = Money.fromApi(summary.remainingBudget) < 0;
    return ReceiptTape(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const StampLabel('Yeni zarf ekle'),
          const SizedBox(height: 14),
          Text('Harcama zarfı oluştur', style: textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text(
            'Zarf adını ve aylık limitini yaz. Hazır zarflardan birinin adını kullanırsan o zarfın limiti açılır; farklı ad yazarsan özel zarf oluşturulur. Aynı kategoride gider eklediğinde zarfın harcanan tutarı otomatik güncellenir.',
            style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
          ),
          const SizedBox(height: 12),
          _ReceiptLine(
            label: 'Toplam limit',
            value: MoneyText.api(summary.budgetedMonth, style: valueStyle),
          ),
          const Divider(height: 1),
          _ReceiptLine(
            label: 'Harcanan',
            value: MoneyText.api(summary.spentMonth, style: valueStyle),
          ),
          const Divider(height: 1),
          _ReceiptLine(
            label: 'Kalan',
            value: MoneyText.api(
              summary.remainingBudget,
              style: remainingNegative
                  ? valueStyle?.copyWith(color: palette.destructive)
                  : valueStyle,
            ),
          ),
          const Divider(height: 1),
          _ReceiptLine(
            label: 'Güvenli günlük',
            value: MoneyText.kurus(safeDailyKurus, style: valueStyle),
          ),
          const Divider(height: 1),
          _ReceiptLine(label: 'Açık zarf', value: Text('$openCount', style: valueStyle)),
        ],
      ),
    );
  }
}

class _ReceiptLine extends StatelessWidget {
  const _ReceiptLine({required this.label, required this.value});

  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: palette.mutedForeground,
              ),
            ),
          ),
          value,
        ],
      ),
    );
  }
}

/// New zarf form: name and monthly limit. Green tint and solid edges keep it apart
/// from the dashed limit editor of the selected zarf.
class EnvelopeCreateForm extends StatelessWidget {
  const EnvelopeCreateForm({
    super.key,
    required this.nameController,
    required this.nameFocus,
    required this.budgetController,
    required this.busy,
    required this.onSubmit,
    this.suggestions = const <String>[],
  });

  final TextEditingController nameController;
  final FocusNode nameFocus;
  final TextEditingController budgetController;
  final bool busy;
  final VoidCallback onSubmit;
  final List<String> suggestions;

  /// Name suggestions: all of them while the field is empty, otherwise the ones containing the
  /// typed text. Turkish case rules apply, as with the web's datalist.
  Iterable<String> _nameOptions(TextEditingValue value) {
    final query = trLowerKey(value.text.trim());
    if (query.isEmpty) return suggestions;
    return suggestions.where((name) => trLowerKey(name).contains(query));
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(palette.radiusLarge),
        border: Border.all(color: palette.primary.withValues(alpha: 0.30)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Autocomplete<String>(
              textEditingController: nameController,
              focusNode: nameFocus,
              optionsBuilder: _nameOptions,
              optionsViewBuilder: (optionsContext, onSelected, options) =>
                  _NameOptionsView(options: options, onSelected: onSelected),
              fieldViewBuilder: (fieldContext, controller, focusNode, onFieldSubmitted) =>
                  TextField(
                    controller: controller,
                    focusNode: focusNode,
                    enabled: !busy,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    inputFormatters: <TextInputFormatter>[LengthLimitingTextInputFormatter(80)],
                    decoration: _createDecoration(
                      palette,
                      labelText: 'Zarf adı',
                      hintText: 'Örn. Evcil hayvan',
                    ),
                  ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: budgetController,
              enabled: !busy,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              inputFormatters: <TextInputFormatter>[_amountFormatter],
              onSubmitted: (_) => onSubmit(),
              decoration: _createDecoration(
                palette,
                labelText: 'Aylık limit',
                hintText: '2500,00',
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: busy ? null : onSubmit,
              icon: busy
                  ? _ButtonSpinner(color: palette.primaryForeground)
                  : const Icon(Icons.savings_outlined),
              label: const Text('Zarf ekle'),
            ),
            const SizedBox(height: 10),
            Text(
              'Örnekler: Market, Fatura, Okul, Ulaşım, Harçlık, Birikim veya kendi zarf adın.',
              style: textTheme.bodySmall?.copyWith(color: palette.primary),
            ),
          ],
        ),
      ),
    );
  }
}

/// The suggestion list under the zarf name field. It uses the ledger card colours, because
/// Material's default list is grey and does not match the cards around it.
class _NameOptionsView extends StatelessWidget {
  const _NameOptionsView({required this.options, required this.onSelected});

  final Iterable<String> options;
  final AutocompleteOnSelected<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return SizedBox(
      width: double.infinity,
      child: Material(
        color: palette.card,
        elevation: 2,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(palette.radius),
          side: BorderSide(color: palette.primary.withValues(alpha: 0.30)),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 220),
          child: ListView(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            children: <Widget>[
              for (final option in options)
                InkWell(
                  onTap: () => onSelected(option),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Text(option, style: textTheme.bodyLarge),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

InputDecoration _createDecoration(
  AppPalette palette, {
  required String labelText,
  required String hintText,
}) {
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: palette.primary.withValues(alpha: 0.30)),
  );
  return InputDecoration(
    labelText: labelText,
    hintText: hintText,
    filled: true,
    fillColor: palette.background,
    border: border,
    enabledBorder: border,
    focusedBorder: border.copyWith(borderSide: BorderSide(color: palette.primary, width: 1.6)),
  );
}

/// One zarf in the list. Tapping an unselected card selects it. The selected card
/// shows its note and the [editor] (limit form).
class EnvelopeBudgetCard extends StatelessWidget {
  const EnvelopeBudgetCard({
    super.key,
    required this.envelope,
    required this.isSelected,
    required this.onSelect,
    this.editor,
  });

  final TransactionBudgetEnvelope envelope;
  final bool isSelected;
  final VoidCallback onSelect;
  final Widget? editor;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: palette.mutedForeground);
    final editorWidget = editor;
    return Semantics(
      selected: isSelected,
      child: CashEnvelope(
        padding: const EdgeInsets.all(18),
        onTap: isSelected ? null : onSelect,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                _StatusPill(envelope: envelope),
                if (isSelected) const _SelectedChip(),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              envelope.label,
              style: textTheme.headlineSmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            Text('${envelope.categoryName} kategorisi', style: muted),
            const SizedBox(height: 14),
            _ProgressBar(envelope: envelope),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(child: Text(envelopeUsedPercentText(envelope.usedPercent), style: muted)),
                Text('Ay sonuna ${envelope.daysLeftInMonth} gün', style: muted),
              ],
            ),
            const SizedBox(height: 14),
            _MetricGrid(envelope: envelope),
            if (isSelected) ...<Widget>[
              const SizedBox(height: 14),
              EnvelopeDashedBox(
                color: palette.card.withValues(alpha: 0.65),
                child: Text(
                  envelopeDetailNote(envelope),
                  style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
                ),
              ),
            ],
            if (editorWidget != null) ...<Widget>[const SizedBox(height: 14), editorWidget],
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.envelope});

  final TransactionBudgetEnvelope envelope;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final (background, foreground, border) = _pillColors(palette, envelope);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: border == null ? null : Border.all(color: border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          envelopeStatusLabel(envelope),
          style: Theme.of(context).textTheme.labelMedium?.copyWith(color: foreground),
        ),
      ),
    );
  }
}

(Color background, Color foreground, Color? border) _pillColors(
  AppPalette palette,
  TransactionBudgetEnvelope envelope,
) {
  if (envelope.isSavingsGoal) {
    final accumulation = palette.accumulation;
    return (
      accumulation.withValues(alpha: 0.10),
      accumulation,
      accumulation.withValues(alpha: 0.40),
    );
  }
  return switch (envelope.status) {
    'over' => (palette.destructive, palette.destructiveForeground, null),
    'watch' => (palette.accent, palette.accentForeground, null),
    _ => (palette.background, palette.foreground, palette.border.withValues(alpha: 0.70)),
  };
}

class _SelectedChip extends StatelessWidget {
  const _SelectedChip();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.border.withValues(alpha: 0.70)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          'Seçili',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: palette.mutedForeground,
          ),
        ),
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.envelope});

  final TransactionBudgetEnvelope envelope;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: LinearProgressIndicator(
        value: envelopeProgressRatio(envelope),
        minHeight: 10,
        backgroundColor: palette.muted,
        color: _barColor(palette, envelope),
      ),
    );
  }
}

Color _barColor(AppPalette palette, TransactionBudgetEnvelope envelope) {
  if (envelope.isSavingsGoal) return palette.accumulation;
  return switch (envelope.status) {
    'over' => palette.destructive,
    'watch' => palette.accent,
    _ => palette.mutedForeground.withValues(alpha: 0.45),
  };
}

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.envelope});

  final TransactionBudgetEnvelope envelope;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isSavings = envelope.isSavingsGoal;
    final remainingNegative = Money.fromApi(envelope.remaining) < 0;
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(child: _MetricTile(label: 'Limit', amount: envelope.budget)),
            const SizedBox(width: 8),
            Expanded(
              child: _MetricTile(
                label: isSavings ? 'Biriken' : 'Harcanan',
                amount: envelope.spent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Expanded(
              child: _MetricTile(
                label: 'Kalan',
                amount: envelope.remaining,
                color: remainingNegative ? palette.destructive : null,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _MetricTile(
                label: isSavings ? 'Günlük hedef' : 'Güvenli günlük',
                amount: envelope.safeDailyAmount,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.amount, this.color});

  final String label;
  final String amount;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.card.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(palette.radius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              label,
              style: textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: MoneyText.api(
                amount,
                style: textTheme.titleMedium?.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Limit form of the selected zarf ("Mevcut zarfı düzenle"). The dashed edge marks it
/// as an edit, not a new zarf.
class EnvelopeLimitEditor extends StatelessWidget {
  const EnvelopeLimitEditor({
    super.key,
    required this.controller,
    required this.saving,
    required this.onSave,
    required this.onDelete,
  });

  final TextEditingController controller;
  final bool saving;
  final VoidCallback onSave;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return EnvelopeDashedBox(
      color: palette.background.withValues(alpha: 0.72),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Mevcut zarfı düzenle',
            style: textTheme.labelMedium?.copyWith(color: palette.mutedForeground),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: controller,
            enabled: !saving,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            inputFormatters: <TextInputFormatter>[_amountFormatter],
            onSubmitted: (_) => onSave(),
            decoration: const InputDecoration(labelText: 'Yeni limit', hintText: '2500,00'),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              FilledButton.icon(
                onPressed: saving ? null : onSave,
                icon: saving
                    ? _ButtonSpinner(color: palette.primaryForeground)
                    : const Icon(Icons.edit_outlined),
                label: const Text('Limiti güncelle'),
              ),
              TextButton.icon(
                onPressed: saving ? null : onDelete,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Zarfı sil'),
                style: TextButton.styleFrom(foregroundColor: palette.destructive),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Silmek zarfı listeden kaldırır; mevcut gelir/gider kayıtların silinmez. Aynı adla yeniden limit verirsen zarf tekrar oluşturulur.',
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _ButtonSpinner extends StatelessWidget {
  const _ButtonSpinner({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 18,
      child: CircularProgressIndicator(strokeWidth: 2, color: color),
    );
  }
}
