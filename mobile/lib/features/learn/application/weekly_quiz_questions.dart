/// One weekly finance literacy question. Educational only: no product, fund or buy/sell advice.
class WeeklyQuizQuestion {
  const WeeklyQuizQuestion({
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.explanation,
  });

  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String explanation;
}

/// Mirrors `WEEKLY_QUESTIONS` in `frontend/components/WeeklyQuizCard.tsx`, in the same order.
const List<WeeklyQuizQuestion> weeklyQuizQuestions = <WeeklyQuizQuestion>[
  WeeklyQuizQuestion(
    prompt: 'Para bankaya yatırıldığında faiz hangi yönde çalışır?',
    options: <String>[
      'Mevduat sahibinin lehine — banka ekstra kazanç öder.',
      'Banka müşteriden ek ücret talep eder.',
      'Hiçbir taraf için fark yaratmaz.',
    ],
    correctIndex: 0,
    explanation: 'Mevduatta banka, paranı bir süre kullanmak için sana faiz öder. Kredi kullanırken durum tersine döner ve faizi sen ödersin.',
  ),
  WeeklyQuizQuestion(
    prompt: "Yüksek enflasyon ortamında 'alım gücü' kavramına ne olur?",
    options: <String>['Genelde azalır.', 'Otomatik olarak artar.', 'Etkilenmez.'],
    correctIndex: 0,
    explanation: 'Enflasyon mal ve hizmet fiyatlarını artırdığı için aynı parayla daha az şey alınır; bu da alım gücünün azaldığı anlamına gelir.',
  ),
  WeeklyQuizQuestion(
    prompt: 'Acil durum fonu için genel olarak önerilen hedef tutar nedir?',
    options: <String>[
      'Aylık zorunlu giderlerin 3–6 katı.',
      'Yıllık gelirin yarısı.',
      'Üç günlük market giderine eşit bir tutar.',
    ],
    correctIndex: 0,
    explanation: 'Zorunlu giderleri (kira, fatura, market, taksit) 3–6 ay karşılayacak bir tampon yaygın kullanılan eşiktir. Tek gelirli aileler üst banda yakın hedef seçer.',
  ),
  WeeklyQuizQuestion(
    prompt: 'Kredi kartında sadece asgari ödeme yapmanın olası sonucu nedir?',
    options: <String>[
      'Kalan bakiye faizlenmeye devam eder ve borç zamanla büyüyebilir.',
      'Borç anında kapanır.',
      'Faiz oranı otomatik olarak sıfırlanır.',
    ],
    correctIndex: 0,
    explanation: 'Asgari ödeme sadece gecikmeyi önler; kalan bakiye bileşik faizle birlikte sonraki dönemlere aktarılır ve borç daha uzun sürede kapanır.',
  ),
  WeeklyQuizQuestion(
    prompt: "Zarf bütçesi yaklaşımında 'zarf' ne işe yarar?",
    options: <String>[
      'Her gider kategorisine ay başından önceden bir üst limit ayırır.',
      'Banka dekontlarını saklamak için kullanılır.',
      'Yatırım enstrümanlarının sınıflandırılmasıdır.',
    ],
    correctIndex: 0,
    explanation: 'Market, fatura, ulaşım gibi her kategoriye ay başından önceden limit konur; ay içinde harcama bu zarflar içinde tutulmaya çalışılır.',
  ),
  WeeklyQuizQuestion(
    prompt: "Bileşik faizde 'faizin faizi' ne anlama gelir?",
    options: <String>[
      'Önceki dönemin faizi yeni anaparaya eklenir ve sonraki faiz onun üzerinden hesaplanır.',
      'Bankaya iki kat komisyon ödenir.',
      'Faiz oranı her yıl yarıya iner.',
    ],
    correctIndex: 0,
    explanation: 'Anapara × (1 + faiz oranı) ^ dönem sayısı formülü, her dönem kazanılan faizin bir sonraki dönem anaparaya katılması anlamına gelir.',
  ),
  WeeklyQuizQuestion(
    prompt: 'Aylık 230 ₺ olan bir aboneliğin yıllık etkisi yaklaşık ne kadardır?',
    options: <String>['Yaklaşık 2.760 ₺.', 'Yaklaşık 460 ₺.', 'Yaklaşık 11.500 ₺.'],
    correctIndex: 0,
    explanation: '230 ₺ × 12 ay ≈ 2.760 ₺. Küçük tutarların yıllığa çevrilmesi gerçek bütçe etkisini netleştirir.',
  ),
  WeeklyQuizQuestion(
    prompt: "Karar verirken 'ihtiyaç' ve 'istek' farkı neden önemlidir?",
    options: <String>[
      'Önce ihtiyaçlar karşılanır; istekler bütçe ve hedefe göre ertelenebilir.',
      'İhtiyaçlar istekten daima daha pahalıdır.',
      'Aralarında pratik bir fark yoktur.',
    ],
    correctIndex: 0,
    explanation: 'İhtiyaçlar (kira, market, fatura) önceliklendirilir. İstekler (eğlence, yükseltme) bütçe ve birikim hedefiyle dengelenerek planlanır.',
  ),
  WeeklyQuizQuestion(
    prompt: "Tasarrufu sürdürülebilir kılmak için yaygın olarak önerilen 'önce ayır, sonra harca' yaklaşımının özü nedir?",
    options: <String>[
      'Maaş gelir gelmez belirli bir oranı otomatik olarak ayrı bir hesaba aktarmak.',
      'Ay sonunda kalan tutarı biriktirmek.',
      'Birikimi tamamen ihtimale bırakmak.',
    ],
    correctIndex: 0,
    explanation: 'Otomatik talimat ile maaş günü tasarruf hesabına aktarım yapmak; harcama eğiliminin geliri tamamen tüketmesini engeller.',
  ),
  WeeklyQuizQuestion(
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
