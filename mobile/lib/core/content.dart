// Static content ported from the web app: lessons, weekly quiz,
// kid badges, household benchmarks, chat suggestions, onboarding tour.
// All user-facing text is Turkish, exactly as on the web.

// --- Finance school lessons (FinancialLessonsClient) ---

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

const Map<String, String> levelLabels = {
  'child': 'Çocuk',
  'beginner': 'Başlangıç',
  'intermediate': 'Orta',
  'advanced': 'İleri',
};

const List<Lesson> lessons = [
  Lesson(
    id: 'kumbara',
    title: 'Kumbara nasıl büyür?',
    prompt:
        'Kumbara nasıl büyür? Harçlık ve küçük hedef örnekleriyle çocuk dilinde anlat.',
    tag: 'Harçlık',
    level: 'child',
  ),
  Lesson(
    id: 'ihtiyac-istek',
    title: 'İhtiyaç mı, istek mi?',
    prompt:
        'İhtiyaç ile istek arasındaki fark nedir? Atıştırmalık, oyuncak ve okul eşyası örnekleriyle çocuk dilinde anlat.',
    tag: 'Karar verme',
    level: 'child',
  ),
  Lesson(
    id: 'harclik-plani',
    title: 'Harçlık nasıl bölünür?',
    prompt:
        'Harçlık nasıl bölünür? Harcama, birikim ve paylaşma kavanozları örneğiyle çocuk dilinde anlat.',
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
    prompt:
        'Gelir ve gider farkı nedir? Aylık aile bütçesi üzerinden basitçe anlat.',
    tag: 'Temel bütçe',
    level: 'beginner',
  ),
  Lesson(
    id: 'acil-durum-fonu',
    title: 'Acil durum fonu nedir?',
    prompt:
        'Acil durum fonu nedir? Beklenmedik tamir ve sağlık gideri örnekleriyle neden gerekli olduğunu anlat.',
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
    prompt:
        'Nakit akışı nasıl okunur? Gelir, gider ve tekrarlayan ödemelerle açıkla.',
    tag: 'Analiz',
    level: 'intermediate',
  ),
  Lesson(
    id: 'abonelik-takibi',
    title: 'Abonelikleri neden takip etmeliyiz?',
    prompt:
        'Abonelikleri neden takip etmeliyiz? Tekrarlayan küçük ödemelerin bütçeye etkisini örneklerle anlat.',
    tag: 'Alışkanlıklar',
    level: 'intermediate',
  ),
  Lesson(
    id: 'ekstre-okuma',
    title: 'Kredi kartı ekstresi nasıl okunur?',
    prompt:
        'Kredi kartı ekstresi nasıl okunur? Dönem borcu, asgari ödeme, son ödeme tarihi ve faiz bölümlerini sade biçimde açıkla.',
    tag: 'Borç okuryazarlığı',
    level: 'intermediate',
  ),
  Lesson(
    id: 'bilesik-faiz',
    title: 'Bileşik faiz nedir?',
    prompt:
        'Bileşik faiz nedir? Eğitim amaçlı, zaman içindeki büyümeyi basit sayısal örnekle anlat; belirli ürün adı veya getiri iddiası kullanma.',
    tag: 'Zaman etkisi',
    level: 'advanced',
    sensitive: true,
  ),
  Lesson(
    id: 'para-piyasasi-fonu',
    title: 'Para piyasası fonu nedir?',
    prompt:
        'Para piyasası fonu nedir? Eğitim amaçlı, günlük hayattan örneklerle genel işleyişini ve risklerini anlat; belirli ürün adı veya getiri iddiası kullanma.',
    tag: 'Yatırım kavramı',
    level: 'advanced',
    sensitive: true,
  ),
  Lesson(
    id: 'risk-vade',
    title: 'Risk ve vade ilişkisi nedir?',
    prompt:
        'Risk ve vade ilişkisi nedir? Eğitim amaçlı genel kavramları anlat; belirli ürün veya al-sat önerisi verme.',
    tag: 'Risk okuryazarlığı',
    level: 'advanced',
    sensitive: true,
  ),
  Lesson(
    id: 'cesitlendirme',
    title: 'Çeşitlendirme nedir?',
    prompt:
        'Çeşitlendirme nedir? Eğitim amaçlı genel mantığını anlat; belirli ürün, oran veya al-sat önerisi verme.',
    tag: 'Risk yönetimi',
    level: 'advanced',
    sensitive: true,
  ),
];

String lessonPrompt(Lesson lesson, bool visual) {
  final suffix = visual ? ' Görsel olarak da anlat.' : '';
  return '${lesson.prompt} Bu bir ders anlatımıdır; ürün seçimi veya getiri iddiası yapma.$suffix';
}

// --- Weekly quiz (WeeklyQuizCard) ---

class QuizQuestion {
  const QuizQuestion({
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

const List<QuizQuestion> weeklyQuestions = [
  QuizQuestion(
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
  QuizQuestion(
    id: 'enflasyon-alim-gucu',
    prompt: "Yüksek enflasyon ortamında 'alım gücü' kavramına ne olur?",
    options: ['Genelde azalır.', 'Otomatik olarak artar.', 'Etkilenmez.'],
    correctIndex: 0,
    explanation:
        'Enflasyon mal ve hizmet fiyatlarını artırdığı için aynı parayla daha az şey alınır; bu da alım gücünün azaldığı anlamına gelir.',
  ),
  QuizQuestion(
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
  QuizQuestion(
    id: 'asgari-tuzak',
    prompt: "Kredi kartında sadece asgari ödeme yapmanın olası sonucu nedir?",
    options: [
      'Kalan bakiye faizlenmeye devam eder ve borç zamanla büyüyebilir.',
      'Borç anında kapanır.',
      'Faiz oranı otomatik olarak sıfırlanır.',
    ],
    correctIndex: 0,
    explanation:
        'Asgari ödeme sadece gecikmeyi önler; kalan bakiye bileşik faizle birlikte sonraki dönemlere aktarılır ve borç daha uzun sürede kapanır.',
  ),
  QuizQuestion(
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
  QuizQuestion(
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
  QuizQuestion(
    id: 'abonelik-yillik',
    prompt: 'Aylık 230 ₺ olan bir aboneliğin yıllık etkisi yaklaşık ne kadardır?',
    options: ['Yaklaşık 2.760 ₺.', 'Yaklaşık 460 ₺.', 'Yaklaşık 11.500 ₺.'],
    correctIndex: 0,
    explanation:
        '230 ₺ × 12 ay ≈ 2.760 ₺. Küçük tutarların yıllığa çevrilmesi gerçek bütçe etkisini netleştirir.',
  ),
  QuizQuestion(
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
  QuizQuestion(
    id: 'tasarruf-onsira',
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
  QuizQuestion(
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

/// ISO week id (`2026-W37`) used as rotation seed + storage key.
String isoWeekId(DateTime date) {
  final target = DateTime.utc(date.year, date.month, date.day);
  final dayNumber = (target.weekday + 6) % 7;
  final thursday = target.add(Duration(days: 3 - dayNumber));
  final firstThursday = DateTime.utc(thursday.year, 1, 4);
  final weekNumber =
      1 + (((thursday.difference(firstThursday).inDays - 3 + ((firstThursday.weekday + 6) % 7)) / 7).round());
  return '${thursday.year}-W${weekNumber.toString().padLeft(2, '0')}';
}

QuizQuestion questionForWeek(String weekId) {
  final match = RegExp(r'W(\d{1,2})').firstMatch(weekId);
  final week = match == null ? 0 : int.parse(match.group(1)!);
  return weeklyQuestions[week % weeklyQuestions.length];
}

// --- Kid badges (KidBadgesShelf) ---

class BadgeDefinition {
  const BadgeDefinition({
    required this.id,
    required this.title,
    required this.detail,
  });

  final String id;
  final String title;
  final String detail;
}

const List<BadgeDefinition> kidBadges = [
  BadgeDefinition(id: 'first_move', title: 'İlk hareket', detail: 'İlk işlemini kaydettin.'),
  BadgeDefinition(id: 'receipt_hero', title: 'Fiş kahramanı', detail: 'Bir fişi taradın.'),
  BadgeDefinition(id: 'budget_warden', title: 'Bütçe denetçisi', detail: 'Bu ay kumbaran artıda.'),
  BadgeDefinition(id: 'goal_keeper', title: 'Hedef bekçisi', detail: 'Bir hedefi yarıyı geçirdin.'),
  BadgeDefinition(id: 'piggy_filler', title: 'Kumbara dolduran', detail: 'Birikim hedefine katkı yaptın.'),
  BadgeDefinition(id: 'lesson_curious', title: 'Ders meraklısı', detail: 'İlk dersi açtın.'),
];

// --- Household benchmarks (BenchmarksCard, illustrative only) ---

const Map<String, double> householdBenchmarks = {
  'market': 4500,
  'fatura': 2200,
  'ulasim': 1800,
  'ulaşım': 1800,
  'okul': 1500,
  'egitim': 1500,
  'eğitim': 1500,
  'harclik': 900,
  'harçlık': 900,
  'yemek': 1600,
  'akaryakit': 1700,
  'akaryakıt': 1700,
  'telekom': 600,
  'ev': 3000,
  'eğlence': 700,
  'eglence': 700,
};

double? matchBenchmark(String categoryName) {
  final key = categoryName.toLowerCase().trim();
  if (householdBenchmarks.containsKey(key)) return householdBenchmarks[key];
  for (final entry in householdBenchmarks.entries) {
    if (key.contains(entry.key)) return entry.value;
  }
  return null;
}

// --- Chat suggestions (ChatStream) ---

const List<String> adultSuggestions = [
  'Bu ay markete ne kadar harcadım?',
  'Market harcamam ay ay nasıl değişti?',
  'Hedeflerimi göster',
  'Aboneliklerim nasıl gidiyor?',
  'Çocuğuma faiz nedir kumbarayla anlat',
];

const List<String> kidSuggestions = [
  'Harçlığımı nasıl biriktiririm?',
  'Faiz nedir, kumbarayla anlatır mısın?',
  'Bu ay nereye para harcamışım?',
  'Bayram paramı nasıl saklamalıyım?',
];

// --- Onboarding tour (OnboardingTour) ---

class TourStep {
  const TourStep({
    required this.eyebrow,
    required this.title,
    required this.body,
    this.ctaLabel,
    this.ctaTab,
  });

  final String eyebrow;
  final String title;
  final String body;
  final String? ctaLabel;
  final int? ctaTab;
}

const List<TourStep> tourSteps = [
  TourStep(
    eyebrow: 'Hoş geldin',
    title: "Cüzdan Koçu'nun mini turuna hazır mısın?",
    body: '30 saniyede uygulamanın 4 ana parçasını gezeceğiz: işlemler, koç sohbeti, hedefler ve dersler. İstediğin an atlayabilirsin.',
  ),
  TourStep(
    eyebrow: '1. İşlemler',
    title: 'Gelir, gider ve fiş tek yerde toplanır',
    body: 'Tek seferlik harcamayı, tekrarlayan ödemeyi veya bir fişin fotoğrafını İşlemler ekranından girersin. OCR fişi otomatik kategorize eder.',
    ctaLabel: 'İşlemlere git',
    ctaTab: 1,
  ),
  TourStep(
    eyebrow: '2. Koç sohbeti',
    title: 'Soru sor — koç verine bakarak cevaplar',
    body: "Sohbette 'Bu ay markete ne kadar harcadım?', 'Hedeflerimi göster' gibi sorular yazabilirsin. Koç senin verine erişir, başkasınınkine değil.",
    ctaLabel: 'Sohbete git',
    ctaTab: 3,
  ),
  TourStep(
    eyebrow: '3. Hedefler ve zarflar',
    title: 'Tatil, eğitim, market — her hedef ve zarf burada',
    body: 'Birikim hedefi belirli bir tutara ulaşmak için para ayırır; tasarruf hedefi bir gider kategorisini kontrollü azaltır. Zarflar ay başı bütçeyi parçalara böler.',
    ctaLabel: 'Hedeflere git',
    ctaTab: 2,
  ),
  TourStep(
    eyebrow: '4. Dersler',
    title: 'Finans Okulu kısa, somut anlatımlarla yanında',
    body: 'Faiz, enflasyon, asgari ödeme gibi başlıkları sohbet üzerinden açar; çocuk modunda kumbara ve harçlık örnekleriyle gelir. Bu hafta sorusu da burada.',
    ctaLabel: 'Dersleri aç',
    ctaTab: 4,
  ),
];
