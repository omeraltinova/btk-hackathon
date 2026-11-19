import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/features/learn/widgets/weekly_quiz_card.dart';
import 'package:cuzdan_kocu/models/learn_models.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Finance School (`/learn`) matching `FinancialLessonsClient.tsx` with 100%
/// verbatim 17-lesson catalog, local progress tracking, custom lesson builder,
/// and Weekly Quiz card.
class LearnScreen extends ConsumerStatefulWidget {
  const LearnScreen({super.key});

  @override
  ConsumerState<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends ConsumerState<LearnScreen> {
  LessonLevel _activeLevel = LessonLevel.beginner;
  List<String> _startedIds = const <String>[];

  // Custom lesson builder state
  final _topicCtrl = TextEditingController();
  final _durationCtrl = TextEditingController(text: '5');
  LessonLevel _customLevel = LessonLevel.beginner;
  bool _customExamples = true;
  bool _customQuiz = true;
  bool _customVisual = false;
  bool _isRouting = false;

  @override
  void initState() {
    super.initState();
    _startedIds = ref.read(localStoreProvider).readStartedLessonIds();
  }

  @override
  void dispose() {
    _topicCtrl.dispose();
    _durationCtrl.dispose();
    super.dispose();
  }

  Future<void> _startLesson(
    FinancialLesson lesson, {
    required bool visual,
  }) async {
    if (_isRouting) return;
    setState(() => _isRouting = true);

    final nextIds = <String>{..._startedIds, lesson.id}.toList();
    setState(() => _startedIds = nextIds);

    final store = ref.read(localStoreProvider);
    await store.writeStartedLessonIds(nextIds);
    await store.writePendingChatMessage(
      message: lesson.buildChatPrompt(visual: visual),
      source: 'learn',
      title: lesson.title,
      startNew: true,
    );
    await store.clearActiveConversationId();

    if (mounted) {
      setState(() => _isRouting = false);
      context.go('/chat');
    }
  }

  Future<void> _startCustomLesson() async {
    final topic = _topicCtrl.text.trim();
    if (topic.isEmpty || _isRouting) return;
    final parsed = int.tryParse(_durationCtrl.text.trim()) ?? 5;
    final duration = parsed.clamp(3, 12);

    setState(() => _isRouting = true);
    final store = ref.read(localStoreProvider);
    final prompt = <String>[
      'Özel ders oluştur',
      'Konu: $topic',
      'Seviye: ${_customLevel.apiValue}',
      'Süre: $duration',
      'Örnekler: ${_customExamples ? 'evet' : 'hayır'}',
      'Mini quiz: ${_customQuiz ? 'evet' : 'hayır'}',
      'Görsel: ${_customVisual ? 'evet' : 'hayır'}',
    ].join(' | ');

    await store.writePendingChatMessage(
      message: prompt,
      source: 'learn',
      title: '$topic: özel ders',
      startNew: true,
    );
    await store.clearActiveConversationId();

    if (mounted) {
      setState(() => _isRouting = false);
      context.go('/chat');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final activeLessons = kFinancialLessons
        .where((l) => l.level == _activeLevel)
        .toList();
    final startedCount = kFinancialLessons
        .where((l) => _startedIds.contains(l.id))
        .length;
    final progressPct = ((startedCount / kFinancialLessons.length) * 100)
        .round();
    final nextLesson = kFinancialLessons
        .where((l) => !_startedIds.contains(l.id))
        .firstOrNull;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      children: <Widget>[
        const WeeklyQuizCard(),
        const SizedBox(height: 16),
        // Hero + Progress Tracker
        ReceiptTapeCard(
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const StampLabel(text: 'Finans Okulu', rotate: false),
              const SizedBox(height: 10),
              Text(
                'Seviyene göre ders seç, sohbette başlat',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                'Dersler kontrollü başlıklardan başlar; koç cevabı sohbet ekranında üretir. Fon, hisse, kripto, altın veya döviz başlıklarında belirli ürün seçimi ve getiri iddiası yoktur.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.primary.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: c.primary.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text(
                          'BAŞLANAN DERSLER',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        const Spacer(),
                        Text(
                          '%$progressPct',
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(color: c.primary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: progressPct / 100.0,
                        minHeight: 8,
                        backgroundColor: c.background,
                        valueColor: AlwaysStoppedAnimation<Color>(c.primary),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$startedCount/${kFinancialLessons.length} ders başlatıldı.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    Text(
                      nextLesson != null
                          ? 'Sıradaki ders: ${nextLesson.title}'
                          : 'Tüm dersler başlatıldı.',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // Custom Lesson Builder
        LedgerSheet(
          padding: const EdgeInsets.fromLTRB(32, 18, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const StampLabel(
                text: 'Özel ders',
                icon: LucideIcons.sparkles,
                rotate: false,
              ),
              const SizedBox(height: 10),
              Text(
                'Kendi konunu koça ver',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                'Ders kalıcı kaydedilmez; sohbet içinde anlık bir ders planı, örnekler ve mini quiz üretir. Ürün seçimi ve getiri iddiası yine kapalıdır.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _topicCtrl,
                      maxLength: 90,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Konu',
                        hintText: 'Örn. abonelik bütçesi, acil durum fonu, ihtiyaç-istek',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 1,
                    child: TextField(
                      controller: _durationCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Süre'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<LessonLevel>(
                initialValue: _customLevel,
                decoration: const InputDecoration(labelText: 'Seviye'),
                items: LessonLevel.values
                    .map(
                      (lvl) => DropdownMenuItem<LessonLevel>(
                        value: lvl,
                        child: Text(lvl.labelTR),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _customLevel = v);
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _TogglePill(
                      label: 'Örnekli',
                      selected: _customExamples,
                      onTap: () =>
                          setState(() => _customExamples = !_customExamples),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _TogglePill(
                      label: 'Mini quiz',
                      selected: _customQuiz,
                      onTap: () => setState(() => _customQuiz = !_customQuiz),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _TogglePill(
                      label: 'Görsel',
                      selected: _customVisual,
                      onTap: () =>
                          setState(() => _customVisual = !_customVisual),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: (_isRouting || _topicCtrl.text.trim().isEmpty)
                    ? null
                    : _startCustomLesson,
                icon: const Icon(LucideIcons.messageSquareText, size: 17),
                label: const Text('Sohbette özel ders oluştur'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        // Level Filter Pills
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: LessonLevel.values.map((lvl) {
            final selected = _activeLevel == lvl;
            return ChoiceChip(
              label: Text(lvl.labelTR),
              selected: selected,
              selectedColor: c.primary,
              labelStyle: TextStyle(
                color: selected ? c.primaryForeground : c.foreground,
                fontWeight: FontWeight.w700,
              ),
              onSelected: (_) => setState(() => _activeLevel = lvl),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        // Lesson Cards
        for (final lesson in activeLessons) ...<Widget>[
          _LessonCard(
            lesson: lesson,
            started: _startedIds.contains(lesson.id),
            disabled: _isRouting,
            onStartText: () => _startLesson(lesson, visual: false),
            onStartVisual: () => _startLesson(lesson, visual: true),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _TogglePill extends StatelessWidget {
  const _TogglePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? c.primary.withValues(alpha: 0.14)
              : c.background.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? c.primary.withValues(alpha: 0.5) : c.border,
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: selected ? c.foreground : c.mutedForeground),
        ),
      ),
    );
  }
}

class _LessonCard extends StatelessWidget {
  const _LessonCard({
    required this.lesson,
    required this.started,
    required this.disabled,
    required this.onStartText,
    required this.onStartVisual,
  });

  final FinancialLesson lesson;
  final bool started;
  final bool disabled;
  final VoidCallback onStartText;
  final VoidCallback onStartVisual;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LedgerCard(
      padding: const EdgeInsets.all(16),
      backgroundColor: started ? c.primary.withValues(alpha: 0.06) : c.card,
      borderColor: started ? c.primary.withValues(alpha: 0.42) : c.border,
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
                      lesson.tag.toUpperCase(),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      lesson.title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (lesson.sensitive) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        'Eğitim amaçlıdır; ürün veya getiri önerisi içermez.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                started ? LucideIcons.circleCheck : LucideIcons.bookOpen,
                size: 20,
                color: c.primary,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                onPressed: disabled ? null : onStartText,
                icon: const Icon(LucideIcons.messageSquareText, size: 15),
                label: const Text('Sohbette anlat'),
              ),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  backgroundColor: c.secondary,
                  foregroundColor: c.secondaryForeground,
                ),
                onPressed: disabled ? null : onStartVisual,
                icon: const Icon(LucideIcons.imagePlus, size: 15),
                label: const Text('Görselle anlat'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
