import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:cuzdan_kocu/core/handoff/chat_handoff.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/core/widgets/stamp_label.dart';
import 'package:cuzdan_kocu/features/learn/application/learn_catalog.dart';
import 'package:cuzdan_kocu/core/format/text_case.dart';

/// Custom lesson request. Nothing is stored: the chat streams the lesson like any other message.
class LearnCustomLessonSection extends ConsumerStatefulWidget {
  const LearnCustomLessonSection({super.key});

  @override
  ConsumerState<LearnCustomLessonSection> createState() => _LearnCustomLessonSectionState();
}

class _LearnCustomLessonSectionState extends ConsumerState<LearnCustomLessonSection> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _topicController = TextEditingController();
  final TextEditingController _durationController = TextEditingController(
    text: '$learnDefaultDurationMinutes',
  );
  LearnLevel _level = LearnLevel.beginner;
  bool _examples = true;
  bool _quiz = true;
  bool _visual = false;

  @override
  void dispose() {
    _topicController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  void _submit() {
    final topic = _topicController.text.trim();
    final duration = learnDurationMinutes(_durationController.text);
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid || topic.isEmpty || duration == null) return;

    final message = learnCustomLessonMessage(
      topic: topic,
      level: _level,
      durationMinutes: duration,
      examples: _examples,
      quiz: _quiz,
      visual: _visual,
    );
    ref.read(pendingChatMessageProvider.notifier).queue(message);
    _reset();
    context.go('/chat');
  }

  void _reset() {
    _topicController.clear();
    _durationController.text = '$learnDefaultDurationMinutes';
    setState(() {
      _level = LearnLevel.beginner;
      _examples = true;
      _quiz = true;
      _visual = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final canSubmit = _topicController.text.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LedgerSheet(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              StampLabel(upperTr('Özel ders')),
              const SizedBox(height: 12),
              Text('Kendi konunu koça ver', style: textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text(
                'Ders kalıcı kaydedilmez; sohbet içinde anlık bir ders planı, örnekler ve mini quiz üretir. Ürün seçimi ve getiri iddiası yine kapalıdır.',
                style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ReceiptTape(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                TextFormField(
                  controller: _topicController,
                  maxLength: 90,
                  buildCounter: _hiddenCounter,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Konu',
                    hintText: 'Örn. abonelik bütçesi, acil durum fonu, ihtiyaç-istek',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: TextFormField(
                        controller: _durationController,
                        keyboardType: TextInputType.number,
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(labelText: 'Süre'),
                        validator: (value) => learnDurationMinutes(value ?? '') == null
                            ? 'Süre 3 ile 12 dakika arasında olmalı.'
                            : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<LearnLevel>(
                        initialValue: _level,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Seviye'),
                        items: <DropdownMenuItem<LearnLevel>>[
                          for (final level in LearnLevel.values)
                            DropdownMenuItem<LearnLevel>(value: level, child: Text(level.label)),
                        ],
                        onChanged: (value) {
                          if (value != null) setState(() => _level = value);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _optionChip(
                      context,
                      label: 'Örnekli',
                      selected: _examples,
                      onChanged: (value) => setState(() => _examples = value),
                    ),
                    _optionChip(
                      context,
                      label: 'Mini quiz',
                      selected: _quiz,
                      onChanged: (value) => setState(() => _quiz = value),
                    ),
                    _optionChip(
                      context,
                      label: 'Görsel',
                      selected: _visual,
                      onChanged: (value) => setState(() => _visual = value),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: canSubmit ? _submit : null,
                  icon: const Icon(Icons.chat_bubble_outline, size: 18),
                  label: const Text('Sohbette özel ders oluştur'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _optionChip(
    BuildContext context, {
    required String label,
    required bool selected,
    required ValueChanged<bool> onChanged,
  }) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: onChanged,
      showCheckmark: false,
      selectedColor: palette.primary.withValues(alpha: 0.12),
      backgroundColor: palette.background.withValues(alpha: 0.7),
      side: BorderSide(color: selected ? palette.primary.withValues(alpha: 0.45) : palette.border),
      labelStyle: textTheme.labelLarge?.copyWith(
        color: selected ? palette.foreground : palette.mutedForeground,
      ),
    );
  }
}

Widget? _hiddenCounter(
  BuildContext context, {
  required int currentLength,
  required bool isFocused,
  required int? maxLength,
}) => null;
