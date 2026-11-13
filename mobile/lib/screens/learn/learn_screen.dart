import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_palette.dart';
import '../../state/app_state.dart';
import '../../widgets/charts.dart';
import '../../widgets/forms.dart';
import '../../widgets/ledger.dart';

class Lesson {
  const Lesson({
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
  final String level; // child | beginner | intermediate | advanced
  final bool sensitive;
}

const _lessons = <Lesson>[
  Lesson(
    id: 'kumbara',
    title: 'Kumbara nasıl büyür?',
    prompt: 'Kumbara nasıl büyür? Harçlık ve küçük hedef örnekleriyle çocuk dilinde anlat.',
    tag: 'Harçlık',
    level: 'child',
  ),
  Lesson(
    id: 'ihtiyac-istek',
    title: 'İhtiyaç mı, istek mi?',
    prompt: 'İhtiyaç ile istek arasındaki fark nedir? Atıştırmalık, oyuncak ve okul eşyası örnekleriyle çocuk dilinde anlat.',
    tag: 'Karar verme',
    level: 'child',
  ),
  Lesson(
    id: 'harclik-plani',
    title: 'Harçlık nasıl bölünür?',
    prompt: 'Harçlık nasıl bölünür? Harcama, birikim ve paylaşma kavanozları örneğiyle çocuk dilinde anlat.',
    tag: 'Planlama',
    level: 'child',
  ),
  Lesson(
    id: 'faiz',
    title: 'Faiz nedir?',
    prompt: 'Faiz nedir? Günlük hayattan basit örneklerle açıkla.',
    tag: 'Temel kavram',
    level: 'beginner',
  ),
  Lesson(
    id: 'enflasyon',
    title: 'Enflasyon nedir?',
    prompt: 'Enflasyon nedir? Aile bütçesi üzerinden anlat.',
    tag: 'Günlük hayat',
    level: 'beginner',
  ),
  Lesson(
    id: 'butce',
    title: 'Bütçe nedir?',
    prompt: 'Bütçe nedir? Zarf bütçesi örneğiyle anlat.',
    tag: 'Planlama',
    level: 'beginner',
  ),
  Lesson(
    id: 'tasarruf',
    title: 'Tasarruf nedir?',
    prompt: 'Tasarruf nedir? Küçük alışkanlıklarla nasıl başlanır anlat.',
    tag: 'Hedefler',
    level: 'beginner',
  ),
  Lesson(
    id: 'gelir-gider',
    title: 'Gelir ve gider farkı nedir?',
    prompt: 'Gelir ve gider farkı nedir? Aylık aile bütçesi üzerinden basitçe anlat.',
    tag: 'Temel bütçe',
    level: 'beginner',
  ),
  Lesson(
    id: 'acil-durum-fonu',
    title: 'Acil durum fonu nedir?',
    prompt: 'Acil durum fonu nedir? Beklenmedik tamir ve sağlık gideri örnekleriyle neden gerekli olduğunu anlat.',
    tag: 'Güvence',
    level: 'beginner',
  ),
  Lesson(
    id: 'asgari-odeme',
    title: 'Kredi kartı asgari ödeme nedir?',
    prompt: 'Kredi kartı asgari ödeme nedir? Risklerini basitçe anlat.',
    tag: 'Borç yönetimi',
    level: 'intermediate',
  ),
  Lesson(
    id: 'nakit-akisi',
    title: 'Nakit akışı nasıl okunur?',
    prompt: 'Nakit akışı nasıl okunur? Gelir, gider ve tekrarlayan ödemelerle açıkla.',
    tag: 'Analiz',
    level: 'intermediate',
  ),
  Lesson(
    id: 'abonelik-takibi',
    title: 'Abonelikleri neden takip etmeliyiz?',
    prompt: 'Abonelikleri neden takip etmeliyiz? Tekrarlayan küçük ödemelerin bütçeye etkisini örneklerle anlat.',
    tag: 'Alışkanlıklar',
    level: 'intermediate',
  ),
  Lesson(
    id: 'ekstre-okuma',
    title: 'Kredi kartı ekstresi nasıl okunur?',
    prompt: 'Kredi kartı ekstresi nasıl okunur? Dönem borcu, asgari ödeme, son ödeme tarihi ve faiz bölümlerini sade biçimde açıkla.',
    tag: 'Borç okuryazarlığı',
    level: 'intermediate',
  ),
  Lesson(
    id: 'bilesik-faiz',
    title: 'Bileşik faiz nedir?',
    prompt: 'Bileşik faiz nedir? Eğitim amaçlı, zaman içindeki büyümeyi basit sayısal örnekle anlat; belirli ürün adı veya getiri iddiası kullanma.',
    tag: 'Zaman etkisi',
    level: 'advanced',
    sensitive: true,
  ),
  Lesson(
    id: 'para-piyasasi-fonu',
    title: 'Para piyasası fonu nedir?',
    prompt: 'Para piyasası fonu nedir? Eğitim amaçlı, günlük hayattan örneklerle genel işleyişini ve risklerini anlat; belirli ürün adı veya getiri iddiası kullanma.',
    tag: 'Yatırım kavramı',
    level: 'advanced',
    sensitive: true,
  ),
  Lesson(
    id: 'risk-vade',
    title: 'Risk ve vade ilişkisi nedir?',
    prompt: 'Risk ve vade ilişkisi nedir? Eğitim amaçlı genel kavramları anlat; belirli ürün veya al-sat önerisi verme.',
    tag: 'Risk okuryazarlığı',
    level: 'advanced',
    sensitive: true,
  ),
  Lesson(
    id: 'cesitlendirme',
    title: 'Çeşitlendirme nedir?',
    prompt: 'Çeşitlendirme nedir? Eğitim amaçlı genel mantığını anlat; belirli ürün, oran veya al-sat önerisi verme.',
    tag: 'Risk yönetimi',
    level: 'advanced',
    sensitive: true,
  ),
];

class WeeklyQuestion {
  const WeeklyQuestion({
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

const _weeklyQuestions = <WeeklyQuestion>[
  WeeklyQuestion(
    id: 'faiz-yon',
    prompt: 'Para bankaya yatırıldığında faiz hangi yönde çalışır?',
    options: [
      'Mevduat sahibinin lehine — banka ekstra kazanç öder.',
      'Banka müşteriden ek ücret talep eder.',
      'Hiçbir taraf için fark yaratmaz.',
    ],
    correctIndex: 0,
    explanation: 'Mevduatta banka, paranı bir süre kullanmak için sana faiz öder. Kredi kullanırken durum tersine döner ve faizi sen ödersin.',
  ),
  WeeklyQuestion(
    id: 'enflasyon-alim-gucu',
    prompt: 'Yüksek enflasyon ortamında “alım gücü” kavramına ne olur?',
    options: ['Genelde azalır.', 'Otomatik olarak artar.', 'Etkilenmez.'],
    correctIndex: 0,
    explanation: 'Enflasyon mal ve hizmet fiyatlarını artırdığı için aynı parayla daha az şey alınır; bu da alım gücünün azaldığı anlamına gelir.',
  ),
  WeeklyQuestion(
    id: 'acil-fon-hedef',
    prompt: 'Acil durum fonu için genel olarak önerilen hedef tutar nedir?',
    options: [
      'Aylık zorunlu giderlerin 3–6 katı.',
      'Yıllık gelirin yarısı.',
      'Üç günlük market giderine eşit bir tutar.',
    ],
    correctIndex: 0,
    explanation: 'Zorunlu giderleri (kira, fatura, market, taksit) 3–6 ay karşılayacak bir tampon yaygın kullanılan eşiktir. Tek gelirli aileler üst banda yakın hedef seçer.',
  ),
  WeeklyQuestion(
    id: 'asgari-tuzak',
    prompt: 'Kredi kartında sadece asgari ödeme yapmanın olası sonucu nedir?',
    options: [
      'Kalan bakiye faizlenmeye devam eder ve borç zamanla büyüyebilir.',
      'Borç anında kapanır.',
      'Faiz oranı otomatik olarak sıfırlanır.',
    ],
    correctIndex: 0,
    explanation: 'Asgari ödeme sadece gecikmeyi önler; kalan bakiye bileşik faizle birlikte sonraki dönemlere aktarılır ve borç daha uzun sürede kapanır.',
  ),
  WeeklyQuestion(
    id: 'zarf-mantigi',
    prompt: 'Zarf bütçesi yaklaşımında “zarf” ne işe yarar?',
    options: [
      'Her gider kategorisine ay başından önceden bir üst limit ayırır.',
      'Banka dekontlarını saklamak için kullanılır.',
      'Yatırım enstrümanlarının sınıflandırılmasıdır.',
    ],
    correctIndex: 0,
    explanation: 'Market, fatura, ulaşım gibi her kategoriye ay başından önceden limit konur; ay içinde harcama bu zarflar içinde tutulmaya çalışılır.',
  ),
  WeeklyQuestion(
    id: 'bilesik-faiz',
    prompt: 'Bileşik faizde “faizin faizi” ne anlama gelir?',
    options: [
      'Önceki dönemin faizi yeni anaparaya eklenir ve sonraki faiz onun üzerinden hesaplanır.',
      'Bankaya iki kat komisyon ödenir.',
      'Faiz oranı her yıl yarıya iner.',
    ],
    correctIndex: 0,
    explanation: 'Anapara × (1 + faiz oranı) ^ dönem sayısı formülü, her dönem kazanılan faizin bir sonraki dönem anaparaya katılması anlamına gelir.',
  ),
  WeeklyQuestion(
    id: 'abonelik-yillik',
    prompt:
        'Aylık 230 ₺ olan bir aboneliğin yıllık etkisi yaklaşık ne kadardır?',
    options: ['Yaklaşık 2.760 ₺.', 'Yaklaşık 460 ₺.', 'Yaklaşık 11.500 ₺.'],
    correctIndex: 0,
    explanation: '230 ₺ × 12 ay ≈ 2.760 ₺. Küçük tutarların yıllığa çevrilmesi gerçek bütçe etkisini netleştirir.',
  ),
  WeeklyQuestion(
    id: 'ihtiyac-istek',
    prompt: 'Karar verirken “ihtiyaç” ve “istek” farkı neden önemlidir?',
    options: [
      'Önce ihtiyaçlar karşılanır; istekler bütçe ve hedefe göre ertelenebilir.',
      'İhtiyaçlar istekten daima daha pahalıdır.',
      'Aralarında pratik bir fark yoktur.',
    ],
    correctIndex: 0,
    explanation: 'İhtiyaçlar (kira, market, fatura) önceliklendirilir. İstekler (eğlence, yükseltme) bütçe ve birikim hedefiyle dengelenerek planlanır.',
  ),
  WeeklyQuestion(
    id: 'tasarruf-onsira',
    prompt: 'Tasarrufu sürdürülebilir kılmak için yaygın olarak önerilen “önce ayır, sonra harca” yaklaşımının özü nedir?',
    options: [
      'Maaş gelir gelmez belirli bir oranı otomatik olarak ayrı bir hesaba aktarmak.',
      'Ay sonunda kalan tutarı biriktirmek.',
      'Birikimi tamamen ihtimale bırakmak.',
    ],
    correctIndex: 0,
    explanation: 'Otomatik talimat ile maaş günü tasarruf hesabına aktarım yapmak; harcama eğiliminin geliri tamamen tüketmesini engeller.',
  ),
  WeeklyQuestion(
    id: 'ekstre-son-odeme',
    prompt: 'Kredi kartı ekstresinde “son ödeme tarihi” neyi gösterir?',
    options: [
      'Faiz veya gecikme cezası doğmadan ödeme yapılması gereken son günü.',
      'Kartın ilk kullanıldığı tarihi.',
      'Banka şubesinin kapanış tarihini.',
    ],
    correctIndex: 0,
    explanation: 'Son ödeme tarihinden önce yapılan ödeme gecikme cezası veya faiz oluşturmaz. Bu tarih genelde ekstre tarihinden 10 gün sonra olur.',
  ),
];

class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key, required this.onOpenChat});

  final VoidCallback onOpenChat;

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  String _level = 'beginner';
  final _topic = TextEditingController();
  final _duration = TextEditingController(text: '5');
  String _customLevel = 'beginner';
  bool _examples = true;
  bool _quiz = true;
  bool _visual = false;
  int? _quizAnswer;
  bool _quizLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadQuiz();
  }

  @override
  void dispose() {
    _topic.dispose();
    _duration.dispose();
    super.dispose();
  }

  String get _weekId {
    final now = DateTime.now();
    final target = DateTime.utc(now.year, now.month, now.day);
    final dayNumber = (target.weekday + 6) % 7;
    final thursday = target.add(Duration(days: 3 - dayNumber));
    final firstThursday = DateTime.utc(thursday.year, 1, 4);
    final week =
        1 +
        (((thursday.difference(firstThursday).inDays -
                    3 +
                    ((firstThursday.weekday + 6) % 7)) /
                7)
            .round());
    return '${thursday.year}-W${week.toString().padLeft(2, '0')}';
  }

  WeeklyQuestion get _question {
    final match = RegExp(r'W(\d{1,2})').firstMatch(_weekId);
    final week = int.tryParse(match?.group(1) ?? '1') ?? 1;
    return _weeklyQuestions[(week - 1) % _weeklyQuestions.length];
  }

  Future<void> _loadQuiz() async {
    final prefs = await SharedPreferences.getInstance();
    final storedWeek = prefs.getString('cuzdan.weeklyQuiz.week');
    final storedAnswer = prefs.getInt('cuzdan.weeklyQuiz.answer');
    if (!mounted) return;
    setState(() {
      _quizAnswer = storedWeek == _weekId ? storedAnswer : null;
      _quizLoaded = true;
    });
  }

  Future<void> _answerQuiz(int index) async {
    if (_quizAnswer != null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cuzdan.weeklyQuiz.week', _weekId);
    await prefs.setInt('cuzdan.weeklyQuiz.answer', index);
    if (!mounted) return;
    setState(() => _quizAnswer = index);
  }

  void _startLesson(Lesson lesson, {bool visual = false}) {
    final state = context.read<AppState>();
    state.markLessonStarted(lesson.id);
    final suffix = visual ? ' Görsel olarak da anlat.' : '';
    state.setPendingChat(
      PendingChat(
        message:
            '${lesson.prompt} Bu bir ders anlatımıdır; ürün seçimi veya getiri iddiası yapma.$suffix',
        source: 'learn',
        title: lesson.title,
        createdAt: DateTime.now(),
      ),
    );
    widget.onOpenChat();
  }

  void _startCustomLesson() {
    final topic = _topic.text.trim();
    if (topic.length < 2) {
      showAppSnack(context, 'Ders konusunu yazar mısın?');
      return;
    }
    final duration = int.tryParse(_duration.text) ?? 5;
    final state = context.read<AppState>();
    state.setPendingChat(
      PendingChat(
        message:
            'Özel ders oluştur | Konu: $topic | Seviye: ${_levelLabel(_customLevel)} | '
            'Süre: ${duration.clamp(3, 12)} dk | Örnekler: ${_examples ? 'evet' : 'hayır'} | '
            'Mini quiz: ${_quiz ? 'evet' : 'hayır'} | Görsel: ${_visual ? 'evet' : 'hayır'}',
        source: 'learn',
        title: topic,
        createdAt: DateTime.now(),
      ),
    );
    widget.onOpenChat();
  }

  String _levelLabel(String level) {
    switch (level) {
      case 'child':
        return 'Çocuk';
      case 'intermediate':
        return 'Orta';
      case 'advanced':
        return 'İleri';
      default:
        return 'Başlangıç';
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final palette = AppPalette.of(context);
    final started = state.startedLessons;
    final startedCount = _lessons
        .where((lesson) => started.contains(lesson.id))
        .length;
    final progress = _lessons.isEmpty ? 0.0 : startedCount / _lessons.length;
    final nextLesson = _lessons
        .where((lesson) => !started.contains(lesson.id))
        .firstOrNull;
    final activeLessons = _lessons
        .where((lesson) => lesson.level == _level)
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Finans Okulu')),
      body: LedgerBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
          children: [
            const StampLabel('Finans Okulu', icon: Icons.menu_book_outlined),
            const SizedBox(height: 8),
            Text(
              'Seviyene göre ders seç, sohbette başlat.',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            _buildWeeklyQuiz(),
            const SizedBox(height: 12),
            LedgerSheet(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeader(
                    eyebrow: 'İlerleme',
                    title: 'Başlanan dersler',
                    trailing: StatusPill(
                      label: '%${(progress * 100).round()}',
                      color: palette.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ProgressTrack(value: progress, color: palette.primary),
                  const SizedBox(height: 6),
                  Text(
                    '$startedCount/${_lessons.length} ders başlatıldı.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (nextLesson != null)
                    Text(
                      'Sıradaki ders: ${nextLesson.title}',
                      style: Theme.of(context).textTheme.labelSmall,
                    )
                  else
                    Text(
                      'Tüm dersler başlatıldı.',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _buildCustomLessonForm(),
            const SizedBox(height: 14),
            SectionHeader(
              eyebrow: 'Ders kataloğu',
              title: 'Seviyene göre dersler',
            ),
            const SizedBox(height: 8),
            SegmentedToggle(
              options: const ['Çocuk', 'Başlangıç', 'Orta', 'İleri'],
              value: _levelLabel(_level),
              onChanged: (value) => setState(() {
                _level = value == 'Çocuk'
                    ? 'child'
                    : value == 'Orta'
                    ? 'intermediate'
                    : value == 'İleri'
                    ? 'advanced'
                    : 'beginner';
              }),
              compact: true,
            ),
            const SizedBox(height: 10),
            ...activeLessons.map(
              (lesson) => _LessonCard(
                lesson: lesson,
                started: started.contains(lesson.id),
                onStart: () => _startLesson(lesson),
                onVisual: () => _startLesson(lesson, visual: true),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Dersler eğitim amaçlıdır; belirli ürün, getiri veya al-sat önerisi içermez.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: palette.mutedForeground),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeeklyQuiz() {
    final palette = AppPalette.of(context);
    final question = _question;
    final answered = _quizAnswer;
    final correct = answered == question.correctIndex;
    return LedgerSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            eyebrow: 'Haftalık mini quiz',
            title: 'Bu haftanın sorusu',
            trailing: StatusPill(label: _weekId, color: palette.accent),
          ),
          const SizedBox(height: 8),
          Text(question.prompt, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          ...question.options.asMap().entries.map((entry) {
            final index = entry.key;
            final selected = answered == index;
            final isCorrect = index == question.correctIndex;
            final color = answered == null
                ? palette.border
                : isCorrect
                ? palette.savings
                : selected
                ? palette.destructive
                : palette.border;
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: answered == null ? () => _answerQuiz(index) : null,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: answered == null
                        ? palette.card
                        : color.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: color),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        answered == null
                            ? Icons.help_outline
                            : isCorrect
                            ? Icons.check_circle_outline
                            : selected
                            ? Icons.cancel_outlined
                            : Icons.circle_outlined,
                        size: 16,
                        color: answered == null
                            ? palette.mutedForeground
                            : color,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          entry.value,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          if (answered != null) ...[
            const SizedBox(height: 4),
            Text(
              correct ? 'Doğru cevap.' : 'Bir sonraki haftaya not.',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: correct ? palette.savings : palette.warning,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              question.explanation,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Sonraki soru pazartesi yenilenir; bu hafta için yanıt kaydedildi.',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
          if (!_quizLoaded)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: LinearProgressIndicator(minHeight: 2),
            ),
        ],
      ),
    );
  }

  Widget _buildCustomLessonForm() {
    return FormCard(
      title: 'Özel ders iste',
      subtitle: 'Konu, seviye ve süreyi seç; koç sohbette ders hazırlasın.',
      icon: Icons.auto_awesome,
      children: [
        AppTextField(
          controller: _topic,
          label: 'Konu',
          hint: 'Örn. abonelik bütçesi',
          maxLength: 90,
        ),
        const FieldGap(),
        Row(
          children: [
            Expanded(
              child: AppTextField(
                controller: _duration,
                label: 'Süre (dk)',
                keyboardType: TextInputType.number,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _customLevel,
                decoration: const InputDecoration(labelText: 'Seviye'),
                items: const [
                  DropdownMenuItem(value: 'child', child: Text('Çocuk')),
                  DropdownMenuItem(value: 'beginner', child: Text('Başlangıç')),
                  DropdownMenuItem(value: 'intermediate', child: Text('Orta')),
                  DropdownMenuItem(value: 'advanced', child: Text('İleri')),
                ],
                onChanged: (value) =>
                    setState(() => _customLevel = value ?? 'beginner'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('Örnekli'),
          value: _examples,
          onChanged: (value) => setState(() => _examples = value),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('Mini quiz'),
          value: _quiz,
          onChanged: (value) => setState(() => _quiz = value),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('Görsel'),
          value: _visual,
          onChanged: (value) => setState(() => _visual = value),
        ),
        const SizedBox(height: 6),
        PrimaryButton(
          label: 'Sohbette özel ders oluştur',
          icon: Icons.auto_awesome,
          onPressed: _startCustomLesson,
        ),
      ],
    );
  }
}

class _LessonCard extends StatelessWidget {
  const _LessonCard({
    required this.lesson,
    required this.started,
    required this.onStart,
    required this.onVisual,
  });

  final Lesson lesson;
  final bool started;
  final VoidCallback onStart;
  final VoidCallback onVisual;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StatusPill(label: lesson.tag, color: palette.accent),
              const Spacer(),
              if (started)
                Icon(Icons.check_circle, size: 16, color: palette.savings),
            ],
          ),
          const SizedBox(height: 6),
          Text(lesson.title, style: Theme.of(context).textTheme.titleSmall),
          if (lesson.sensitive) ...[
            const SizedBox(height: 2),
            Text(
              'Eğitim amaçlıdır; ürün veya getiri önerisi içermez.',
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: palette.mutedForeground, fontSize: 9.5),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onStart,
                  icon: const Icon(Icons.chat_bubble_outline, size: 15),
                  label: const Text('Sohbette anlat'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Görselle anlat',
                onPressed: onVisual,
                icon: const Icon(Icons.image_outlined, size: 19),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
