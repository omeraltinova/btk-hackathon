import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/local_state.dart';
import '../../shared/widgets.dart';

class _Lesson {
  final String id;
  final String title;
  final String prompt;
  final String tag;
  final String level; // child | beginner | intermediate | advanced
  final bool sensitive;

  const _Lesson({
    required this.id,
    required this.title,
    required this.prompt,
    required this.tag,
    required this.level,
    this.sensitive = false,
  });
}

class _QuizQuestion {
  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String explanation;

  const _QuizQuestion({
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.explanation,
  });
}

const _lessons = [
  _Lesson(
    id: 'kumbara',
    title: 'Kumbara nasıl büyür?',
    prompt:
        'Kumbara nasıl büyür? Harçlık ve küçük hedef örnekleriyle çocuk dilinde anlat.',
    tag: 'Harçlık',
    level: 'child',
  ),
  _Lesson(
    id: 'ihtiyac-istek',
    title: 'İhtiyaç mı, istek mi?',
    prompt:
        'İhtiyaç ile istek arasındaki fark nedir? Atıştırmalık, oyuncak ve okul eşyası örnekleriyle çocuk dilinde anlat.',
    tag: 'Karar verme',
    level: 'child',
  ),
  _Lesson(
    id: 'harclik-plani',
    title: 'Harçlık nasıl bölünür?',
    prompt:
        'Harçlık nasıl bölünür? Harcama, birikim ve paylaşma kavanozları örneğiyle çocuk dilinde anlat.',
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
    prompt:
        'Acil durum fonu nedir? Beklenmedik tamir ve sağlık gideri örnekleriyle neden gerekli olduğunu anlat.',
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
    prompt:
        'Nakit akışı nasıl okunur? Gelir, gider ve tekrarlayan ödemelerle açıkla.',
    tag: 'Analiz',
    level: 'intermediate',
  ),
  _Lesson(
    id: 'abonelik-takibi',
    title: 'Abonelikleri neden takip etmeliyiz?',
    prompt:
        'Abonelikleri neden takip etmeliyiz? Tekrarlayan küçük ödemelerin bütçeye etkisini örneklerle anlat.',
    tag: 'Alışkanlıklar',
    level: 'intermediate',
  ),
  _Lesson(
    id: 'ekstre-okuma',
    title: 'Kredi kartı ekstresi nasıl okunur?',
    prompt:
        'Kredi kartı ekstresi nasıl okunur? Dönem borcu, asgari ödeme, son ödeme tarihi ve faiz bölümlerini sade biçimde açıkla.',
    tag: 'Borç okuryazarlığı',
    level: 'intermediate',
  ),
  _Lesson(
    id: 'bilesik-faiz',
    title: 'Bileşik faiz nedir?',
    prompt:
        'Bileşik faiz nedir? Eğitim amaçlı, zaman içindeki büyümeyi basit sayısal örnekle anlat; belirli ürün adı veya getiri iddiası kullanma.',
    tag: 'Zaman etkisi',
    level: 'advanced',
    sensitive: true,
  ),
  _Lesson(
    id: 'para-piyasasi-fonu',
    title: 'Para piyasası fonu nedir?',
    prompt:
        'Para piyasası fonu nedir? Eğitim amaçlı, günlük hayattan örneklerle genel işleyişini ve risklerini anlat; belirli ürün adı veya getiri iddiası kullanma.',
    tag: 'Yatırım kavramı',
    level: 'advanced',
    sensitive: true,
  ),
  _Lesson(
    id: 'risk-vade',
    title: 'Risk ve vade ilişkisi nedir?',
    prompt:
        'Risk ve vade ilişkisi nedir? Eğitim amaçlı genel kavramları anlat; belirli ürün veya al-sat önerisi verme.',
    tag: 'Risk okuryazarlığı',
    level: 'advanced',
    sensitive: true,
  ),
  _Lesson(
    id: 'cesitlendirme',
    title: 'Çeşitlendirme nedir?',
    prompt:
        'Çeşitlendirme nedir? Eğitim amaçlı genel mantığını anlat; belirli ürün, oran veya al-sat önerisi verme.',
    tag: 'Risk yönetimi',
    level: 'advanced',
    sensitive: true,
  ),
];

const _quizQuestions = [
  _QuizQuestion(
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
  _QuizQuestion(
    prompt: "Yüksek enflasyon ortamında 'alım gücü' kavramına ne olur?",
    options: ['Genelde azalır.', 'Otomatik olarak artar.', 'Etkilenmez.'],
    correctIndex: 0,
    explanation:
        'Enflasyon mal ve hizmet fiyatlarını artırdığı için aynı parayla daha az şey alınır; bu da alım gücünün azaldığı anlamına gelir.',
  ),
  _QuizQuestion(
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
  _QuizQuestion(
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
  _QuizQuestion(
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
  _QuizQuestion(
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
  _QuizQuestion(
    prompt: 'Aylık 230 ₺ olan bir aboneliğin yıllık etkisi yaklaşık ne kadardır?',
    options: ['Yaklaşık 2.760 ₺.', 'Yaklaşık 460 ₺.', 'Yaklaşık 11.500 ₺.'],
    correctIndex: 0,
    explanation:
        '230 ₺ × 12 ay ≈ 2.760 ₺. Küçük tutarların yıllığa çevrilmesi gerçek bütçe etkisini netleştirir.',
  ),
  _QuizQuestion(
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
  _QuizQuestion(
    prompt:
        "Tasarrufu sürdürülebilir kılmak için yaygın olarak önerilen 'önce ayır, sonra harca' yaklaşımının özü nedir?",
    options: [
      'Maaş gelir gelmez belirli bir oranı otomatik olarak ayrı bir hesaba aktarmak.',
      'Ay sonunda kalan tutarı biriktirmek.',
      'Birikimi tamamen ihtimale bırakmak.',
    ],
    correctIndex: 0,
    explanation:
        'Otomatik talimat ile maaş günü tasarruf hesabına aktarım yapmak; harcama eğiliminin geliri tamamen tüketmesini engeller.',
  ),
  _QuizQuestion(
    prompt: "Kredi kartı ekstresinde 'son ödeme tarihi' neyi gösterir?",
    options: [
      'Faiz veya gecikme cezası doğmadan ödeme yapılması gereken son günü.',
      "Kartın ilk kullanıldığı tarihi.",
      'Banka şubesinin kapanış tarihini.',
    ],
    correctIndex: 0,
    explanation:
        'Son ödeme tarihinden önce yapılan ödeme gecikme cezası veya faiz oluşturmaz. Bu tarih genelde ekstre tarihinden 10 gün sonra olur.',
  ),
];

/// ISO week id "{YYYY}-W{ww}" — stable rotation + storage key.
String _isoWeekId(DateTime date) {
  final thursday = date.add(Duration(days: 4 - _isoWeekday(date)));
  final yearStart = DateTime(thursday.year, 1, 1);
  final weekNumber =
      ((thursday.difference(yearStart).inDays) / 7).ceil() + 1;
  final week = weekNumber.toString().padLeft(2, '0');
  return '${thursday.year}-W$week';
}

int _isoWeekday(DateTime date) =>
    date.weekday == DateTime.sunday ? 7 : date.weekday;

int _weekNumberOfYear(String weekId) {
  final parts = weekId.split('-W');
  return int.tryParse(parts.isNotEmpty ? parts.last : '') ?? 1;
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

/// Finans Okulu — weekly quiz, progress, custom lesson builder and the
/// 17-lesson catalog (mobile port of FinancialLessonsClient.tsx).
class LearnPage extends ConsumerStatefulWidget {
  const LearnPage({super.key});

  @override
  ConsumerState<LearnPage> createState() => _LearnPageState();
}

class _LearnPageState extends ConsumerState<LearnPage> {
  String _filter = 'beginner';

  final _topicCtrl = TextEditingController();
  final _durationCtrl = TextEditingController(text: '5');
  String _customLevel = 'beginner';
  bool _withExamples = true;
  bool _withQuiz = true;
  bool _withVisual = false;

  @override
  void dispose() {
    _topicCtrl.dispose();
    _durationCtrl.dispose();
    super.dispose();
  }

  void _openLesson(_Lesson lesson, {bool visual = false}) {
    ref.read(learnProgressProvider.notifier).markStarted(lesson.id);
    ref.read(activeConversationIdProvider.notifier).clear();
    ref.read(pendingChatMessageProvider.notifier).setPendingChatMessage(
          source: 'learn',
          title: lesson.title,
          startNew: true,
          message:
              '${lesson.prompt} Bu bir ders anlatımıdır; ürün seçimi veya getiri iddiası yapma.'
              '${visual ? ' Görsel olarak da anlat.' : ''}',
        );
    context.push('/chat');
  }

  void _createCustomLesson() {
    final topic = _topicCtrl.text.trim();
    if (topic.isEmpty) return;
    final duration =
        (int.tryParse(_durationCtrl.text.trim()) ?? 5).clamp(3, 12);
    ref.read(activeConversationIdProvider.notifier).clear();
    ref.read(pendingChatMessageProvider.notifier).setPendingChatMessage(
          source: 'learn',
          title: '$topic: özel ders',
          startNew: true,
          message:
              'Özel ders oluştur | Konu: $topic | Seviye: ${_levelLabel(_customLevel)} | Süre: $duration'
              ' | Örnekler: ${_withExamples ? 'evet' : 'hayır'} | Mini quiz: ${_withQuiz ? 'evet' : 'hayır'}'
              ' | Görsel: ${_withVisual ? 'evet' : 'hayır'}',
        );
    context.push('/chat');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final progress = ref.watch(learnProgressProvider);
    final started = progress.length;
    final percent =
        (_lessons.isEmpty ? 0 : started / _lessons.length * 100).round();
    final nextLesson = _lessons
        .where((l) => !progress.contains(l.id))
        .firstOrNull;
    final filtered =
        _lessons.where((l) => l.level == _filter).toList();
    final weekId = _isoWeekId(DateTime.now());
    final quiz = _quizQuestions[
        _weekNumberOfYear(weekId) % _quizQuestions.length];
    final quizState = ref.watch(weeklyQuizProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _headerCard(scheme),
        const SizedBox(height: 16),
        _quizCard(scheme, weekId, quiz, quizState),
        const SizedBox(height: 16),
        _progressCard(scheme, started, percent, nextLesson),
        const SizedBox(height: 16),
        _customLessonCard(scheme),
        const SizedBox(height: 16),
        _catalogCard(scheme, filtered, progress),
      ],
    );
  }

  Widget _headerCard(ColorScheme scheme) {
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StampChip('Finans Okulu'),
          const SizedBox(height: 8),
          Text(
            'Seviyene göre ders seç, sohbette başlat',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Dersler kontrollü başlıklardan başlar; koç cevabı sohbet ekranında üretir. Fon, hisse, kripto, altın veya döviz başlıklarında belirli ürün seçimi ve getiri iddiası yoktur.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: scheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quizCard(
      ColorScheme scheme, String weekId, _QuizQuestion quiz, WeeklyQuizState? state) {
    final answered = state != null && state.weekId == weekId;
    final correct = answered && state.correct;
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StampChip('Bu hafta sorusu'),
              const Spacer(),
              Text(
                weekId,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            quiz.prompt,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
          ),
          const SizedBox(height: 10),
          if (!answered) ...[
            Text(
              'Bir şıka dokun; cevap haftalık olarak yenilenir.',
              style: TextStyle(
                fontSize: 11.5,
                color: scheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
            const SizedBox(height: 8),
            ...quiz.options.asMap().entries.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: OutlinedButton(
                      onPressed: () => ref
                          .read(weeklyQuizProvider.notifier)
                          .answer(
                            weekId: weekId,
                            answeredIndex: entry.key,
                            correct: entry.key == quiz.correctIndex,
                          ),
                      child: SizedBox(
                        width: double.infinity,
                        child: Text(
                          entry.value,
                          textAlign: TextAlign.left,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ),
                  ),
                ),
          ] else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: (correct ? scheme.primary : scheme.tertiary)
                    .withValues(alpha: 0.1),
                border: Border.all(
                  color: (correct ? scheme.primary : scheme.tertiary)
                      .withValues(alpha: 0.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    correct ? 'Doğru cevap.' : 'Bir sonraki haftaya not.',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: correct ? scheme.primary : scheme.tertiary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(quiz.explanation, style: const TextStyle(fontSize: 12.5)),
                  const SizedBox(height: 6),
                  Text(
                    'Sonraki soru pazartesi yenilenir; bu hafta için yanıt kaydedildi.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: scheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            ...quiz.options.asMap().entries.map(
                  (entry) => Row(
                    children: [
                      Icon(
                        entry.key == quiz.correctIndex
                            ? Icons.check_circle_outline
                            : (answered &&
                                    state.answeredIndex == entry.key &&
                                    entry.key != quiz.correctIndex)
                                ? Icons.cancel_outlined
                                : Icons.circle_outlined,
                        size: 16,
                        color: entry.key == quiz.correctIndex
                            ? scheme.primary
                            : scheme.onSurface.withValues(alpha: 0.4),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          entry.value,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: scheme.onSurface.withValues(alpha: 0.7),
                          ),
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

  Widget _progressCard(
      ColorScheme scheme, int started, int percent, _Lesson? nextLesson) {
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Başılan dersler'),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                '%$percent',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: scheme.primary,
                ),
              ),
              const Spacer(),
              Text(
                '$started/${_lessons.length} ders başlatıldı.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: scheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          UsageBar(percent: percent / 100),
          if (nextLesson != null) ...[
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(
                text: 'Sıradaki ders: ',
                children: [
                  TextSpan(
                    text: nextLesson.title,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              style: TextStyle(
                fontSize: 12.5,
                color: scheme.onSurface.withValues(alpha: 0.7),
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            const Text('Tüm dersler başlatıldı.'),
          ],
        ],
      ),
    );
  }

  Widget _customLessonCard(ColorScheme scheme) {
    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StampChip('Özel ders'),
          const SizedBox(height: 8),
          Text(
            'Kendi konunu koça ver',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Ders kalıcı kaydedilmez; sohbet içinde anlık bir ders planı, örnekler ve mini quiz üretir. Ürün seçimi ve getiri iddiası yine kapalıdır.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: scheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _topicCtrl,
            maxLength: 90,
            decoration: const InputDecoration(
              labelText: 'Konu',
              hintText: 'Örn. abonelik bütçesi, acil durum fonu, ihtiyaç-istek',
              counterText: '',
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _durationCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Süre (dk)'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _customLevel,
                  decoration: const InputDecoration(labelText: 'Seviye'),
                  items: const [
                    DropdownMenuItem(value: 'child', child: Text('Çocuk')),
                    DropdownMenuItem(value: 'beginner', child: Text('Başlangıç')),
                    DropdownMenuItem(
                        value: 'intermediate', child: Text('Orta')),
                    DropdownMenuItem(value: 'advanced', child: Text('İleri')),
                  ],
                  onChanged: (v) =>
                      setState(() => _customLevel = v ?? 'beginner'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            children: [
              FilterChip(
                label: const Text('Örnekli'),
                selected: _withExamples,
                onSelected: (v) => setState(() => _withExamples = v),
              ),
              FilterChip(
                label: const Text('Mini quiz'),
                selected: _withQuiz,
                onSelected: (v) => setState(() => _withQuiz = v),
              ),
              FilterChip(
                label: const Text('Görsel'),
                selected: _withVisual,
                onSelected: (v) => setState(() => _withVisual = v),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _createCustomLesson,
              icon: const Icon(Icons.school_outlined, size: 18),
              label: const Text('Sohbette özel ders oluştur'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _catalogCard(
      ColorScheme scheme, List<_Lesson> filtered, Set<String> progress) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          children: [
            for (final level in ['child', 'beginner', 'intermediate', 'advanced'])
              ChoiceChip(
                label: Text(_levelLabel(level)),
                selected: _filter == level,
                onSelected: (_) => setState(() => _filter = level),
              ),
          ],
        ),
        const SizedBox(height: 12),
        ...filtered.map((lesson) {
          final started = progress.contains(lesson.id);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: LedgerCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (started)
                        Icon(Icons.check_circle,
                            size: 16, color: scheme.primary)
                      else
                        Icon(Icons.circle_outlined,
                            size: 16,
                            color: scheme.onSurface.withValues(alpha: 0.35)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          lesson.title,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      StampChip(lesson.tag),
                    ],
                  ),
                  if (lesson.sensitive) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Eğitim amaçlıdır; ürün veya getiri önerisi içermez.',
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _openLesson(lesson),
                          child: const Text('Sohbette anlat'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _openLesson(lesson, visual: true),
                          icon: const Icon(Icons.image_outlined, size: 16),
                          label: const Text('Görselle anlat'),
                        ),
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
