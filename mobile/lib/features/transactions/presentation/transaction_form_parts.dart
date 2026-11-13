import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/features/transactions/application/transaction_rules.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_format.dart';

/// Label above a control, like the web's `text-sm font-medium` labels.
class LabeledField extends StatelessWidget {
  const LabeledField({super.key, required this.label, required this.child, this.helper});

  final String label;
  final Widget child;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(label, style: textTheme.labelMedium?.copyWith(color: palette.foreground)),
        const SizedBox(height: 6),
        child,
        if (helper case final text?) ...<Widget>[
          const SizedBox(height: 6),
          Text(text, style: textTheme.bodySmall),
        ],
      ],
    );
  }
}

/// Inline validation or API message, styled like the web's error note.
class FormErrorNote extends StatelessWidget {
  const FormErrorNote({super.key, required this.message});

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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Text(
          message,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(color: palette.foreground),
        ),
      ),
    );
  }
}

/// Income or expense switch (`Tür` on the web).
class TransactionTypeToggle extends StatelessWidget {
  const TransactionTypeToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.expenseLabel = 'Gider',
    this.incomeLabel = 'Gelir',
  });

  final String value;
  final ValueChanged<String> onChanged;
  final String expenseLabel;
  final String incomeLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<String>(
        showSelectedIcon: false,
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: palette.primary,
          selectedForegroundColor: palette.primaryForeground,
          minimumSize: const Size(0, 46),
        ),
        segments: <ButtonSegment<String>>[
          ButtonSegment<String>(value: expenseType, label: Text(expenseLabel)),
          ButtonSegment<String>(value: incomeType, label: Text(incomeLabel)),
        ],
        selected: <String>{value},
        onSelectionChanged: (selection) => onChanged(selection.first),
      ),
    );
  }
}

/// Category dropdown items: `Kategori seçme`, then the type's categories. A
/// current value outside that list stays selectable so saving never drops it.
({List<DropdownMenuItem<String?>> items, String? value}) categoryMenuItems({
  required Iterable<Category> categories,
  required String type,
  required String? selectedId,
}) => _categoryMenu(
  listed: categoriesForType(categories, type),
  all: categories,
  selectedId: selectedId,
);

/// Every category in API order, income ones included, after `Kategori seçme`. The web's
/// receipt dialog lists them all and saves the receipt as an expense whatever is picked.
({List<DropdownMenuItem<String?>> items, String? value}) allCategoryMenuItems({
  required Iterable<Category> categories,
  required String? selectedId,
}) => _categoryMenu(listed: categories, all: categories, selectedId: selectedId);

({List<DropdownMenuItem<String?>> items, String? value}) _categoryMenu({
  required Iterable<Category> listed,
  required Iterable<Category> all,
  required String? selectedId,
}) {
  final visible = listed.toList(growable: false);
  final options = <Category>[...visible];
  if (selectedId != null && !visible.any((category) => category.id == selectedId)) {
    for (final category in all) {
      if (category.id == selectedId) {
        options.add(category);
        break;
      }
    }
  }
  final items = <DropdownMenuItem<String?>>[
    const DropdownMenuItem<String?>(value: null, child: Text('Kategori seçme')),
    for (final category in options)
      DropdownMenuItem<String?>(value: category.id, child: Text(categoryOptionLabel(category))),
  ];
  final hasSelection = selectedId != null && options.any((category) => category.id == selectedId);
  return (items: items, value: hasSelection ? selectedId : null);
}

/// Value-controlled dropdown styled as a form field. [value] must match an item.
class SelectField<T> extends StatelessWidget {
  const SelectField({super.key, required this.value, required this.items, required this.onChanged});

  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InputDecorator(
      decoration: const InputDecoration(),
      isEmpty: false,
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          items: items,
          onChanged: onChanged,
          isExpanded: true,
          isDense: true,
          dropdownColor: palette.card,
          borderRadius: BorderRadius.circular(palette.radius),
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      ),
    );
  }
}

/// Free text with suggestions, the mobile version of the web's `datalist`. Typing
/// a new name is allowed; the form decides what to do with it on save.
class SuggestionField extends StatefulWidget {
  const SuggestionField({
    super.key,
    required this.controller,
    required this.options,
    required this.hintText,
  });

  final TextEditingController controller;
  final List<String> options;
  final String hintText;

  @override
  State<SuggestionField> createState() => _SuggestionFieldState();
}

class _SuggestionFieldState extends State<SuggestionField> {
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Autocomplete<String>(
      textEditingController: widget.controller,
      focusNode: _focusNode,
      optionsBuilder: _optionsFor,
      fieldViewBuilder: (context, textController, focusNode, onFieldSubmitted) {
        return TextField(
          controller: textController,
          focusNode: focusNode,
          textInputAction: TextInputAction.next,
          onSubmitted: (_) => onFieldSubmitted(),
          decoration: InputDecoration(hintText: widget.hintText),
        );
      },
    );
  }

  Iterable<String> _optionsFor(TextEditingValue value) {
    final query = trLower(value.text.trim());
    if (query.isEmpty) return widget.options;
    return widget.options.where((option) => trLower(option).contains(query));
  }
}

/// Read-only field that opens a date or time picker. [text] null shows [placeholder].
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.text,
    required this.placeholder,
    required this.icon,
    required this.onTap,
    this.onClear,
  });

  final String? text;
  final String placeholder;
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final value = text;
    return InkWell(
      borderRadius: BorderRadius.circular(palette.radius),
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (onClear != null && value != null)
                IconButton(
                  tooltip: 'Temizle',
                  onPressed: onClear,
                  icon: const Icon(Icons.close, size: 18),
                ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Icon(icon, size: 20, color: palette.mutedForeground),
              ),
            ],
          ),
        ),
        isEmpty: value == null,
        child: Text(
          value ?? placeholder,
          style: value == null
              ? textTheme.bodyLarge?.copyWith(color: palette.mutedForeground)
              : textTheme.bodyLarge,
        ),
      ),
    );
  }
}

/// Bottom sheet body: title, optional description and a scrollable form that
/// clears the keyboard.
class TransactionSheetFrame extends StatelessWidget {
  const TransactionSheetFrame({
    super.key,
    required this.title,
    required this.child,
    this.description,
  });

  final String title;
  final String? description;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: media.size.height * 0.92),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: textTheme.headlineSmall),
              if (description case final text?) ...<Widget>[
                const SizedBox(height: 6),
                Text(text, style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground)),
              ],
              const SizedBox(height: 18),
              child,
            ],
          ),
        ),
      ),
    );
  }
}
