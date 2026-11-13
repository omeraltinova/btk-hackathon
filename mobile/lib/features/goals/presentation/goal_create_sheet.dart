import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/auth/kid_mode.dart';
import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/features/goals/application/goal_categories.dart';
import 'package:cuzdan_kocu/features/goals/application/goal_form_rules.dart';
import 'package:cuzdan_kocu/features/goals/application/goal_templates.dart';
import 'package:cuzdan_kocu/features/goals/application/saving_goals_providers.dart';
import 'package:cuzdan_kocu/features/goals/data/saving_goals_repository.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_create_fields.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_format.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_tone.dart';
import 'package:cuzdan_kocu/features/goals/presentation/goal_widgets.dart';

const String _amountHint = 'Birikim tutarını 1250,50 biçiminde girer misin?';
const String _percentHint = 'Azaltma yüzdesini 1 ile 50 arasında girer misin?';

/// Opens the "Hedef oluştur" form. Completes with the success message once a goal is saved.
Future<String?> showGoalCreateSheet(BuildContext context, {required GoalMode initialMode}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    builder: (_) => GoalCreateSheet(initialMode: initialMode),
  );
}

class _GoalInputException implements Exception {
  const _GoalInputException(this.message);

  final String message;
}

class GoalCreateSheet extends ConsumerStatefulWidget {
  const GoalCreateSheet({super.key, required this.initialMode});

  final GoalMode initialMode;

  @override
  ConsumerState<GoalCreateSheet> createState() => _GoalCreateSheetState();
}

class _GoalCreateSheetState extends ConsumerState<GoalCreateSheet> {
  late GoalMode _mode = widget.initialMode;
  final TextEditingController _title = TextEditingController(text: 'Tatil birikimi');
  final TextEditingController _targetAmount = TextEditingController(text: '20000');
  final TextEditingController _currentAmount = TextEditingController(text: '0');
  final TextEditingController _percent = TextEditingController(text: '15');
  late DateTime _targetDate = wallDateAfterMonths(12);
  String? _categoryId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _targetAmount.addListener(_onAmountChanged);
    _currentAmount.addListener(_onAmountChanged);
  }

  @override
  void dispose() {
    _title.dispose();
    _targetAmount.dispose();
    _currentAmount.dispose();
    _percent.dispose();
    super.dispose();
  }

  void _onAmountChanged() => setState(() {});

  void _selectMode(GoalMode mode) => setState(() {
    _mode = mode;
    _error = null;
  });

  /// Same prefill as the web: name, amount, nothing saved yet, six months out.
  void _applyTemplate(GoalTemplate template) {
    _title.text = template.title;
    _targetAmount.text = template.amount;
    _currentAmount.text = '0';
    setState(() {
      _mode = GoalMode.accumulation;
      _targetDate = wallDateAfterMonths(6);
    });
  }

  Future<void> _pickDate() async {
    final today = istanbulNow();
    final firstDate = DateTime(today.year, today.month, today.day + 1);
    final picked = await showDatePicker(
      context: context,
      initialDate: _targetDate.isBefore(firstDate) ? firstDate : _targetDate,
      firstDate: firstDate,
      lastDate: DateTime(today.year + 10, today.month, today.day),
    );
    if (!mounted || picked == null) return;
    setState(() => _targetDate = DateTime(picked.year, picked.month, picked.day));
  }

  Future<void> _submit(List<Category> expenses) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final message = await _save(expenses);
    if (!mounted) return;
    setState(() => _saving = false);
    if (message != null) Navigator.of(context).pop(message);
  }

  /// Validates and saves. Returns the success message, or null after setting [_error].
  Future<String?> _save(List<Category> expenses) async {
    final actions = ref.read(savingGoalActionsProvider);
    try {
      if (_mode == GoalMode.accumulation) {
        await actions.createAccumulation(_accumulationInput());
        return 'Birikim hedefi oluşturuldu.';
      }
      await actions.createExpenseReduction(_reductionInput(expenses));
      return 'Tasarruf hedefi oluşturuldu.';
    } on _GoalInputException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Object catch (error) {
      if (mounted) setState(() => _error = goalErrorText(error, 'Hedef oluşturulamadı.'));
    }
    return null;
  }

  AccumulationGoalInput _accumulationInput() {
    final target = parseGoalAmount(_targetAmount.text);
    final current = parseGoalAmount(_currentAmount.text);
    if (target == null || target <= 0 || current == null) {
      throw const _GoalInputException(_amountHint);
    }
    if (current >= target) {
      throw const _GoalInputException('Başlangıç tutarı hedef tutardan küçük olmalı.');
    }
    final title = _title.text.trim();
    return AccumulationGoalInput(
      title: title.isEmpty ? null : title,
      targetAmount: Money.toApi(target),
      currentAmount: Money.toApi(current),
      // Noon in Istanbul on the chosen day, as the web sends it.
      targetDate: toApiDateTime(
        DateTime(_targetDate.year, _targetDate.month, _targetDate.day, 12),
      ),
    );
  }

  ExpenseReductionGoalInput _reductionInput(List<Category> expenses) {
    final category = selectedExpenseCategory(expenses, _categoryId);
    if (category == null) throw const _GoalInputException('Kategori seçmelisin.');
    final percent = parseReductionPercent(_percent.text);
    if (percent == null) throw const _GoalInputException(_percentHint);
    return ExpenseReductionGoalInput(
      categoryId: category.id,
      targetReductionPercent: percent,
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final categories = ref.watch(goalCategoriesProvider);
    final expenses = expenseCategoriesFor(categories.value ?? const <Category>[]);
    final selected = selectedExpenseCategory(expenses, _categoryId);
    final templates = ref.watch(isKidModeProvider) ? kidGoalTemplates : adultGoalTemplates;
    final accumulation = _mode == GoalMode.accumulation;
    final canSubmit = !_saving && (accumulation || selected != null);
    final targetKurus = parseGoalAmount(_targetAmount.text);
    final currentKurus = parseGoalAmount(_currentAmount.text);
    final suggestion = targetKurus == null || currentKurus == null
        ? 0
        : suggestedMonthlyContributionKurus(
            targetKurus: targetKurus,
            currentKurus: currentKurus,
            targetDate: _targetDate,
            now: DateTime.now(),
          );
    final error = _error;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('Hedef oluştur', style: textTheme.headlineSmall),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: _ModeChoice(
                  mode: GoalMode.accumulation,
                  selected: accumulation,
                  onTap: () => _selectMode(GoalMode.accumulation),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ModeChoice(
                  mode: GoalMode.expenseReduction,
                  selected: !accumulation,
                  onTap: () => _selectMode(GoalMode.expenseReduction),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (accumulation)
            GoalAccumulationFields(
              title: _title,
              targetAmount: _targetAmount,
              currentAmount: _currentAmount,
              targetDateLabel: formatApiDate(toApiDate(_targetDate)),
              onPickDate: _pickDate,
              monthlyContributionKurus: suggestion,
              templates: templates,
              onTemplate: _applyTemplate,
            )
          else
            GoalReductionFields(
              categories: categories,
              expenses: expenses,
              selectedId: selected?.id,
              percent: _percent,
              onCategoryChanged: (id) => setState(() => _categoryId = id),
            ),
          if (error != null) ...<Widget>[
            const SizedBox(height: 16),
            GoalErrorBanner(message: error),
          ],
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: canSubmit ? () => _submit(expenses) : null,
            icon: Icon(_mode.icon),
            label: const Text('Hedef oluştur'),
          ),
        ],
      ),
    );
  }
}

/// Mode chooser card (Birikim or Tasarruf) with its one-line description.
class _ModeChoice extends StatelessWidget {
  const _ModeChoice({required this.mode, required this.selected, required this.onTap});

  final GoalMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final tone = GoalTone.of(palette, mode);
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(palette.radius),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected ? tone.panelFill : palette.background.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(palette.radius),
            border: Border.all(color: selected ? tone.panelBorder : palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              GoalTypeBadge(mode: mode),
              const SizedBox(height: 8),
              Text(
                mode.description,
                style: textTheme.bodySmall?.copyWith(color: palette.foreground),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
