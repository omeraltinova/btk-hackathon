import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/format/tl_format.dart';
import '../core/theme/app_palette.dart';
import '../models/category.dart';

class MoneyTextInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final sanitized = MoneyInputFormatter.sanitize(newValue.text);
    final offset = newValue.selection.extentOffset.clamp(0, sanitized.length);
    return TextEditingValue(
      text: sanitized,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.helper,
    this.keyboardType,
    this.textInputAction,
    this.obscureText = false,
    this.maxLines = 1,
    this.maxLength,
    this.validator,
    this.prefixIcon,
    this.suffixIcon,
    this.inputFormatters,
    this.onChanged,
    this.enabled = true,
    this.autofillHints,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? helper;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool obscureText;
  final int maxLines;
  final int? maxLength;
  final String? Function(String?)? validator;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final Iterable<String>? autofillHints;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          obscureText: obscureText,
          maxLines: maxLines,
          maxLength: maxLength,
          enabled: enabled,
          inputFormatters: inputFormatters,
          onChanged: onChanged,
          autofillHints: autofillHints,
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            helperText: helper,
            helperMaxLines: 3,
            counterText: '',
            prefixIcon: prefixIcon == null ? null : Icon(prefixIcon, size: 19),
            suffixIcon: suffixIcon,
          ),
        ),
      ],
    );
  }
}

class AmountField extends StatelessWidget {
  const AmountField({
    super.key,
    required this.controller,
    this.label = 'Tutar',
    this.hint = '1250,50',
    this.required = true,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final bool required;

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      controller: controller,
      label: label,
      hint: hint,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [MoneyTextInputFormatter()],
      prefixIcon: Icons.currency_lira,
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return required ? 'Tutar gerekli.' : null;
        }
        final kurus = TlFormat.tryParseKurus(value);
        if (kurus == null || kurus <= 0) {
          return 'Tutarı 1250,50 biçiminde girer misin?';
        }
        return null;
      },
    );
  }
}

class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'Tarih',
    this.firstDate,
    this.lastDate,
  });

  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final String label;
  final DateTime? firstDate;
  final DateTime? lastDate;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        final now = TlFormat.nowIstanbul();
        final picked = await showDatePicker(
          context: context,
          initialDate: value ?? now,
          firstDate: firstDate ?? DateTime(2000),
          lastDate: lastDate ?? DateTime(now.year + 10),
          helpText: label,
          cancelText: 'Vazgeç',
          confirmText: 'Seç',
        );
        if (picked != null) onChanged(picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
          suffixIcon: Icon(Icons.expand_more, color: palette.mutedForeground),
        ),
        child: Text(
          value == null
              ? 'Tarih seç'
              : TlFormat.date(TlFormat.toApiDate(value!)),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }
}

class DateTimeField extends StatelessWidget {
  const DateTimeField({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'Tarih ve saat',
  });

  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        final now = TlFormat.nowIstanbul();
        final initial = value ?? now;
        final date = await showDatePicker(
          context: context,
          initialDate: initial,
          firstDate: DateTime(2000),
          lastDate: DateTime(now.year + 10),
          helpText: label,
          cancelText: 'Vazgeç',
          confirmText: 'İleri',
        );
        if (date == null || !context.mounted) return;
        final time = await showTimePicker(
          context: context,
          initialTime: TimeOfDay.fromDateTime(initial),
          helpText: 'Saat seç',
          cancelText: 'Vazgeç',
          confirmText: 'Tamam',
        );
        if (time == null) return;
        onChanged(
          DateTime(date.year, date.month, date.day, time.hour, time.minute),
        );
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.schedule_outlined, size: 18),
          suffixIcon: Icon(Icons.expand_more, color: palette.mutedForeground),
        ),
        child: Text(
          value == null
              ? 'Tarih ve saat seç'
              : TlFormat.dateTime(TlFormat.toApiTimestamp(value!)),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }
}

class CategoryPicker extends StatelessWidget {
  const CategoryPicker({
    super.key,
    required this.categories,
    required this.value,
    required this.onChanged,
    this.label = 'Kategori',
    this.allowNone = true,
    this.onlyExpenseEnvelopes = false,
  });

  final List<Category> categories;
  final String? value;
  final ValueChanged<String?> onChanged;
  final String label;
  final bool allowNone;
  final bool onlyExpenseEnvelopes;

  @override
  Widget build(BuildContext context) {
    final visible = categories.where((category) {
      if (!onlyExpenseEnvelopes) return true;
      return category.budgetMonthly == null ||
          (double.tryParse(category.budgetMonthly!) ?? 0) > 0;
    }).toList();
    final exists = visible.any((category) => category.id == value);
    return DropdownButtonFormField<String?>(
      key: ValueKey<String?>(value),
      initialValue: exists ? value : null,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        if (allowNone)
          const DropdownMenuItem<String?>(
            value: null,
            child: Text('Kategori seçme'),
          ),
        ...visible.map(
          (category) => DropdownMenuItem<String?>(
            value: category.id,
            child: Text(
              category.isSystem ? category.name : '${category.name} · özel',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
      onChanged: onChanged,
    );
  }
}

class CategoryNameField extends StatefulWidget {
  const CategoryNameField({
    super.key,
    required this.controller,
    required this.categories,
    this.label = 'Kategori / zarf',
    this.hint = 'Zarf kategorisi seç veya yeni yaz',
    this.helper,
    this.validator,
  });

  final TextEditingController controller;
  final List<Category> categories;
  final String label;
  final String hint;
  final String? helper;
  final String? Function(String?)? validator;

  @override
  State<CategoryNameField> createState() => _CategoryNameFieldState();
}

class _CategoryNameFieldState extends State<CategoryNameField> {
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final names =
        widget.categories.map((category) => category.name).toSet().toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return RawAutocomplete<String>(
      textEditingController: widget.controller,
      focusNode: _focusNode,
      optionsBuilder: (value) {
        final query = value.text.trim().toLowerCase();
        if (query.isEmpty) return names.take(8);
        return names
            .where((name) => name.toLowerCase().contains(query))
            .take(8);
      },
      onSelected: (value) => widget.controller.text = value,
      fieldViewBuilder: (context, textController, focusNode, onFieldSubmitted) {
        return TextFormField(
          controller: textController,
          focusNode: focusNode,
          validator: widget.validator,
          onFieldSubmitted: (_) => onFieldSubmitted(),
          decoration: InputDecoration(
            labelText: widget.label,
            hintText: widget.hint,
            helperText: widget.helper,
            helperMaxLines: 3,
            prefixIcon: const Icon(Icons.sell_outlined, size: 18),
          ),
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            color: palette.card,
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220, maxWidth: 320),
              child: ListView(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                children: options
                    .map(
                      (option) => ListTile(
                        dense: true,
                        title: Text(option),
                        onTap: () => onSelected(option),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
        );
      },
    );
  }
}

class MerchantField extends StatefulWidget {
  const MerchantField({
    super.key,
    required this.controller,
    required this.suggestions,
    this.label = 'Satıcı veya kaynak',
    this.hint,
    this.validator,
  });

  final TextEditingController controller;
  final List<String> suggestions;
  final String label;
  final String? hint;
  final String? Function(String?)? validator;

  @override
  State<MerchantField> createState() => _MerchantFieldState();
}

class _MerchantFieldState extends State<MerchantField> {
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final unique =
        widget.suggestions
            .map((value) => value.trim())
            .where((value) => value.isNotEmpty)
            .toSet()
            .toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return RawAutocomplete<String>(
      textEditingController: widget.controller,
      focusNode: _focusNode,
      optionsBuilder: (value) {
        final query = value.text.trim().toLowerCase();
        if (query.isEmpty) return unique.take(8);
        return unique
            .where((name) => name.toLowerCase().contains(query))
            .take(8);
      },
      onSelected: (value) => widget.controller.text = value,
      fieldViewBuilder: (context, textController, focusNode, onFieldSubmitted) {
        return TextFormField(
          controller: textController,
          focusNode: focusNode,
          validator: widget.validator,
          onFieldSubmitted: (_) => onFieldSubmitted(),
          decoration: InputDecoration(
            labelText: widget.label,
            hintText: widget.hint,
            prefixIcon: const Icon(Icons.storefront_outlined, size: 18),
          ),
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            color: palette.card,
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220, maxWidth: 320),
              child: ListView(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                children: options
                    .map(
                      (option) => ListTile(
                        dense: true,
                        title: Text(option),
                        onTap: () => onSelected(option),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
        );
      },
    );
  }
}

class SegmentedToggle extends StatelessWidget {
  const SegmentedToggle({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.compact = false,
  });

  final List<String> options;
  final String value;
  final ValueChanged<String> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: palette.muted,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: options.map((option) {
          final selected = option == value;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(option),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: EdgeInsets.symmetric(vertical: compact ? 8 : 11),
                decoration: BoxDecoration(
                  color: selected ? palette.card : Colors.transparent,
                  borderRadius: BorderRadius.circular(11),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: palette.foreground.withValues(alpha: 0.08),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  option,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: selected ? palette.primary : palette.mutedForeground,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: compact ? 12.5 : 14,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.icon,
    this.expanded = true,
    this.tone,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;
  final bool expanded;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final child = Row(
      mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          SizedBox(
            width: 17,
            height: 17,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: palette.primaryForeground,
            ),
          )
        else if (icon != null)
          Icon(icon, size: 18),
        if (loading || icon != null) const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
    return SizedBox(
      width: expanded ? double.infinity : null,
      child: FilledButton(
        style: tone == null
            ? null
            : FilledButton.styleFrom(
                backgroundColor: tone,
                foregroundColor: palette.primaryForeground,
              ),
        onPressed: loading ? null : onPressed,
        child: child,
      ),
    );
  }
}

class FormCard extends StatelessWidget {
  const FormCard({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.icon,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(palette.isKid ? 22 : 18),
        border: Border.all(color: palette.border),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (icon != null) ...[
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: palette.secondary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      icon,
                      size: 18,
                      color: palette.secondaryForeground,
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }
}

class FieldGap extends StatelessWidget {
  const FieldGap({super.key, this.height = 12});

  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(height: height);
}
