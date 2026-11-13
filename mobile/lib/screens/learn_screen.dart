import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_state.dart';
import '../core/content.dart';
import '../widgets/common.dart';
import 'shell.dart';

/// Finance school: lessons execute in chat. No backend API.
/// Web parity: `FinancialLessonsClient` + `WeeklyQuizCard`.
class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key});

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  String _level = 'beginner';
  Set<String> _started = {};

  @override
  void initState() {
    super.initState();
    AppState.startedLessons().then((value) {
      if (mounted) setState(() => _started = value);
    });
  }

  void _startLesson(Lesson lesson, bool visual) {
    AppState.markLessonStarted(lesson.id);
    setState(() => _started = {..._started, lesson.id});
    context.read<AppState>().rememberPendingChatMessage(
          PendingChatMessage(
            message: lessonPrompt(lesson, visual),
            source: 'learn',
            title: lesson.title,
            startNew: true,
          ),
        );
    AppState.saveActiveThreadId(null);
    Navigator.of(context).popUntil((route) => route.isFirst);
    context.read<AppState>().requestTab(3);
    showSnack(context, 'Ders sohbette başlıyor: ${lesson.title}');
  }

  @override
  Widget build(BuildContext context) {
    final active = lessons.where((l) => l.level == _level).toList();
    final startedCount =
        lessons.where((l) => _started.contains(l.id)).length;
    final percent =
        lessons.isEmpty ? 0 : ((startedCount / lessons.length) * 100).round();
    final next = lessons
        .where((l) => !_started.contains(l.id))
        .firstOrNull;
    return Scaffold(
      appBar: const CkAppBar(title: 'Dersler'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _QuizCard(),
          const SizedBox(height: 12),
          LedgerCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const StampLabel(
                    text: 'Finans Okulu',
                    icon: Icons.school_outlined),
                const SizedBox(height: 8),
                Text(
                  'Seviyene göre ders seç, sohbette başlat',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Dersler kontrollü başlıklardan başlar; koç cevabı sohbet ekranında üretir. Fon, hisse, kripto, altın veya döviz başlıklarında belirli ürün seçimi ve getiri iddiası yoktur.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          const Text('Başlanan dersler',
                              style: TextStyle(fontSize: 12)),
                          Text('%$percent',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(
                                      fontWeight: FontWeight.w900)),
                          Text('$startedCount/${lessons.length} ders başlatıldı.'),
                          Text(
                            next == null
                                ? 'Tüm dersler başlatıldı.'
                                : 'Sıradaki ders: ${next.title}',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                RoundedProgressBar(value: percent / 100),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const _CustomLessonForm(),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final entry in levelLabels.entries)
                ChoiceChip(
                  label: Text(entry.value),
                  selected: _level == entry.key,
                  onSelected: (_) =>
                      setState(() => _level = entry.key),
                ),
            ],
          ),
          const SizedBox(height: 12),
          for (final lesson in active)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text(lesson.tag.toUpperCase(),
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                          fontWeight:
                                              FontWeight.w800)),
                              Text(lesson.title,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(
                                          fontWeight:
                                              FontWeight.w800)),
                              if (lesson.sensitive)
                                const Text(
                                  'Eğitim amaçlıdır; ürün veya getiri önerisi içermez.',
                                  style: TextStyle(fontSize: 12),
                                ),
                            ],
                          ),
                        ),
                        Icon(
                          _started.contains(lesson.id)
                              ? Icons.check_circle
                              : Icons.book_outlined,
                          color: Theme.of(context)
                              .colorScheme
                              .primary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () =>
                                _startLesson(lesson, false),
                            icon: const Icon(
                                Icons.chat_bubble_outline,
                                size: 18),
                            label:
                                const Text('Sohbette anlat'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                _startLesson(lesson, true),
                            icon: const Icon(
                                Icons.image_outlined,
                                size: 18),
                            label:
                                const Text('Görselle anlat'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CustomLessonForm extends StatefulWidget {
  const _CustomLessonForm();

  @override
  State<_CustomLessonForm> createState() => _CustomLessonFormState();
}

class _CustomLessonFormState extends State<_CustomLessonForm> {
  final _topic = TextEditingController();
  String _level = 'beginner';
  double _duration = 5;
  bool _examples = true;
  bool _quiz = true;
  bool _visual = false;

  @override
  void dispose() {
    _topic.dispose();
    super.dispose();
  }

  void _submit() {
    final topic = _topic.text.trim();
    if (topic.isEmpty) return;
    context.read<AppState>().rememberPendingChatMessage(
          PendingChatMessage(
            message: [
              'Özel ders oluştur',
              'Konu: $topic',
              'Seviye: $_level',
              'Süre: ${_duration.round()}',
              'Örnekler: ${_examples ? 'evet' : 'hayır'}',
              'Mini quiz: ${_quiz ? 'evet' : 'hayır'}',
              'Görsel: ${_visual ? 'evet' : 'hayır'}',
            ].join(' | '),
            source: 'learn',
            title: '$topic: özel ders',
            startNew: true,
          ),
        );
    AppState.saveActiveThreadId(null);
    Navigator.of(context).popUntil((route) => route.isFirst);
    context.read<AppState>().requestTab(3);
    showSnack(context, 'Özel dersin sohbette başlıyor.');
  }

  @override
  Widget build(BuildContext context) {
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const StampLabel(
              text: 'Özel ders', icon: Icons.auto_awesome_outlined),
          const SizedBox(height: 8),
          Text(
            'Kendi konunu koça ver',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const Text(
            'Ders kalıcı kaydedilmez; sohbet içinde anlık bir ders planı, örnekler ve mini quiz üretir. Ürün seçimi ve getiri iddiası yine kapalıdır.',
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _topic,
            maxLength: 90,
            decoration: const InputDecoration(
              labelText: 'Konu',
              hintText: 'Örn. abonelik bütçesi, acil durum fonu',
            ),
          ),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _level,
                  decoration:
                      const InputDecoration(labelText: 'Seviye'),
                  items: [
                    for (final entry in levelLabels.entries)
                      DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _level = value);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Süre: ${_duration.round()} dk'),
                    Slider(
                      value: _duration,
                      min: 3,
                      max: 12,
                      divisions: 9,
                      label: '${_duration.round()} dk',
                      onChanged: (value) =>
                          setState(() => _duration = value),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            children: [
              FilterChip(
                label: const Text('Örnekli'),
                selected: _examples,
                onSelected: (value) =>
                    setState(() => _examples = value),
              ),
              FilterChip(
                label: const Text('Mini quiz'),
                selected: _quiz,
                onSelected: (value) =>
                    setState(() => _quiz = value),
              ),
              FilterChip(
                label: const Text('Görsel'),
                selected: _visual,
                onSelected: (value) =>
                    setState(() => _visual = value),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _submit,
            icon: const Icon(Icons.chat_bubble_outline),
            label: const Text('Sohbette özel ders oluştur'),
          ),
        ],
      ),
    );
  }
}

class _QuizCard extends StatefulWidget {
  const _QuizCard();

  @override
  State<_QuizCard> createState() => _QuizCardState();
}

class _QuizCardState extends State<_QuizCard> {
  late final String _weekId;
  late final QuizQuestion _question;
  int? _selected;

  @override
  void initState() {
    super.initState();
    _weekId = isoWeekId(DateTime.now());
    _question = questionForWeek(_weekId);
    AppState.quizAnswer(_weekId).then((value) {
      if (value != null && mounted) {
        setState(() => _selected = int.tryParse(value));
      }
    });
  }

  void _answer(int index) {
    if (_selected != null) return;
    setState(() => _selected = index);
    AppState.saveQuizAnswer(_weekId, index);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final answered = _selected != null;
    final correct = _selected == _question.correctIndex;
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: StampLabel(
                    text: 'Bu hafta sorusu',
                    icon: Icons.auto_awesome_outlined),
              ),
              Text(_weekId,
                  style:
                      Theme.of(context).textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _question.prompt,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < _question.options.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  backgroundColor: !answered
                      ? null
                      : i == _question.correctIndex
                          ? scheme.primary
                              .withValues(alpha: 0.15)
                          : i == _selected
                              ? scheme.error
                                  .withValues(alpha: 0.12)
                              : null,
                ),
                onPressed:
                    answered ? null : () => _answer(i),
                child: Row(
                  children: [
                    Expanded(
                        child: Text(_question.options[i])),
                    if (answered &&
                        i == _question.correctIndex)
                      Icon(Icons.check,
                          size: 18,
                          color: scheme.primary),
                    if (answered &&
                        i == _selected &&
                        i != _question.correctIndex)
                      Icon(Icons.close,
                          size: 18, color: scheme.error),
                  ],
                ),
              ),
            ),
          if (answered) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (correct ? scheme.primary : scheme.error)
                    .withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    correct
                        ? 'Doğru cevap.'
                        : 'Bir sonraki haftaya not.',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800),
                  ),
                  Text(_question.explanation),
                  const SizedBox(height: 4),
                  const Text(
                    'Sonraki soru pazartesi yenilenir; bu hafta için yanıt kaydedildi.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ] else
            const Text(
              'Bir şıkka dokun; cevap haftalık olarak yenilenir.',
              style: TextStyle(fontSize: 12),
            ),
        ],
      ),
    );
  }
}
