/// Finance School (Finans Okulu) catalog & Weekly Quiz models with 100% verbatim web parity.
enum LessonLevel {
  child('child', 'Çocuk'),
  beginner('beginner', 'Başlangıç'),
  intermediate('intermediate', 'Orta'),
  advanced('advanced', 'İleri');

  const LessonLevel(this.apiValue, this.labelTR);
  final String apiValue;
  final String labelTR;
}

class FinancialLesson {
  const FinancialLesson({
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
  final LessonLevel level;
  final bool sensitive;

  String buildChatPrompt({required bool visual}) {
    final suffix = visual ? ' Görsel olarak da anlat.' : '';
    return '$prompt Bu bir ders anlatımıdır; ürün seçimi veya getiri iddiası yapma.$suffix';
  }
}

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

const List<FinancialLesson> kFinancialLessons = <FinancialLesson>[
  // Çocuk (3)
  FinancialLesson(
    id: 'kumbara',
    title: 'Kumbara nasıl büyür?',
    prompt: 'Kumbara nasıl büyür? Harçlık ve küçük hedef örnekleriyle çocuk dilinde anlat.',
    tag: 'Harçlık',
    level: LessonLevel.child,
  ),
  FinancialLesson(
    id: 'ihtiyac-istek',
    title: 'İhtiyaç mı, istek mi?',
    prompt: 'İhtiyaç ile istek arasındaki fark nedir? Atıştırmalık, oyuncak ve okul eşyası örnekleriyle çocuk dilinde anlat.',
    tag: 'Karar verme',
    level: LessonLevel.child,
  ),
  FinancialLesson(
    id: 'harclik-plani',
    title: 'Harçlık nasıl bölünür?',
    prompt: 'Harçlık nasıl bölünür? Harcama, birikim ve paylaşma kavanozları örneğiyle çocuk dilinde anlat.',
    tag: 'Planlama',
    level: LessonLevel.child,
  ),
  // Başlangıç (6)
  FinancialLesson(
    id: 'faiz',
    title: 'Faiz nedir?',
    prompt: 'Faiz nedir? Günlük hayattan basit örneklerle açıkla.',
    tag: 'Temel kavram',
    level: LessonLevel.beginner,
  ),
  FinancialLesson(
    id: 'enflasyon',
    title: 'Enflasyon nedir?',
    prompt: 'Enflasyon nedir? Aile bütçesi üzerinden anlat.',
    tag: 'Günlük hayat',
    level: LessonLevel.beginner,
  ),
  FinancialLesson(
    id: 'butce',
    title: 'Bütçe nedir?',
    prompt: 'Bütçe nedir? Zarf bütçesi örneğiyle anlat.',
    tag: 'Planlama',
    level: LessonLevel.beginner,
  ),
  FinancialLesson(
    id: 'tasarruf',
    title: 'Tasarruf nedir?',
    prompt: 'Tasarruf nedir? Küçük alışkanlıklarla nasıl başlanır anlat.',
    tag: 'Hedefler',
    level: LessonLevel.beginner,
  ),
  FinancialLesson(
    id: 'gelir-gider',
    title: 'Gelir ve gider farkı nedir?',
    prompt: 'Gelir ve gider farkı nedir? Aylık aile bütçesi üzerinden basitçe anlat.',
    tag: 'Temel bütçe',
    level: LessonLevel.beginner,
  ),
  FinancialLesson(
    id: 'acil-durum-fonu',
    title: 'Acil durum fonu nedir?',
    prompt: 'Acil durum fonu nedir? Beklenmedik tamir ve sağlık gideri örnekleriyle neden gerekli olduğunu anlat.',
    tag: 'Güvence',
    level: LessonLevel.beginner,
  ),
  // Orta (4)
  FinancialLesson(
    id: 'asgari-odeme',
    title: 'Kredi kartı asgari ödeme nedir?',
    prompt: 'Kredi kartı asgari ödeme nedir? Risklerini basitçe anlat.',
    tag: 'Borç yönetimi',
    level: LessonLevel.intermediate,
  ),
  FinancialLesson(
    id: 'nakit-akisi',
    title: 'Nakit akışı nasıl okunur?',
    prompt: 'Nakit akışı nasıl okunur? Gelir, gider ve tekrarlayan ödemelerle açıkla.',
    tag: 'Analiz',
    level: LessonLevel.intermediate,
  ),
  FinancialLesson(
    id: 'abonelik-takibi',
    title: 'Abonelikleri neden takip etmeliyiz?',
    prompt: 'Abonelikleri neden takip etmeliyiz? Tekrarlayan küçük ödemelerin bütçeye etkisini örneklerle anlat.',
    tag: 'Alışkanlıklar',
    level: LessonLevel.intermediate,
  ),
  FinancialLesson(
    id: 'ekstre-okuma',
    title: 'Kredi kartı ekstresi nasıl okunur?',
    prompt: 'Kredi kartı ekstresi nasıl okunur? Dönem borcu, asgari ödeme, son ödeme tarihi ve faiz bölümlerini sade biçimde açıkla.',
    tag: 'Borç okuryazarlığı',
    level: LessonLevel.intermediate,
  ),
  // İleri (4, educational only)
  FinancialLesson(
    id: 'bilesik-faiz',
    title: 'Bileşik faiz nedir?',
    prompt: 'Bileşik faiz nedir? Eğitim amaçlı, zaman içindeki büyümeyi basit sayısal örnekle anlat; belirli ürün adı veya getiri iddiası kullanma.',
    tag: 'Zaman etkisi',
    level: LessonLevel.advanced,
    sensitive: true,
  ),
  FinancialLesson(
    id: 'para-piyasasi-fonu',
    title: 'Para piyasası fonu nedir?',
    prompt: 'Para piyasası fonu nedir? Eğitim amaçlı, günlük hayattan örneklerle genel işleyişini ve risklerini anlat; belirli ürün adı veya getiri iddiası kullanma.',
    tag: 'Yatırım kavramı',
    level: LessonLevel.advanced,
    sensitive: true,
  ),
  FinancialLesson(
    id: 'risk-vade',
    title: 'Risk ve vade ilişkisi nedir?',
    prompt: 'Risk ve vade ilişkisi nedir? Eğitim amaçlı genel kavramları anlat; belirli ürün veya al-sat önerisi verme.',
    tag: 'Risk okuryazarlığı',
    level: LessonLevel.advanced,
    sensitive: true,
  ),
  FinancialLesson(
    id: 'cesitlendirme',
    title: 'Çeşitlendirme nedir?',
    prompt: 'Çeşitlendirme nedir? Eğitim amaçlı genel mantığını anlat; belirli ürün, oran veya al-sat önerisi verme.',
    tag: 'Risk yönetimi',
    level: LessonLevel.advanced,
    sensitive: true,
  ),
];

const List<WeeklyQuestion> kWeeklyQuestions = <WeeklyQuestion>[
  WeeklyQuestion(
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
  WeeklyQuestion(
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
  WeeklyQuestion(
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
  WeeklyQuestion(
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
  WeeklyQuestion(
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
  WeeklyQuestion(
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
  WeeklyQuestion(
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
  WeeklyQuestion(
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
  WeeklyQuestion(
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
  WeeklyQuestion(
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
