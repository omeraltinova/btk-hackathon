import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../providers/data_providers.dart';
import '../../providers/providers.dart';
import '../../widgets/common.dart';

/// Finans Okulu: preset lesson topics → chat stream lessons, custom lesson
/// request, weekly quiz widget. Lessons run through /api/chat/stream with
/// explain_concept / create_custom_lesson / illustrate_concept tools.
class LearnScreen extends ConsumerStatefulWidget {
  const LearnScreen({super.key});

  @override
  ConsumerState<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends ConsumerState<LearnScreen> {
  String _topic = 'Faiz';
  String _level = 'beginner';
  int _duration = 5;
  bool _withExamples = true;
  bool _withQuiz = true;
  bool _withVisual = false;

  static const List<({String title, String icon, String prompt})> _presetLessons = [
    (title: 'Faiz', icon: '🏦', prompt: 'Faiz nedir? Bana basit bir ders anlat.'),
    (title: 'Enflasyon', icon: '📈', prompt: 'Enflasyon nedir? Günlük hayattan örneklerle anlat.'),
    (title: 'Bütçe', icon: '📒', prompt: 'Aile bütçesi nasıl yapılır? Adım adım öğret.'),
    (title: 'Tasarruf', icon: '🐖', prompt: 'Tasarruf nedir, nasıl biriktirim? Ders anlat.'),
    (title: 'Kredi kartı asgari ödeme', icon: '💳', prompt: 'Kredi kartı asgari ödeme nedir, nelere yol açar? Anlat.'),
    (title: 'Para piyasası fonu nedir?', icon: '💰', prompt: 'Para piyasası fonu nedir? Eğitim amaçlı açıkla.'),
  ];

  @override
  void initState() {
    super.initState();
    // Kid mode defaults: shorter, example-first lessons.
    final bool isKid = ref.read(kidModeProvider);
    if (isKid) {
      _level = 'child';
      _duration = 3;
    }
  }

  void _startLesson(String prompt) {
    // Hand off to the chat screen with the lesson prompt pre-filled.
    ref.read(lessonPromptProvider.notifier).state = prompt;
    context.go('/chat');
  }

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    final bool isKid = ref.watch(kidModeProvider);

    return Scaffold(
      backgroundColor: p.background,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            isKid ? 'Birlikte öğrenelim!' : 'Finans Okulu',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: p.foreground,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Hazır derslerden birini seç ya da kendi dersini tasarla. '
            'Dersler koçunla sohbet olarak işlenir, istersen sesli de dinleyebilirsin.',
            style: TextStyle(fontSize: 13, color: p.mutedForeground, height: 1.45),
          ),
          const SizedBox(height: 16),

          // Weekly quiz (educational, no investment advice)
          _WeeklyQuizCard(isKid: isKid),
          const SizedBox(height: 16),

          SectionHeader(title: 'Hazır dersler'),
          for (final ({String title, String icon, String prompt}) lesson in _presetLessons)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: HardShadowCard(
                padding: const EdgeInsets.all(14),
                onTap: () => _startLesson(lesson.prompt),
                child: Row(
                  children: [
                    Text(lesson.icon, style: const TextStyle(fontSize: 22)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        lesson.title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: p.foreground,
                        ),
                      ),
                    ),
                    Icon(Icons.arrow_forward_ios, size: 14, color: p.mutedForeground),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),

          // Custom lesson designer
          SectionHeader(title: 'Kendi dersini tasarla'),
          HardShadowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  initialValue: '',
                  decoration: const InputDecoration(
                    labelText: 'Konu (örn. Kumbara planı)',
                    prefixIcon: Icon(Icons.edit_note, size: 20),
                    isDense: true,
                  ),
                  onChanged: (String v) => _topic = v,
                ),
                const SizedBox(height: 12),
                Text('Seviye', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.mutedForeground)),
                const SizedBox(height: 6),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'child', label: Text('Çocuk')),
                    ButtonSegment(value: 'beginner', label: Text('Başlangıç')),
                    ButtonSegment(value: 'intermediate', label: Text('Orta')),
                  ],
                  selected: {_level},
                  showSelectedIcon: false,
                  onSelectionChanged: (Set<String> s) => setState(() => _level = s.first),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text('Süre: $_duration dk', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.foreground)),
                    Expanded(
                      child: Slider(
                        value: _duration.toDouble(),
                        min: 2,
                        max: 15,
                        divisions: 13,
                        activeColor: p.primary,
                        onChanged: (double v) => setState(() => _duration = v.round()),
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    FilterChip(
                      label: const Text('Örnek'),
                      selected: _withExamples,
                      onSelected: (bool v) => setState(() => _withExamples = v),
                    ),
                    FilterChip(
                      label: const Text('Mini quiz'),
                      selected: _withQuiz,
                      onSelected: (bool v) => setState(() => _withQuiz = v),
                    ),
                    FilterChip(
                      label: const Text('Görsel'),
                      selected: _withVisual,
                      onSelected: (bool v) => setState(() => _withVisual = v),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () {
                    if (_topic.trim().isEmpty) {
                      showToast(context, 'Bir konu yazabilir misin?', error: true);
                      return;
                    }
                    final String prompt = 'Bana "$_topic" konusunda $_duration dakikalık '
                        'özel bir ders hazırla. Seviye: $_level.'
                        '${_withExamples ? ' Örnekler ekle.' : ''}'
                        '${_withQuiz ? ' Sona mini quiz ekle.' : ''}'
                        '${_withVisual ? ' Görsel de çiz.' : ''}';
                    _startLesson(prompt);
                  },
                  child: const Text('Dersi başlat'),
                ),
                const SizedBox(height: 4),
                Text(
                  'Özel dersler kalıcı kaydedilmez; sohbet geçmişinde kalır.',
                  style: TextStyle(fontSize: 10.5, color: p.mutedForeground),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Weekly mini quiz — educational only, no investment advice.
class _WeeklyQuizCard extends ConsumerStatefulWidget {
  const _WeeklyQuizCard({required this.isKid});

  final bool isKid;

  @override
  ConsumerState<_WeeklyQuizCard> createState() => _WeeklyQuizCardState();
}

class _WeeklyQuizCardState extends ConsumerState<_WeeklyQuizCard> {
  int _selected = -1;

  static const List<({String question, List<String> options, int correct, String explanation})>
      _quizzes = [
    (
      question: 'Faiz nedir?',
      options: [
        'Paranın zamanla büyümesi veya borcun artması',
        'Alışverişte yapılan indirim',
        'Bankanın komisyonu',
      ],
      correct: 0,
      explanation:
          'Faiz, biriktirdiğin paranın bankada zamanla büyümesi ya da borç aldığında '
          'geri öderken eklediğin maliyettir.',
    ),
    (
      question: 'Enflasyon ne anlama gelir?',
      options: [
        'Fiyatların genel seviyesinin artması',
        'Maaşların artması',
        'Döviz kurunun sabit kalması',
      ],
      correct: 0,
      explanation:
          'Enflasyon, marketden aldığın sepetin zamanla daha pahalı olması demektir; '
          'paranın alım gücü düşer.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    final ({String question, List<String> options, int correct, String explanation}) quiz =
        _quizzes[DateTime.now().day % _quizzes.length];
    final bool answered = _selected >= 0;
    final bool isCorrect = _selected == quiz.correct;

    return HardShadowCard(
      color: p.accent.withValues(alpha: 0.2),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.quiz_outlined, size: 16, color: p.onAccent),
              const SizedBox(width: 8),
              Text(
                'Haftanın mini quizi',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: p.onAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            quiz.question,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: p.foreground,
            ),
          ),
          const SizedBox(height: 10),
          for (int i = 0; i < quiz.options.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: answered ? null : () => setState(() => _selected = i),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: answered && i == quiz.correct
                        ? p.income.withValues(alpha: 0.16)
                        : (answered && i == _selected
                            ? p.destructive.withValues(alpha: 0.12)
                            : p.card),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.border),
                  ),
                  child: Row(
                    children: [
                      if (answered && i == quiz.correct)
                        Icon(Icons.check_circle, size: 16, color: p.income)
                      else if (answered && i == _selected)
                        Icon(Icons.cancel_outlined, size: 16, color: p.destructive)
                      else
                        Icon(Icons.radio_button_unchecked, size: 16, color: p.mutedForeground),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          quiz.options[i],
                          style: TextStyle(fontSize: 13, color: p.foreground),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (answered) ...[
            const SizedBox(height: 6),
            Text(
              isCorrect ? 'Doğru! 🎉 ' : 'Olsun, öğrenmek için buradayız. ',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: isCorrect ? p.income : p.destructive,
              ),
            ),
            Text(
              quiz.explanation,
              style: TextStyle(fontSize: 12, color: p.mutedForeground, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}
