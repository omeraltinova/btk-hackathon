// Financial Literacy School (`Finans Okulu`) mirroring
// `FinancialLessonsClient.tsx` + `WeeklyQuizCard.tsx` (10 rotating weekly
// questions + 17 curated lessons + custom lesson builder + P7 guardrails).

import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../widgets/ledger_primitives.dart';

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

const List<_WeeklyQuestion> _kWeeklyQuestions = <_WeeklyQuestion>[
  _WeeklyQuestion(
    id: 'faiz-yon',
    prompt: 'Para bankaya yatırıldığında faiz hangi yönde çalışır?',
    options: <String>[
      'Mevduat sahibinin lehine — banka ekstra kazanç öder.',
      'Banka müşteriden ek ücret talep eder.',
      'Hiçbir taraf için fark yaratmaz.',
    ],
    correctIndex: 0,
    explanation: 'Mevduatta banka, paranı bir süre kullanmak için sana faiz öder. Kredi kullanırken durum tersine döner ve faizi sen ödersin.',
  ),
  _WeeklyQuestion(
    id: 'enflasyon-alim-gucu',
    prompt: "Yüksek enflasyon ortamında 'alım gücü' kavramına ne olur?",
    options: <String>[
      'Genelde azalır.',
      'Otomatik olarak artar.',
      'Etkilenmez.',
    ],
    correctIndex: 0,
    explanation: 'Enflasyon mal ve hizmet fiyatlarını artırdığı için aynı parayla daha az şey alınır; bu da alım gücünün azaldığı anlamına gelir.',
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
    explanation: 'Zorunlu giderleri (kira, fatura, market, taksit) 3–6 ay karşılayacak bir tampon yaygın kullanılan eşiktir. Tek gelirli aileler üst banda yakın hedef seçer.',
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
    explanation: 'Asgari ödeme sadece gecikmeyi önler; kalan bakiye bileşik faizle birlikte sonraki dönemlere aktarılır ve borç daha uzun sürede kapanır.',
  ),
  _WeeklyQuestion(
    id: 'zarf-mantigi',
    prompt: "Zarf bütçesi yaklaşımında 'zarf' ne işe yarar?",
    options: <String>[
      'Her gider kategorisine ay başından önceden bir üst limit ayırır.',
      'Banka dekontlarını saklamak için kullanılır.',
      'Yatırım enstrümanlarının sınıflandırılmasıdır.',
    ],
    correctIndex: 0,
    explanation: 'Market, fatura, ulaşım gibi her kategoriye ay başından önceden limit konur; ay içinde harcama bu zarflar içinde tutulmaya çalışılır.',
  ),
  _WeeklyQuestion(
    id: 'bilesik-faiz',
    prompt: "Bileşik faizde 'faizin faizi' ne anlama gelir?",
    options: <String>[
      'Önceki dönemin faizi yeni anaparaya eklenir ve sonraki faiz onun üzerinden hesaplanır.',
      'Bankaya iki kat komisyon ödenir.',
      'Faiz oranı her yıl yarıya iner.',
    ],
    correctIndex: 0,
    explanation: 'Anapara × (1 + faiz oranı) ^ dönem sayısı formülü, her dönem kazanılan faizin bir sonraki dönem anaparaya katılması anlamına gelir.',
  ),
  _WeeklyQuestion(
    id: 'abonelik-yillik',
    prompt:
        'Aylık 230 ₺ olan bir aboneliğin yıllık etkisi yaklaşık ne kadardır?',
    options: <String>[
      'Yaklaşık 2.760 ₺.',
      'Yaklaşık 460 ₺.',
      'Yaklaşık 11.500 ₺.',
    ],
    correctIndex: 0,
    explanation: '230 ₺ × 12 ay ≈ 2.760 ₺. Küçük tutarların yıllığa çevrilmesi gerçek bütçe etkisini netleştirir.',
  ),
  _WeeklyQuestion(
    id: 'ihtiyac-istek',
    prompt: "Karar verirken 'ihtiyaç' ve 'istek' farkı neden önemlidir?",
    options: <String>[
      'Önce ihtiyaçlar karşılanır; istekler bütçe ve hedefe göre ertelenebilir.',
      'İhtiyaçlar istekten daima daha pahalıdır.',
      'Aralarında pratik bir fark yoktur.',
    ],
    correctIndex: 0,
    explanation: 'İhtiyaçlar (kira, market, fatura) önceliklendirilir. İstekler (eğlence, yükseltme) bütçe ve birikim hedefiyle dengelenerek planlanır.',
  ),
  _WeeklyQuestion(
    id: 'tasarruf-onsira',
    prompt: "Tasarrufu sürdürülebilir kılmak için yaygın olarak önerilen 'önce ayır, sonra harca' yaklaşımının özü nedir?",
    options: <String>[
      'Maaş gelir gelmez belirli bir oranı otomatik olarak ayrı bir hesaba aktarmak.',
      'Ay sonunda kalan tutarı biriktirmek.',
      'Birikimi tamamen ihtimale bırakmak.',
    ],
    correctIndex: 0,
    explanation: 'Otomatik talimat ile maaş günü tasarruf hesabına aktarım yapmak; harcama eğiliminin geliri tamamen tüketmesini engeller.',
  ),
  _WeeklyQuestion(
    id: 'ekstre-son-odeme',
    prompt: "Kredi kartı ekstresinde 'son ödeme tarihi' neyi gösterir?",
    options: <String>[
      'Faiz veya gecikme cezası doğmadan ödeme yapılması gereken son günü.',
      'Kartın ilk kullanıldığı tarihi.',
      'Banka şubesinin kapanış tarihini.',
    ],
    correctIndex: 0,
    explanation: 'Son ödeme tarihinden önce yapılan ödeme gecikme cezası veya faiz oluşturmaz. Bu tarih genelde ekstre tarihinden 10 gün sonra olur.',
  ),
];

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
  final String level; // 'child' | 'beginner' | 'intermediate' | 'advanced'
  final bool sensitive;
}

const Map<String, String> _kLessonLevels = <String, String>{
  'child': 'Çocuk',
  'beginner': 'Başlangıç',
  'intermediate': 'Orta',
  'advanced': 'İleri',
};

const List<_LessonItem> _kLessons = <_LessonItem>[
  _LessonItem(
    id: 'kumbara',
    title: 'Kumbara nasıl büyür?',
    prompt: 'Kumbara nasıl büyür? Harçlık ve küçük hedef örnekleriyle çocuk dilinde anlat.',
    tag: 'Harçlık',
    level: 'child',
  ),
  _LessonItem(
    id: 'ihtiyac-istek',
    title: 'İhtiyaç mı, istek mi?',
    prompt: 'İhtiyaç ile istek arasındaki fark nedir? Atıştırmalık, oyuncak ve okul eşyası örnekleriyle çocuk dilinde anlat.',
    tag: 'Karar verme',
    level: 'child',
  ),
  _LessonItem(
    id: 'harclik-plani',
    title: 'Harçlık nasıl bölünür?',
    prompt: 'Harçlık nasıl bölünür? Harcama, birikim ve paylaşma kavanozları örneğiyle çocuk dilinde anlat.',
    tag: 'Planlama',
    level: 'child',
  ),
  _LessonItem(
    id: 'faiz',
    title: 'Faiz nedir?',
    prompt: 'Faiz nedir? Günlük hayattan basit örneklerle açıkla.',
    tag: 'Temel kavram',
    level: 'beginner',
  ),
  _LessonItem(
    id: 'enflasyon',
    title: 'Enflasyon nedir?',
    prompt: 'Enflasyon nedir? Aile bütçesi üzerinden anlat.',
    tag: 'Günlük hayat',
    level: 'beginner',
  ),
  _LessonItem(
    id: 'butce',
    title: 'Bütçe nedir?',
    prompt: 'Bütçe nedir? Zarf bütçesi örneğiyle anlat.',
    tag: 'Planlama',
    level: 'beginner',
  ),
  _LessonItem(
    id: 'tasarruf',
    title: 'Tasarruf nedir?',
    prompt: 'Tasarruf nedir? Küçük alışkanlıklarla nasıl başlanır anlat.',
    tag: 'Hedefler',
    level: 'beginner',
  ),
  _LessonItem(
    id: 'gelir-gider',
    title: 'Gelir ve gider farkı nedir?',
    prompt: 'Gelir ve gider farkı nedir? Aylık aile bütçesi üzerinden basitçe anlat.',
    tag: 'Temel bütçe',
    level: 'beginner',
  ),
  _LessonItem(
    id: 'acil-durum-fonu',
    title: 'Acil durum fonu nedir?',
    prompt: 'Acil durum fonu nedir? Beklenmedik tamir ve sağlık gideri örnekleriyle neden gerekli olduğunu anlat.',
    tag: 'Güvence',
    level: 'beginner',
  ),
  _LessonItem(
    id: 'asgari-odeme',
    title: 'Kredi kartı asgari ödeme nedir?',
    prompt: 'Kredi kartı asgari ödeme nedir? Risklerini basitçe anlat.',
    tag: 'Borç yönetimi',
    level: 'intermediate',
  ),
  _LessonItem(
    id: 'nakit-akisi',
    title: 'Nakit akışı nasıl okunur?',
    prompt: 'Nakit akışı nasıl okunur? Gelir, gider ve tekrarlayan ödemelerle açıkla.',
    tag: 'Analiz',
    level: 'intermediate',
  ),
  _LessonItem(
    id: 'abonelik-takibi',
    title: 'Abonelikleri neden takip etmeliyiz?',
    prompt: 'Abonelikleri neden takip etmeliyiz? Tekrarlayan küçük ödemelerin bütçeye etkisini örneklerle anlat.',
    tag: 'Alışkanlıklar',
    level: 'intermediate',
  ),
  _LessonItem(
    id: 'ekstre-okuma',
    title: 'Kredi kartı ekstresi nasıl okunur?',
    prompt: 'Kredi kartı ekstresi nasıl okunur? Dönem borcu, asgari ödeme, son ödeme tarihi ve faiz bölümlerini sade biçimde açıkla.',
    tag: 'Borç okuryazarlığı',
    level: 'intermediate',
  ),
  _LessonItem(
    id: 'bilesik-faiz',
    title: 'Bileşik faiz nedir?',
    prompt: 'Bileşik faiz nedir? Eğitim amaçlı, zaman içindeki büyümeyi basit sayısal örnekle anlat; belirli ürün adı veya getiri iddiası kullanma.',
    tag: 'Zaman etkisi',
    level: 'advanced',
    sensitive: true,
  ),
  _LessonItem(
    id: 'para-piyasasi-fonu',
    title: 'Para piyasası fonu nedir?',
    prompt: 'Para piyasası fonu nedir? Eğitim amaçlı, günlük hayattan örneklerle genel işleyişini ve risklerini anlat; belirli ürün adı veya getiri iddiası kullanma.',
    tag: 'Yatırım kavramı',
    level: 'advanced',
    sensitive: true,
  ),
  _LessonItem(
    id: 'risk-vade',
    title: 'Risk ve vade ilişkisi nedir?',
    prompt: 'Risk ve vade ilişkisi nedir? Eğitim amaçlı genel kavramları anlat; belirli ürün veya al-sat önerisi verme.',
    tag: 'Risk okuryazarlığı',
    level: 'advanced',
    sensitive: true,
  ),
  _LessonItem(
    id: 'cesitlendirme',
    title: 'Çeşitlendirme nedir?',
    prompt: 'Çeşitlendirme nedir? Eğitim amaçlı genel mantığını anlat; belirli ürün, oran veya al-sat önerisi verme.',
    tag: 'Risk yönetimi',
    level: 'advanced',
    sensitive: true,
  ),
];

class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key});

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  String _activeLevel = 'beginner';
  bool _initializedForKid = false;

  final TextEditingController _customTopicCtrl = TextEditingController();
  final TextEditingController _customDurationCtrl = TextEditingController(
    text: '5',
  );
  String _customLevel = 'beginner';
  bool _customExamples = true;
  bool _customQuiz = true;
  bool _customVisual = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppStateScope.of(context);
    if (!_initializedForKid) {
      _initializedForKid = true;
      if (state.isKidMode) {
        _activeLevel = 'child';
        _customLevel = 'child';
      }
    }
  }

  @override
  void dispose() {
    _customTopicCtrl.dispose();
    _customDurationCtrl.dispose();
    super.dispose();
  }

  Future<void> _startLesson(_LessonItem lesson, {required bool visual}) async {
    final state = AppStateScope.of(context);
    await state.markLessonStarted(lesson.id);
    final suffix = visual ? ' Görsel olarak da anlat.' : '';
    final prompt =
        '${lesson.prompt} Bu bir ders anlatımıdır; ürün seçimi veya getiri iddiası yapma.$suffix';
    await state.sendPromptToChat(
      message: prompt,
      source: 'learn',
      title: lesson.title,
      startNew: true,
    );
  }

  Future<void> _startCustomLesson() async {
    final topic = _customTopicCtrl.text.trim();
    if (topic.isEmpty) return;
    final duration = (int.tryParse(_customDurationCtrl.text.trim()) ?? 5).clamp(
      3,
      12,
    );

    final state = AppStateScope.of(context);
    final message = <String>[
      'Özel ders oluştur',
      'Konu: $topic',
      'Seviye: $_customLevel',
      'Süre: $duration',
      'Örnekler: ${_customExamples ? 'evet' : 'hayır'}',
      'Mini quiz: ${_customQuiz ? 'evet' : 'hayır'}',
      'Görsel: ${_customVisual ? 'evet' : 'hayır'}',
    ].join(' | ');

    await state.sendPromptToChat(
      message: message,
      source: 'learn',
      title: '$topic: özel ders',
      startNew: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final state = AppStateScope.of(context);
    final startedIds = state.startedLessonIds;
    final startedCount = _kLessons
        .where((_LessonItem l) => startedIds.contains(l.id))
        .length;
    final progressPct = ((startedCount / _kLessons.length) * 100).round();
    final nextLesson = _kLessons
        .where((_LessonItem l) => !startedIds.contains(l.id))
        .firstOrNull;
    final activeLessons = _kLessons
        .where((_LessonItem l) => l.level == _activeLevel)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: <Widget>[
        const _WeeklyQuizSection(),
        const SizedBox(height: 14),
        LedgerSheet(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const StampBadge(
                label: 'Finans Okulu',
                icon: Icons.menu_book_rounded,
              ),
              const SizedBox(height: 8),
              Text(
                'Seviyene göre ders seç, sohbette başlat',
                style: context.displayStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Dersler kontrollü başlıklardan başlar; koç cevabı sohbet ekranında üretir. Fon, hisse, kripto, altın veya döviz başlıklarında belirli ürün seçimi ve getiri iddiası yoktur.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: tokens.mutedForeground,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: tokens.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: tokens.primary.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'BAŞLANAN DERSLER',
                            overflow: TextOverflow.ellipsis,
                            style: context.eyebrowStyle(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '%$progressPct ($startedCount/${_kLessons.length})',
                          style: context.displayStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: (progressPct / 100.0).clamp(0.02, 1.0),
                        minHeight: 8,
                        backgroundColor: tokens.background,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          tokens.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      nextLesson != null
                          ? 'Sıradaki ders: ${nextLesson.title}'
                          : 'Tüm dersler başlatıldı.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: tokens.mutedForeground,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ReceiptTapeCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const StampBadge(
                label: 'Özel Ders',
                icon: Icons.auto_awesome_rounded,
              ),
              const SizedBox(height: 8),
              Text(
                'Kendi konunu koça ver',
                style: context.displayStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Sohbet içinde anlık ders planı, örnekler ve mini quiz üretir. Ürün seçimi ve getiri iddiası yine kapalıdır.',
                style: TextStyle(fontSize: 13, color: tokens.mutedForeground),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _customTopicCtrl,
                      maxLength: 90,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Konu',
                        hintText: 'Örn. abonelik bütçesi, acil fon',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _customDurationCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Süre (dk)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _customLevel,
                decoration: const InputDecoration(labelText: 'Seviye'),
                items: _kLessonLevels.entries
                    .map(
                      (MapEntry<String, String> e) => DropdownMenuItem<String>(
                        value: e.key,
                        child: Text(e.value),
                      ),
                    )
                    .toList(),
                onChanged: (String? v) {
                  if (v != null) setState(() => _customLevel = v);
                },
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  FilterChip(
                    label: const Text('Örnekli'),
                    selected: _customExamples,
                    onSelected: (bool v) => setState(() => _customExamples = v),
                  ),
                  FilterChip(
                    label: const Text('Mini quiz'),
                    selected: _customQuiz,
                    onSelected: (bool v) => setState(() => _customQuiz = v),
                  ),
                  FilterChip(
                    label: const Text('Görsel'),
                    selected: _customVisual,
                    onSelected: (bool v) => setState(() => _customVisual = v),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _customTopicCtrl.text.trim().isEmpty
                    ? null
                    : _startCustomLesson,
                icon: const Icon(Icons.forum_outlined, size: 17),
                label: const Text('Sohbette özel ders oluştur'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _kLessonLevels.entries.map((MapEntry<String, String> e) {
            final selected = _activeLevel == e.key;
            return ChoiceChip(
              label: Text(e.value),
              selected: selected,
              onSelected: (_) => setState(() => _activeLevel = e.key),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        ...activeLessons.map((_LessonItem lesson) {
          final started = startedIds.contains(lesson.id);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: started
                    ? tokens.primary.withValues(alpha: 0.06)
                    : tokens.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: started
                      ? tokens.primary.withValues(alpha: 0.45)
                      : tokens.border,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          lesson.tag.toUpperCase(),
                          style: context.eyebrowStyle(),
                        ),
                      ),
                      Icon(
                        started
                            ? Icons.check_circle_rounded
                            : Icons.menu_book_rounded,
                        size: 20,
                        color: tokens.primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    lesson.title,
                    style: context.displayStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (lesson.sensitive) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      'Eğitim amaçlıdır; ürün veya getiri önerisi içermez.',
                      style: TextStyle(
                        fontSize: 12,
                        color: tokens.mutedForeground,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      FilledButton.icon(
                        onPressed: () => _startLesson(lesson, visual: false),
                        icon: const Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 16,
                        ),
                        label: const Text('Sohbette anlat'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _startLesson(lesson, visual: true),
                        icon: const Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 17,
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

class _WeeklyQuizSection extends StatelessWidget {
  const _WeeklyQuizSection();

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final state = AppStateScope.of(context);
    final weekId = isoWeekId();
    final question =
        _kWeeklyQuestions[weekIndexFromIsoId(weekId) %
            _kWeeklyQuestions.length];
    final stored = state.readWeeklyQuizAnswer();
    final selectedIndex =
        (stored != null &&
            stored['weekId'] == weekId &&
            stored['answeredIndex'] is int)
        ? stored['answeredIndex'] as int
        : null;
    final isAnswered = selectedIndex != null;
    final isCorrect = selectedIndex == question.correctIndex;

    return ReceiptTapeCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: StampBadge(
                    label: 'Bu hafta sorusu',
                    icon: Icons.auto_awesome_rounded,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                weekId,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: tokens.mutedForeground,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Icon(
                  Icons.help_outline_rounded,
                  color: tokens.primary,
                  size: 21,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  question.prompt,
                  style: context.displayStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...List<Widget>.generate(question.options.length, (int idx) {
            final option = question.options[idx];
            final isThisSelected = selectedIndex == idx;
            final isThisCorrect = idx == question.correctIndex;
            final highlightCorrect = isAnswered && isThisCorrect;
            final highlightWrong =
                isAnswered && isThisSelected && !isThisCorrect;

            Color borderColor = tokens.border;
            Color bgColor = tokens.background.withValues(alpha: 0.72);
            if (highlightCorrect) {
              borderColor = tokens.primary;
              bgColor = tokens.primary.withValues(alpha: 0.14);
            } else if (highlightWrong) {
              borderColor = tokens.destructive;
              bgColor = tokens.destructive.withValues(alpha: 0.10);
            }

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(15),
                onTap: isAnswered
                    ? null
                    : () {
                        state.saveWeeklyQuizAnswer(
                          weekId: weekId,
                          answeredIndex: idx,
                          correct: idx == question.correctIndex,
                        );
                      },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          option,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color:
                                isAnswered &&
                                    !highlightCorrect &&
                                    !highlightWrong
                                ? tokens.mutedForeground
                                : tokens.foreground,
                          ),
                        ),
                      ),
                      if (highlightCorrect)
                        Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: tokens.primary,
                        ),
                      if (highlightWrong)
                        Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: tokens.destructive,
                        ),
                    ],
                  ),
                ),
              ),
            );
          }),
          if (isAnswered) ...<Widget>[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (isCorrect ? tokens.primary : tokens.destructive)
                    .withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: (isCorrect ? tokens.primary : tokens.destructive)
                      .withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    isCorrect ? 'Doğru cevap.' : 'Bir sonraki haftaya not.',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    question.explanation,
                    style: TextStyle(
                      fontSize: 13,
                      color: tokens.mutedForeground,
                      height: 1.42,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Sonraki soru pazartesi yenilenir; bu hafta için yanıt kaydedildi.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: tokens.mutedForeground,
                    ),
                  ),
                ],
              ),
            ),
          ] else
            Text(
              'Bir şıkka dokun; cevap haftalık olarak yenilenir.',
              style: TextStyle(fontSize: 12, color: tokens.mutedForeground),
            ),
        ],
      ),
    );
  }
}
