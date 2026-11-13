import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../widgets/ledger_widgets.dart';

class _LessonItem {
  const _LessonItem({
    required this.id,
    required this.title,
    required this.prompt,
    required this.tag,
    required this.level,
    this.sensitive = false,
  });

  final String id;
  final String title;
  final String prompt;
  final String tag;
  final FinanceLevel level;
  final bool sensitive;
}

const List<_LessonItem> _lessons = <_LessonItem>[
  _LessonItem(
    id: 'kumbara',
    title: 'Kumbara nasıl büyür?',
    prompt:
        'Kumbara nasıl büyür? Harçlık ve küçük hedef örnekleriyle çocuk dilinde anlat.',
    tag: 'Harçlık',
    level: FinanceLevel.child,
  ),
  _LessonItem(
    id: 'ihtiyac-istek',
    title: 'İhtiyaç mı, istek mi?',
    prompt:
        'İhtiyaç ile istek arasındaki fark nedir? Atıştırmalık, oyuncak ve okul eşyası örnekleriyle çocuk dilinde anlat.',
    tag: 'Karar verme',
    level: FinanceLevel.child,
  ),
  _LessonItem(
    id: 'harclik-plani',
    title: 'Harçlık nasıl bölünür?',
    prompt:
        'Harçlık nasıl bölünür? Harcama, birikim ve paylaşma kavanozları örneğiyle çocuk dilinde anlat.',
    tag: 'Planlama',
    level: FinanceLevel.child,
  ),
  _LessonItem(
    id: 'faiz',
    title: 'Faiz nedir?',
    prompt: 'Faiz nedir? Günlük hayattan basit örneklerle açıkla.',
    tag: 'Temel kavram',
    level: FinanceLevel.beginner,
  ),
  _LessonItem(
    id: 'enflasyon',
    title: 'Enflasyon nedir?',
    prompt: 'Enflasyon nedir? Aile bütçesi üzerinden anlat.',
    tag: 'Günlük hayat',
    level: FinanceLevel.beginner,
  ),
  _LessonItem(
    id: 'butce',
    title: 'Bütçe nedir?',
    prompt: 'Bütçe nedir? Zarf bütçesi örneğiyle anlat.',
    tag: 'Planlama',
    level: FinanceLevel.beginner,
  ),
  _LessonItem(
    id: 'tasarruf',
    title: 'Tasarruf nedir?',
    prompt: 'Tasarruf nedir? Küçük alışkanlıklarla nasıl başlanır anlat.',
    tag: 'Hedefler',
    level: FinanceLevel.beginner,
  ),
  _LessonItem(
    id: 'gelir-gider',
    title: 'Gelir ve gider farkı nedir?',
    prompt:
        'Gelir ve gider farkı nedir? Aylık aile bütçesi üzerinden basitçe anlat.',
    tag: 'Temel bütçe',
    level: FinanceLevel.beginner,
  ),
  _LessonItem(
    id: 'acil-durum-fonu',
    title: 'Acil durum fonu nedir?',
    prompt:
        'Acil durum fonu nedir? Beklenmedik tamir ve sağlık gideri örnekleriyle neden gerekli olduğunu anlat.',
    tag: 'Güvence',
    level: FinanceLevel.beginner,
  ),
  _LessonItem(
    id: 'asgari-odeme',
    title: 'Kredi kartı asgari ödeme nedir?',
    prompt: 'Kredi kartı asgari ödeme nedir? Risklerini basitçe anlat.',
    tag: 'Borç yönetimi',
    level: FinanceLevel.intermediate,
  ),
  _LessonItem(
    id: 'nakit-akisi',
    title: 'Nakit akışı nasıl okunur?',
    prompt:
        'Nakit akışı nasıl okunur? Gelir, gider ve tekrarlayan ödemelerle açıkla.',
    tag: 'Analiz',
    level: FinanceLevel.intermediate,
  ),
  _LessonItem(
    id: 'abonelik-takibi',
    title: 'Abonelikleri neden takip etmeliyiz?',
    prompt:
        'Abonelikleri neden takip etmeliyiz? Tekrarlayan küçük ödemelerin bütçeye etkisini örneklerle anlat.',
    tag: 'Alışkanlıklar',
    level: FinanceLevel.intermediate,
  ),
  _LessonItem(
    id: 'ekstre-okuma',
    title: 'Kredi kartı ekstresi nasıl okunur?',
    prompt:
        'Kredi kartı ekstresi nasıl okunur? Dönem borcu, asgari ödeme, son ödeme tarihi ve faiz bölümlerini sade biçimde açıkla.',
    tag: 'Borç okuryazarlığı',
    level: FinanceLevel.intermediate,
  ),
  _LessonItem(
    id: 'bilesik-faiz',
    title: 'Bileşik faiz nedir?',
    prompt:
        'Bileşik faiz nedir? Eğitim amaçlı, zaman içindeki büyümeyi basit sayısal örnekle anlat; belirli ürün adı veya getiri iddiası kullanma.',
    tag: 'Zaman etkisi',
    level: FinanceLevel.advanced,
    sensitive: true,
  ),
  _LessonItem(
    id: 'para-piyasasi-fonu',
    title: 'Para piyasası fonu nedir?',
    prompt:
        'Para piyasası fonu nedir? Eğitim amaçlı, günlük hayattan örneklerle genel işleyişini ve risklerini anlat; belirli ürün adı veya getiri iddiası kullanma.',
    tag: 'Yatırım kavramı',
    level: FinanceLevel.advanced,
    sensitive: true,
  ),
  _LessonItem(
    id: 'risk-vade',
    title: 'Risk ve vade ilişkisi nedir?',
    prompt:
        'Risk ve vade ilişkisi nedir? Eğitim amaçlı genel kavramları anlat; belirli ürün veya al-sat önerisi verme.',
    tag: 'Risk okuryazarlığı',
    level: FinanceLevel.advanced,
    sensitive: true,
  ),
  _LessonItem(
    id: 'cesitlendirme',
    title: 'Çeşitlendirme nedir?',
    prompt:
        'Çeşitlendirme nedir? Eğitim amaçlı genel mantığını anlat; belirli ürün, oran veya al-sat önerisi verme.',
    tag: 'Risk yönetimi',
    level: FinanceLevel.advanced,
    sensitive: true,
  ),
];

class _WeeklyQuestion {
  const _WeeklyQuestion({
    required this.id,
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.explanation,
  });

  final String id;
  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String explanation;
}

const List<_WeeklyQuestion> _weeklyQuestions = <_WeeklyQuestion>[
  _WeeklyQuestion(
    id: 'faiz-yon',
    prompt: 'Para bankaya yatırıldığında faiz hangi yönde çalışır?',
    options: <String>[
      'Mevduat sahibinin lehine — banka ekstra kazanç öder.',
      'Banka müşteriden ek ücret talep eder.',
      'Hiçbir taraf için fark yaratmaz.',
    ],
    correctIndex: 0,
    explanation:
        'Mevduatta banka, paranı bir süre kullanmak için sana faiz öder. Kredi kullanırken durum tersine döner ve faizi sen ödersin.',
  ),
  _WeeklyQuestion(
    id: 'enflasyon-alim-gucu',
    prompt: 'Yüksek enflasyon ortamında \'alım gücü\' kavramına ne olur?',
    options: <String>[
      'Genelde azalır.',
      'Otomatik olarak artar.',
      'Etkilenmez.',
    ],
    correctIndex: 0,
    explanation:
        'Enflasyon mal ve hizmet fiyatlarını artırdığı için aynı parayla daha az şey alınır; bu da alım gücünün azaldığı anlamına gelir.',
  ),
  _WeeklyQuestion(
    id: 'acil-fon-hedef',
    prompt: 'Acil durum fonu için genel olarak önerilen hedef tutar nedir?',
    options: <String>[
      'Aylık zorunlu giderlerin 3–6 katı.',
      'Yıllık gelirin yarısı.',
      'Üç günlük market giderine eşit bir tutar.',
    ],
    correctIndex: 0,
    explanation:
        'Zorunlu giderleri (kira, fatura, market, taksit) 3–6 ay karşılayacak bir tampon yaygın kullanılan eşiktir.',
  ),
  _WeeklyQuestion(
    id: 'asgari-tuzak',
    prompt: 'Kredi kartında sadece asgari ödeme yapmanın olası sonucu nedir?',
    options: <String>[
      'Kalan bakiye faizlenmeye devam eder ve borç zamanla büyüyebilir.',
      'Borç anında kapanır.',
      'Faiz oranı otomatik olarak sıfırlanır.',
    ],
    correctIndex: 0,
    explanation:
        'Asgari ödeme sadece gecikmeyi önler; kalan bakiye bileşik faizle birlikte sonraki dönemlere aktarılır.',
  ),
  _WeeklyQuestion(
    id: 'zarf-mantigi',
    prompt: 'Zarf bütçesi yaklaşımında \'zarf\' ne işe yarar?',
    options: <String>[
      'Her gider kategorisine ay başından önceden bir üst limit ayırır.',
      'Banka dekontlarını saklamak için kullanılır.',
      'Yatırım enstrümanlarının sınıflandırılmasıdır.',
    ],
    correctIndex: 0,
    explanation:
        'Market, fatura, ulaşım gibi her kategoriye ay başından önceden limit konur; ay içinde harcama bu zarflar içinde tutulmaya çalışılır.',
  ),
];

class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key});

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  FinanceLevel _activeLevel = FinanceLevel.beginner;
  bool _initializedLevel = false;

  // Custom lesson form
  final TextEditingController _customTopicCtrl = TextEditingController();
  final TextEditingController _customDurationCtrl =
      TextEditingController(text: '5');
  FinanceLevel _customLevel = FinanceLevel.beginner;
  bool _customExamples = true;
  bool _customQuiz = true;
  bool _customVisual = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedLevel) {
      final appState = AppStateScope.of(context);
      if (appState.isKid) {
        _activeLevel = FinanceLevel.child;
        _customLevel = FinanceLevel.child;
      }
      _initializedLevel = true;
    }
  }

  @override
  void dispose() {
    _customTopicCtrl.dispose();
    _customDurationCtrl.dispose();
    super.dispose();
  }

  void _startPredefinedLesson(_LessonItem lesson, {required bool visual}) {
    final appState = AppStateScope.of(context);
    appState.markLessonStarted(lesson.id);
    final suffix = visual ? ' Görsel olarak da anlat.' : '';
    final prompt =
        '${lesson.prompt} Bu bir ders anlatımıdır; ürün seçimi veya getiri iddiası yapma.$suffix';
    appState.handoffToCoach(
      message: prompt,
      source: 'learn',
      title: lesson.title,
      startNew: true,
    );
  }

  void _startCustomLesson() {
    final topic = _customTopicCtrl.text.trim();
    if (topic.isEmpty) return;
    final appState = AppStateScope.of(context);
    final duration =
        (int.tryParse(_customDurationCtrl.text.trim()) ?? 5).clamp(3, 12);
    final message = <String>[
      'Özel ders oluştur',
      'Konu: $topic',
      'Seviye: ${_customLevel.value}',
      'Süre: $duration',
      'Örnekler: ${_customExamples ? 'evet' : 'hayır'}',
      'Mini quiz: ${_customQuiz ? 'evet' : 'hayır'}',
      'Görsel: ${_customVisual ? 'evet' : 'hayır'}',
    ].join(' | ');

    appState.handoffToCoach(
      message: message,
      source: 'learn',
      title: '$topic: özel ders',
      startNew: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final palette = LedgerPalette.of(context);
    final startedCount = _lessons
        .where((l) => appState.startedLessonIds.contains(l.id))
        .length;
    final progressPercent = ((startedCount / _lessons.length) * 100).round();
    final nextLesson = _lessons
        .where((l) => !appState.startedLessonIds.contains(l.id))
        .firstOrNull;
    final activeLessons =
        _lessons.where((l) => l.level == _activeLevel).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: <Widget>[
        _WeeklyQuizWidget(appState: appState),
        const SizedBox(height: 16),

        // Finans Okulu Hero + Progress
        LedgerSheet(
          showBinderHoles: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const StampLabel(
                text: 'Finans Okulu',
                icon: Icons.school_outlined,
              ),
              const SizedBox(height: 10),
              const Text(
                'Seviyene göre ders seç, sohbette başlat',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Dersler kontrollü başlıklardan başlar; koç cevabı sohbet ekranında üretir. Belirli ürün seçimi ve getiri iddiası yoktur.',
                style: TextStyle(
                  color: palette.mutedForeground,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.primary.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: palette.primary.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        const SectionEyebrow('Başlanan dersler'),
                        Text(
                          '%$progressPercent ($startedCount/${_lessons.length})',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    LedgerProgressBar(percent: progressPercent),
                    const SizedBox(height: 6),
                    Text(
                      nextLesson != null
                          ? 'Sıradaki ders: ${nextLesson.title}'
                          : 'Tüm dersler başlatıldı!',
                      style: TextStyle(
                        color: palette.mutedForeground,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Custom Lesson Builder
        const SizedBox(height: 16),
        ReceiptTape(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const StampLabel(
                text: 'Özel ders · Kendi konunu koça ver',
                icon: Icons.auto_awesome,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _customTopicCtrl,
                maxLength: 90,
                decoration: const InputDecoration(
                  labelText: 'Konu',
                  hintText:
                      'Örn. abonelik bütçesi, acil durum fonu, ihtiyaç-istek',
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: DropdownButtonFormField<FinanceLevel>(
                      initialValue: _customLevel,
                      decoration: const InputDecoration(labelText: 'Seviye'),
                      items: FinanceLevel.values
                          .map(
                            (lvl) => DropdownMenuItem<FinanceLevel>(
                              value: lvl,
                              child: Text(lvl.labelTR),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _customLevel = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 110,
                    child: TextField(
                      controller: _customDurationCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Süre (dk)',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  FilterChip(
                    label: const Text('Örnekli'),
                    selected: _customExamples,
                    onSelected: (v) => setState(() => _customExamples = v),
                  ),
                  FilterChip(
                    label: const Text('Mini quiz'),
                    selected: _customQuiz,
                    onSelected: (v) => setState(() => _customQuiz = v),
                  ),
                  FilterChip(
                    label: const Text('Görsel'),
                    selected: _customVisual,
                    onSelected: (v) => setState(() => _customVisual = v),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _startCustomLesson,
                icon: const Icon(Icons.chat_outlined, size: 17),
                label: const Text('Sohbette özel ders oluştur'),
              ),
            ],
          ),
        ),

        // Level filter tabs
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final level in const <FinanceLevel>[
              FinanceLevel.child,
              FinanceLevel.beginner,
              FinanceLevel.intermediate,
              FinanceLevel.advanced,
            ])
              ChoiceChip(
                label: Text(
                  level == FinanceLevel.child ? 'Çocuk' : level.labelTR,
                ),
                selected: _activeLevel == level,
                onSelected: (_) => setState(() => _activeLevel = level),
              ),
          ],
        ),

        // Active lessons cards
        const SizedBox(height: 12),
        ...activeLessons.map((lesson) {
          final isStarted = appState.startedLessonIds.contains(lesson.id);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: LedgerSheet(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      SectionEyebrow(lesson.tag),
                      Icon(
                        isStarted
                            ? Icons.check_circle
                            : Icons.menu_book_outlined,
                        size: 18,
                        color: palette.primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    lesson.title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (lesson.sensitive) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      'Eğitim amaçlıdır; ürün veya getiri önerisi içermez.',
                      style: TextStyle(
                        color: palette.mutedForeground,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      ElevatedButton.icon(
                        onPressed: () =>
                            _startPredefinedLesson(lesson, visual: false),
                        icon: const Icon(Icons.chat_bubble_outline, size: 16),
                        label: const Text('Sohbette anlat'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _startPredefinedLesson(lesson, visual: true),
                        icon: const Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 16,
                        ),
                        label: const Text('Görselle anlat'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _WeeklyQuizWidget extends StatelessWidget {
  const _WeeklyQuizWidget({required this.appState});
  final AppState appState;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    final weekId = getIsoWeekId(DateTime.now());
    final weekNumMatch = RegExp(r'W(\d{1,2})').firstMatch(weekId);
    final weekIndex =
        weekNumMatch != null ? (int.tryParse(weekNumMatch.group(1)!) ?? 0) : 0;
    final question = _weeklyQuestions[weekIndex % _weeklyQuestions.length];

    final stored = appState.weeklyQuizStored;
    final selectedIndex =
        stored != null && stored['weekId'] == weekId && stored['answeredIndex'] is int
            ? stored['answeredIndex'] as int
            : null;
    final isAnswered = selectedIndex != null;
    final isCorrect = selectedIndex == question.correctIndex;

    return ReceiptTape(
      highlighted: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              const StampLabel(
                text: 'Bu hafta sorusu',
                icon: Icons.help_outline,
              ),
              Text(
                weekId,
                style: TextStyle(
                  color: palette.mutedForeground,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            question.prompt,
            style: const TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w900,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 10),
          ...List<Widget>.generate(question.options.length, (index) {
            final option = question.options[index];
            final isThisSelected = selectedIndex == index;
            final isThisCorrect = index == question.correctIndex;
            final highlightCorrect = isAnswered && isThisCorrect;
            final highlightWrong =
                isAnswered && isThisSelected && !isThisCorrect;

            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: isAnswered
                    ? null
                    : () => appState.saveWeeklyQuizAnswer(
                          weekId: weekId,
                          answeredIndex: index,
                          correct: index == question.correctIndex,
                        ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: highlightCorrect
                        ? palette.primary.withValues(alpha: 0.14)
                        : highlightWrong
                            ? palette.destructive.withValues(alpha: 0.12)
                            : palette.background.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: highlightCorrect
                          ? palette.primary
                          : highlightWrong
                              ? palette.destructive
                              : palette.border,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          option,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (highlightCorrect)
                        Icon(Icons.check_circle, size: 17, color: palette.primary)
                      else if (highlightWrong)
                        Icon(Icons.cancel, size: 17, color: palette.destructive),
                    ],
                  ),
                ),
              ),
            );
          }),
          if (isAnswered) ...<Widget>[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: (isCorrect ? palette.primary : palette.destructive)
                    .withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    isCorrect ? 'Doğru cevap!' : 'Bir sonraki haftaya not:',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    question.explanation,
                    style: TextStyle(
                      color: palette.mutedForeground,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
