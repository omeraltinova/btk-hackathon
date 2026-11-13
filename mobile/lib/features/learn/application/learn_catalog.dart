/// Finans Okulu catalog. Titles, tags and prompts mirror
/// `frontend/components/FinancialLessonsClient.tsx`; keep the wording in sync.
enum LearnLevel {
  child('Çocuk'),
  beginner('Başlangıç'),
  intermediate('Orta'),
  advanced('İleri');

  const LearnLevel(this.label);

  final String label;
}

class LearnLesson {
  const LearnLesson({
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
  final LearnLevel level;

  /// Investment-adjacent lessons carry the "educational only" note on the card.
  final bool sensitive;
}

const List<LearnLesson> learnLessons = <LearnLesson>[
  LearnLesson(
    id: 'kumbara',
    title: 'Kumbara nasıl büyür?',
    prompt: 'Kumbara nasıl büyür? Harçlık ve küçük hedef örnekleriyle çocuk dilinde anlat.',
    tag: 'Harçlık',
    level: LearnLevel.child,
  ),
  LearnLesson(
    id: 'ihtiyac-istek',
    title: 'İhtiyaç mı, istek mi?',
    prompt: 'İhtiyaç ile istek arasındaki fark nedir? Atıştırmalık, oyuncak ve okul eşyası örnekleriyle çocuk dilinde anlat.',
    tag: 'Karar verme',
    level: LearnLevel.child,
  ),
  LearnLesson(
    id: 'harclik-plani',
    title: 'Harçlık nasıl bölünür?',
    prompt: 'Harçlık nasıl bölünür? Harcama, birikim ve paylaşma kavanozları örneğiyle çocuk dilinde anlat.',
    tag: 'Planlama',
    level: LearnLevel.child,
  ),
  LearnLesson(
    id: 'faiz',
    title: 'Faiz nedir?',
    prompt: 'Faiz nedir? Günlük hayattan basit örneklerle açıkla.',
    tag: 'Temel kavram',
    level: LearnLevel.beginner,
  ),
  LearnLesson(
    id: 'enflasyon',
    title: 'Enflasyon nedir?',
    prompt: 'Enflasyon nedir? Aile bütçesi üzerinden anlat.',
    tag: 'Günlük hayat',
    level: LearnLevel.beginner,
  ),
  LearnLesson(
    id: 'butce',
    title: 'Bütçe nedir?',
    prompt: 'Bütçe nedir? Zarf bütçesi örneğiyle anlat.',
    tag: 'Planlama',
    level: LearnLevel.beginner,
  ),
  LearnLesson(
    id: 'tasarruf',
    title: 'Tasarruf nedir?',
    prompt: 'Tasarruf nedir? Küçük alışkanlıklarla nasıl başlanır anlat.',
    tag: 'Hedefler',
    level: LearnLevel.beginner,
  ),
  LearnLesson(
    id: 'gelir-gider',
    title: 'Gelir ve gider farkı nedir?',
    prompt: 'Gelir ve gider farkı nedir? Aylık aile bütçesi üzerinden basitçe anlat.',
    tag: 'Temel bütçe',
    level: LearnLevel.beginner,
  ),
  LearnLesson(
    id: 'acil-durum-fonu',
    title: 'Acil durum fonu nedir?',
    prompt: 'Acil durum fonu nedir? Beklenmedik tamir ve sağlık gideri örnekleriyle neden gerekli olduğunu anlat.',
    tag: 'Güvence',
    level: LearnLevel.beginner,
  ),
  LearnLesson(
    id: 'asgari-odeme',
    title: 'Kredi kartı asgari ödeme nedir?',
    prompt: 'Kredi kartı asgari ödeme nedir? Risklerini basitçe anlat.',
    tag: 'Borç yönetimi',
    level: LearnLevel.intermediate,
  ),
  LearnLesson(
    id: 'nakit-akisi',
    title: 'Nakit akışı nasıl okunur?',
    prompt: 'Nakit akışı nasıl okunur? Gelir, gider ve tekrarlayan ödemelerle açıkla.',
    tag: 'Analiz',
    level: LearnLevel.intermediate,
  ),
  LearnLesson(
    id: 'abonelik-takibi',
    title: 'Abonelikleri neden takip etmeliyiz?',
    prompt: 'Abonelikleri neden takip etmeliyiz? Tekrarlayan küçük ödemelerin bütçeye etkisini örneklerle anlat.',
    tag: 'Alışkanlıklar',
    level: LearnLevel.intermediate,
  ),
  LearnLesson(
    id: 'ekstre-okuma',
    title: 'Kredi kartı ekstresi nasıl okunur?',
    prompt: 'Kredi kartı ekstresi nasıl okunur? Dönem borcu, asgari ödeme, son ödeme tarihi ve faiz bölümlerini sade biçimde açıkla.',
    tag: 'Borç okuryazarlığı',
    level: LearnLevel.intermediate,
  ),
  LearnLesson(
    id: 'bilesik-faiz',
    title: 'Bileşik faiz nedir?',
    prompt: 'Bileşik faiz nedir? Eğitim amaçlı, zaman içindeki büyümeyi basit sayısal örnekle anlat; belirli ürün adı veya getiri iddiası kullanma.',
    tag: 'Zaman etkisi',
    level: LearnLevel.advanced,
    sensitive: true,
  ),
  LearnLesson(
    id: 'para-piyasasi-fonu',
    title: 'Para piyasası fonu nedir?',
    prompt: 'Para piyasası fonu nedir? Eğitim amaçlı, günlük hayattan örneklerle genel işleyişini ve risklerini anlat; belirli ürün adı veya getiri iddiası kullanma.',
    tag: 'Yatırım kavramı',
    level: LearnLevel.advanced,
    sensitive: true,
  ),
  LearnLesson(
    id: 'risk-vade',
    title: 'Risk ve vade ilişkisi nedir?',
    prompt: 'Risk ve vade ilişkisi nedir? Eğitim amaçlı genel kavramları anlat; belirli ürün veya al-sat önerisi verme.',
    tag: 'Risk okuryazarlığı',
    level: LearnLevel.advanced,
    sensitive: true,
  ),
  LearnLesson(
    id: 'cesitlendirme',
    title: 'Çeşitlendirme nedir?',
    prompt: 'Çeşitlendirme nedir? Eğitim amaçlı genel mantığını anlat; belirli ürün, oran veya al-sat önerisi verme.',
    tag: 'Risk yönetimi',
    level: LearnLevel.advanced,
    sensitive: true,
  ),
];

const int learnDefaultDurationMinutes = 5;
const int learnMinDurationMinutes = 3;
const int learnMaxDurationMinutes = 12;

/// The chat prompt for a predefined lesson. The suffix is added for the visual variant.
String learnLessonPrompt(LearnLesson lesson, {required bool visual}) {
  final suffix = visual ? ' Görsel olarak da anlat.' : '';
  return '${lesson.prompt} Bu bir ders anlatımıdır; ürün seçimi veya getiri iddiası yapma.$suffix';
}

/// Whole minutes between 3 and 12, or null when the field value is not allowed.
int? learnDurationMinutes(String raw) {
  final minutes = int.tryParse(raw.trim());
  if (minutes == null || minutes < learnMinDurationMinutes || minutes > learnMaxDurationMinutes) {
    return null;
  }
  return minutes;
}

/// The custom lesson request, in the pipe-separated shape the web sends.
String learnCustomLessonMessage({
  required String topic,
  required LearnLevel level,
  required int durationMinutes,
  required bool examples,
  required bool quiz,
  required bool visual,
}) {
  return <String>[
    'Özel ders oluştur',
    'Konu: $topic',
    'Seviye: ${level.name}',
    'Süre: $durationMinutes',
    'Örnekler: ${_yesNo(examples)}',
    'Mini quiz: ${_yesNo(quiz)}',
    'Görsel: ${_yesNo(visual)}',
  ].join(' | ');
}

/// First predefined lesson that has not been started yet, or null when all are started.
LearnLesson? learnNextLesson(Set<String> startedIds) {
  final pending = learnLessons.where((lesson) => !startedIds.contains(lesson.id));
  return pending.isEmpty ? null : pending.first;
}

String _yesNo(bool value) => value ? 'evet' : 'hayır';
