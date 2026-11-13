import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/money_text.dart';
import 'package:cuzdan_kocu/features/goals/application/goal_templates.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_format.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_widgets.dart';

const TextInputType _decimalKeyboard = TextInputType.numberWithOptions(decimal: true);

/// Birikim fields: name, target date, target and starting amounts, the monthly
/// contribution suggestion and the quick templates.
class GoalAccumulationFields extends StatelessWidget {
  const GoalAccumulationFields({
    super.key,
    required this.title,
    required this.targetAmount,
    required this.currentAmount,
    required this.targetDateLabel,
    required this.onPickDate,
    required this.monthlyContributionKurus,
    required this.templates,
    required this.onTemplate,
  });

  final TextEditingController title;
  final TextEditingController targetAmount;
  final TextEditingController currentAmount;
  final String targetDateLabel;
  final VoidCallback onPickDate;
  final int monthlyContributionKurus;
  final List<GoalTemplate> templates;
  final ValueChanged<GoalTemplate> onTemplate;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextField(
          controller: title,
          maxLength: 120,
          decoration: const InputDecoration(labelText: 'Hedef adı', counterText: ''),
        ),
        const SizedBox(height: 14),
        InkWell(
          borderRadius: BorderRadius.circular(palette.radius),
          onTap: onPickDate,
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Hedef tarih',
              suffixIcon: Icon(Icons.calendar_today_outlined),
            ),
            child: Text(targetDateLabel, style: textTheme.bodyLarge),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: targetAmount,
          keyboardType: _decimalKeyboard,
          decoration: const InputDecoration(labelText: 'Hedef tutar'),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: currentAmount,
          keyboardType: _decimalKeyboard,
          decoration: const InputDecoration(labelText: 'Şu an ayrılan tutar'),
        ),
        if (monthlyContributionKurus > 0) ...<Widget>[
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Aylık önerilen katkı',
                  style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
                ),
              ),
              MoneyText.kurus(monthlyContributionKurus, style: textTheme.titleSmall),
            ],
          ),
        ],
        const SizedBox(height: 16),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.only(top: 10, right: 8),
                child: GoalSectionLabel('Hızlı:'),
              ),
              for (final template in templates)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    label: Text(template.label),
                    onPressed: () => onTemplate(template),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Tasarruf fields: the expense category, the reduction percentage and the period.
class GoalReductionFields extends StatelessWidget {
  const GoalReductionFields({
    super.key,
    required this.categories,
    required this.expenses,
    required this.selectedId,
    required this.percent,
    required this.onCategoryChanged,
  });

  final AsyncValue<List<Category>> categories;
  final List<Category> expenses;
  final String? selectedId;
  final TextEditingController percent;
  final ValueChanged<String?> onCategoryChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final palette = context.palette;
    final error = categories.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        InputDecorator(
          decoration: const InputDecoration(labelText: 'Kategori'),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: selectedId,
              items: <DropdownMenuItem<String>>[
                for (final category in expenses)
                  DropdownMenuItem<String>(value: category.id, child: Text(category.name)),
              ],
              onChanged: expenses.isEmpty ? null : onCategoryChanged,
            ),
          ),
        ),
        if (categories.isLoading && expenses.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(),
          )
        else if (expenses.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              error != null
                  ? goalErrorText(error, 'Kategoriler yüklenemedi.')
                  : 'Gider kategorisi bulunamadı.',
              style: textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
            ),
          ),
        const SizedBox(height: 14),
        TextField(
          controller: percent,
          keyboardType: _decimalKeyboard,
          decoration: const InputDecoration(labelText: 'Azaltma hedefi (%)'),
        ),
        const SizedBox(height: 14),
        InputDecorator(
          decoration: const InputDecoration(labelText: 'Dönem'),
          child: Text(monthLabel(istanbulNow()), style: textTheme.bodyLarge),
        ),
      ],
    );
  }
}
