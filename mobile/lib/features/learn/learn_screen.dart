import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format/datetime_tr.dart';
import '../../state/app_state.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';

class _Lesson {
  const _Lesson({
    required this.id,
    required this.title,
    required this.prompt,
    required this.tag,
    required this.level,
  });

  final String id;
  final String title;
  final String prompt;
  final String tag;
  final String level; // child | beginner | intermediate | advanced
}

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

const Map<String, String> _levelLabels = <String, String>{
  'child': 'Çocuk',
  'beginner': 'Başlangıç',
  'intermediate': 'Orta',
  'advanced': 'İleri',
};

const List<_Lesson> _lessons = <_Lesson>[
  _Lesson(
    id: 'kumbara',
    title: 'Kumbara nasıl büyür?',
    prompt: 'Kumbara nasıl büyür? Harçlık ve küçük hedef örnekleriyle çocuk dilinde anlat.',
    tag: 'Harçlık',
    level: 'child',
  ),
  _Lesson(
    id: 'ihtiyac-istek',
    title: 'İhtiyaç mı, istek mi?',
    prompt: 'İhtiyaç ile istek arasındaki fark nedir? Atıştırmalık, oyuncak ve okul eşyası örnekleriyle çocuk dilinde anlat.',
    tag: 'Karar verme',
    level: 'child',
  ),
  _Lesson(
    id: 'harclik-plani',
    title: 'Harçlık nasıl bölünür?',
    prompt: 'Harçlık nasıl bölünür? Harcama, birikim ve paylaşma kavanozları örneğiyle çocuk dilinde anlat.',
    tag: 'Planlama',
    level: 'child',
  ),
  _Lesson(
    id: 'faiz',
    title: 'Faiz nedir?',
    prompt: 'Faiz nedir? Günlük hayattan basit örneklerle açıkla.',
    tag: 'Temel kavram',
    level: 'beginner',
  ),
  _Lesson(
    id: 'enflasyon',
    title: 'Enflasyon nedir?',
    prompt: 'Enflasyon nedir? Aile bütçesi üzerinden anlat.',
    tag: 'Günlük hayat',
    level: 'beginner',
  ),
  _Lesson(
    id: 'butce',
    title: 'Bütçe nedir?',
    prompt: 'Bütçe nedir? Zarf bütçesi örneğiyle anlat.',
    tag: 'Planlama',
    level: 'beginner',
  ),
  _Lesson(
    id: 'tasarruf',
    title: 'Tasarruf nedir?',
    prompt: 'Tasarruf nedir? Küçük alışkanlıklarla nasıl başlanır anlat.',
    tag: 'Hedefler',
    level: 'beginner',
  ),
  _Lesson(
    id: 'gelir-gider',
    title: 'Gelir ve gider farkı nedir?',
    prompt: 'Gelir ve gider farkı nedir? Aylık aile bütçesi üzerinden basitçe anlat.',
    tag: 'Temel bütçe',
    level: 'beginner',
  ),
  _Lesson(
    id: 'acil-durum-fonu',
    title: 'Acil durum fonu nedir?',
    prompt: 'Acil durum fonu nedir? Beklenmedik tamir ve sağlık gideri örnekleriyle neden gerekli olduğunu anlat.',
    tag: 'Güvence',
    level: 'beginner',
  ),
  _Lesson(
    id: 'asgari-odeme',
    title: 'Kredi kartı asgari ödeme nedir?',
    prompt: 'Kredi kartı asgari ödeme nedir? Risklerini basitçe anlat.',
    tag: 'Borç yönetimi',
    level: 'intermediate',
  ),
  _Lesson(
    id: 'nakit-akisi',
    title: 'Nakit akışı nasıl okunur?',
    prompt: 'Nakit akışı nasıl okunur? Gelir, gider ve tekrarlayan ödemelerle açıkla.',
    tag: 'Analiz',
    level: 'intermediate',
  ),
  _Lesson(
    id: 'abonelik-takibi',
    title: 'Abonelikleri neden takip etmeliyiz?',
    prompt: 'Abonelikleri neden takip etmeliyiz? Tekrarlayan küçük ödemelerin bütçeye etkisini örneklerle anlat.',
    tag: 'Alışkanlıklar',
    level: 'intermediate',
  ),
  _Lesson(
    id: 'ekstre-okuma',
    title: 'Kredi kartı ekstresi nasıl okunur?',
    prompt: 'Kredi kartı ekstresi nasıl okunur? Dönem borcu, asgari ödeme, son ödeme tarihi ve faiz bölümlerini sade biçimde açıkla.',
    tag: 'Borç okuryazarlığı',
    level: 'intermediate',
  ),
  _Lesson(
    id: 'bilesik-faiz',
    title: 'Bileşik faiz nedir?',
    prompt: 'Bileşik faiz nedir? Eğitim amaçlı, zaman içindeki büyümeyi basit sayısal örnekle anlat; belirli ürün adı veya getiri iddiası kullanma.',
    tag: 'Zaman etkisi',
    level: 'advanced',
  ),
  _Lesson(
    id: 'para-piyasasi-fonu',
    title: 'Para piyasası fonu nedir?',
    prompt: 'Para piyasası fonu nedir? Eğitim amaçlı, günlük hayattan örneklerle genel işleyişini ve risklerini anlat; belirli ürün adı veya getiri iddiası kullanma.',
    tag: 'Yatırım kavramı',
    level: 'advanced',
  ),
  _Lesson(
    id: 'risk-vade',
    title: 'Risk ve vade ilişkisi nedir?',
    prompt: 'Risk ve vade ilişkisi nedir? Eğitim amaçlı genel kavramları anlat; belirli ürün veya al-sat önerisi verme.',
    tag: 'Risk okuryazarlığı',
    level: 'advanced',
  ),
  _Lesson(
    id: 'cesitlendirme',
    title: 'Çeşitlendirme nedir?',
    prompt: 'Çeşitlendirme nedir? Eğitim amaçlı genel mantığını anlat; belirli ürün, oran veya al-sat önerisi verme.',
    tag: 'Risk yönetimi',
    level: 'advanced',
  ),
];

const List<_WeeklyQuestion> _weeklyQuestions = <_WeeklyQuestion>[
  _WeeklyQuestion(
    id: 'faiz-yon',
    prompt: 'Para bankaya yatırıldığında faiz hangi yönde çalışır?',
    options: [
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
    prompt: "Yüksek enflasyon ortamında 'alım gücü' kavramına ne olur?",
    options: ['Genelde azalır.', 'Otomatik olarak artar.', 'Etkilenmez.'],
    correctIndex: 0,
    explanation:
        'Enflasyon mal ve hizmet fiyatlarını artırdığı için aynı parayla daha az şey alınır; bu da alım gücünün azaldığı anlamına gelir.',
  ),
  _WeeklyQuestion(
    id: 'acil-fon-hedef',
    prompt: 'Acil durum fonu için genel olarak önerilen hedef tutar nedir?',
    options: [
      'Aylık zorunlu giderlerin 3–6 katı.',
      'Yıllık gelirin yarısı.',
      'Üç günlük market giderine eşit bir tutar.',
    ],
    correctIndex: 0,
    explanation:
        'Zorunlu giderleri (kira, fatura, market, taksit) 3–6 ay karşılayacak bir tampon yaygın kullanılan eşiktir. Tek gelirli aileler üst banda yakın hedef seçer.',
  ),
  _WeeklyQuestion(
    id: 'asgari-tuzak',
    prompt: 'Kredi kartında sadece asgari ödeme yapmanın olası sonucu nedir?',
    options: [
      'Kalan bakiye faizlenmeye devam eder ve borç zamanla büyüyebilir.',
      'Borç anında kapanır.',
      'Faiz oranı otomatik olarak sıfırlanır.',
    ],
    correctIndex: 0,
    explanation:
        'Asgari ödeme sadece gecikmeyi önler; kalan bakiye bileşik faizle birlikte sonraki dönemlere aktarılır ve borç daha uzun sürede kapanır.',
  ),
  _WeeklyQuestion(
    id: 'zarf-mantigi',
    prompt: "Zarf bütçesi yaklaşımında 'zarf' ne işe yarar?",
    options: [
      'Her gider kategorisine ay başından önceden bir üst limit ayırır.',
      'Banka dekontlarını saklamak için kullanılır.',
      'Yatırım enstrümanlarının sınıflandırılmasıdır.',
    ],
    correctIndex: 0,
    explanation:
        'Market, fatura, ulaşım gibi her kategoriye ay başından önceden limit konur; ay içinde harcama bu zarflar içinde tutulmaya çalışılır.',
  ),
  _WeeklyQuestion(
    id: 'bilesik-faiz',
    prompt: "Bileşik faizde 'faizin faizi' ne anlama gelir?",
    options: [
      'Önceki dönemin faizi yeni anaparaya eklenir ve sonraki faiz onun üzerinden hesaplanır.',
      'Bankaya iki kat komisyon ödenir.',
      'Faiz oranı her yıl yarıya iner.',
    ],
    correctIndex: 0,
    explanation:
        'Anapara × (1 + faiz oranı) ^ dönem sayısı formülü, her dönem kazanılan faizin bir sonraki dönem anaparaya katılması anlamına gelir.',
  ),
  _WeeklyQuestion(
    id: 'abonelik-yillik',
    prompt: 'Aylık 230 ₺ olan bir aboneliğin yıllık etkisi yaklaşık ne kadardır?',
    options: ['Yaklaşık 2.760 ₺.', 'Yaklaşık 460 ₺.', 'Yaklaşık 11.500 ₺.'],
    correctIndex: 0,
    explanation: '230 ₺ × 12 ay ≈ 2.760 ₺. Küçük tutarların yıllığa çevrilmesi gerçek bütçe etkisini netleştirir.',
  ),
  _WeeklyQuestion(
    id: 'ihtiyac-istek',
    prompt: "Karar verirken 'ihtiyaç' ve 'istek' farkı neden önemlidir?",
    options: [
      'Önce ihtiyaçlar karşılanır; istekler bütçe ve hedefe göre ertelenebilir.',
      'İhtiyaçlar istekten daima daha pahalıdır.',
      'Aralarında pratik bir fark yoktur.',
    ],
    correctIndex: 0,
    explanation:
        'İhtiyaçlar (kira, market, fatura) önceliklendirilir. İstekler (eğlence, yükseltme) bütçe ve birikim hedefiyle dengelenerek planlanır.',
  ),
  _WeeklyQuestion(
    id: 'tasarruf-onsira',
    prompt: "Tasarrufu sürdürülebilir kılmak için 'önce ayır, sonra harca' yaklaşımının özü nedir?",
    options: [
      'Maaş gelir gelmez belirli bir oranı otomatik olarak ayrı bir hesaba aktarmak.',
      'Ay sonunda kalan tutarı biriktirmek.',
      'Birikimi tamamen ihtimale bırakmak.',
    ],
    correctIndex: 0,
    explanation:
        'Otomatik talimat ile maaş günü tasarruf hesabına aktarım yapmak; harcama eğiliminin geliri tamamen tüketmesini engeller.',
  ),
  _WeeklyQuestion(
    id: 'ekstre-son-odeme',
    prompt: "Kredi kartı ekstresinde 'son ödeme tarihi' neyi gösterir?",
    options: [
      'Faiz veya gecikme cezası doğmadan ödeme yapılması gereken son günü.',
      'Kartın ilk kullanıldığı tarihi.',
      'Banka şubesinin kapanış tarihini.',
    ],
    correctIndex: 0,
    explanation:
        'Son ödeme tarihinden önce yapılan ödeme gecikme cezası veya faiz oluşturmaz. Bu tarih genelde ekstre tarihinden 10 gün sonra olur.',
  ),
];

class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key});

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  String _activeLevel = 'beginner';
  bool _initializedLevel = false;
  Set<String> _startedIds = <String>{};

  // Weekly quiz state
  late String _weekId;
  int? _quizAnswerIndex;

  // Custom lesson form state
  final _customTopicCtrl = TextEditingController();
  String _customLevel = 'beginner';
  String _customDuration = '5';
  bool _customExamples = true;
  bool _customQuiz = true;
  bool _customVisual = false;

  @override
  void initState() {
    super.initState();
    _weekId = getIsoWeekId(istanbulNow());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = context.watch<AppState>();
    if (!_initializedLevel) {
      _initializedLevel = true;
      _activeLevel = appState.isKidMode ? 'child' : 'beginner';
      _customLevel = appState.isKidMode ? 'child' : 'beginner';
      _startedIds = appState.store.readStartedLessons().toSet();
      final storedQuiz = appState.store.readWeeklyQuizAnswer();
      if (storedQuiz != null && storedQuiz.weekId == _weekId) {
        _quizAnswerIndex = storedQuiz.answeredIndex;
      }
    }
  }

  @override
  void dispose() {
    _customTopicCtrl.dispose();
    super.dispose();
  }

  Future<void> _answerWeeklyQuiz(_WeeklyQuestion q, int index) async {
    setState(() => _quizAnswerIndex = index);
    await context.read<AppState>().store.writeWeeklyQuizAnswer(
          weekId: _weekId,
          answeredIndex: index,
          correct: index == q.correctIndex,
        );
  }

  void _startLesson(_Lesson lesson, {bool visual = false}) {
    final appState = context.read<AppState>();
    final next = Set<String>.from(_startedIds)..add(lesson.id);
    setState(() => _startedIds = next);
    unawaited(appState.store.writeStartedLessons(next.toList()));
    final suffix = visual ? ' Görsel olarak da anlat.' : '';
    appState.openChatWithPrompt(
      PendingChatHandoff(
        message: '${lesson.prompt} Bu bir ders anlatımıdır; ürün seçimi veya getiri iddiası yapma.$suffix',
        source: 'learn',
        title: lesson.title,
      ),
    );
  }

  void _startCustomLesson() {
    final topic = _customTopicCtrl.text.trim();
    if (topic.isEmpty) return;
    final duration = (int.tryParse(_customDuration.trim()) ?? 5).clamp(3, 12);
    final appState = context.read<AppState>();
    appState.openChatWithPrompt(
      PendingChatHandoff(
        message: [
          'Özel ders oluştur',
          'Konu: $topic',
          'Seviye: $_customLevel',
          'Süre: $duration',
          'Örnekler: ${_customExamples ? 'evet' : 'hayır'}',
          'Mini quiz: ${_customQuiz ? 'evet' : 'hayır'}',
          'Görsel: ${_customVisual ? 'evet' : 'hayır'}',
        ].join(' | '),
        source: 'learn',
        title: '$topic: özel ders',
      ),
    );
    _customTopicCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;
    final question = _weeklyQuestions[weekIndexFromId(_weekId) % _weeklyQuestions.length];
    final startedCount = _lessons.where((l) => _startedIds.contains(l.id)).length;
    final progressPct = ((startedCount / _lessons.length) * 100).round();
    final filtered = _lessons.where((l) => l.level == _activeLevel).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        // Weekly Quiz Card
        ReceiptTape(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(child: Eyebrow('Bu haftanın sorusu')),
                  StampLabel(text: _weekId),
                ],
              ),
              const SizedBox(height: 6),
              Text(question.prompt, style: context.displayStyle(size: 18)),
              const SizedBox(height: 12),
              for (var i = 0; i < question.options.length; i++) ...[
                Builder(
                  builder: (context) {
                    final answered = _quizAnswerIndex != null;
                    final isSelected = _quizAnswerIndex == i;
                    final isCorrect = i == question.correctIndex;
                    Color borderColor = palette.border;
                    Color bg = palette.background.withValues(alpha: 0.72);
                    if (answered && isCorrect) {
                      borderColor = palette.primary;
                      bg = palette.primary.withValues(alpha: 0.12);
                    } else if (answered && isSelected && !isCorrect) {
                      borderColor = palette.destructive;
                      bg = palette.destructive.withValues(alpha: 0.12);
                    }
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        onTap: answered ? null : () => _answerWeeklyQuiz(question, i),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: bg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  question.options[i],
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                              if (answered && isCorrect)
                                Icon(Icons.check_circle_rounded, color: palette.primary, size: 18),
                              if (answered && isSelected && !isCorrect)
                                Icon(Icons.cancel_rounded, color: palette.destructive, size: 18),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
              if (_quizAnswerIndex != null) ...[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: palette.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    question.explanation,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.4),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Progress Card
        LedgerSheet(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const StampLabel(text: 'Finans Okulu'),
              const SizedBox(height: 8),
              Text('Seviyene göre ders seç, sohbette başlat', style: context.displayStyle(size: 21)),
              const SizedBox(height: 6),
              Text(
                'Dersler kontrollü başlıklardan başlar; Koç cevabı sohbet ekranında üretir. Ürün veya al-sat önerisi yapılmaz.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Başlanan dersler: $startedCount / ${_lessons.length}', style: Theme.of(context).textTheme.labelMedium),
                  Text('%$progressPct', style: context.displayStyle(size: 16, color: palette.primary)),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: startedCount / _lessons.length,
                  minHeight: 8,
                  backgroundColor: palette.muted.withValues(alpha: 0.45),
                  valueColor: AlwaysStoppedAnimation<Color>(palette.primary),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Level filter chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final entry in _levelLabels.entries) ...[
                ChoiceChip(
                  label: Text(entry.value),
                  selected: _activeLevel == entry.key,
                  onSelected: (_) => setState(() => _activeLevel = entry.key),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final lesson in filtered) ...[
          LedgerSheet(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    StampLabel(text: lesson.tag),
                    const Spacer(),
                    if (_startedIds.contains(lesson.id))
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle_rounded, size: 16, color: palette.primary),
                          const SizedBox(width: 4),
                          Text(
                            'Başlatıldı',
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: palette.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(lesson.title, style: context.displayStyle(size: 18)),
                const SizedBox(height: 6),
                Text(
                  lesson.prompt,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _startLesson(lesson),
                      icon: const Icon(Icons.forum_outlined, size: 16),
                      label: const Text('Sohbette anlat'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _startLesson(lesson, visual: true),
                      icon: const Icon(Icons.image_outlined, size: 16),
                      label: const Text('Görselle anlat'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 6),
        // Custom Lesson Builder
        LedgerSheet(
          showBinderHoles: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('Özel ders stüdyosu'),
              const SizedBox(height: 4),
              Text('Kendi konu başlığını oluştur', style: context.displayStyle(size: 20)),
              const SizedBox(height: 10),
              TextField(
                controller: _customTopicCtrl,
                decoration: const InputDecoration(
                  labelText: 'Konu başlığı *',
                  hintText: 'Örn. Altın birikimi ve bütçe dengesi',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _customLevel,
                      decoration: const InputDecoration(labelText: 'Seviye'),
                      items: _levelLabels.entries
                          .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _customLevel = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 120,
                    child: DropdownButtonFormField<String>(
                      initialValue: _customDuration,
                      decoration: const InputDecoration(labelText: 'Süre'),
                      items: const [
                        DropdownMenuItem(value: '3', child: Text('3 dk')),
                        DropdownMenuItem(value: '5', child: Text('5 dk')),
                        DropdownMenuItem(value: '8', child: Text('8 dk')),
                        DropdownMenuItem(value: '10', child: Text('10 dk')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _customDuration = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  FilterChip(
                    label: const Text('Örnekler'),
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
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _startCustomLesson,
                  icon: const Icon(Icons.auto_awesome_rounded, size: 17),
                  label: const Text('Özel dersi sohbette başlat'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
