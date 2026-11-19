class Lesson {
  const Lesson({required this.title, required this.level, required this.body, required this.example});
  final String title;
  final String level;
  final String body;
  final String example;
}

class QuizQuestion {
  const QuizQuestion({required this.question, required this.options, required this.answerIndex});
  final String question;
  final List<String> options;
  final int answerIndex;
}

const List<Lesson> lessons = [
  Lesson(title: 'Kumbara nasıl büyür?', level: 'child', body: 'Kumbarana her hafta biraz para atarsan birikir. Biriktikçe istediğin oyuncağı almaya yaklaşırsın.', example: 'Her hafta 20 ₺ bırakırsan 10 haftada 200 ₺ olur.'),
  Lesson(title: 'İhtiyaç mı istek mi?', level: 'child', body: 'İhtiyaç olmadan yaşayamazsın; istek seni mutlu eder ama bekleyebilir.', example: 'Su ihtiyaç, dondurma istek.'),
  Lesson(title: 'Harçlık nasıl bölünür?', level: 'child', body: 'Harçlığını üç zarfa ayır: harca, biriktir, paylaş.', example: '100 ₺ harçlık: 60 harca, 30 kumbaraya, 10 paylaş.'),
  Lesson(title: 'Faiz nedir?', level: 'beginner', body: 'Faiz, paranın zamanla değer değişimidir. Biriktirirsen büyür, borçlanırsan artar.', example: 'Kumbarana 100 ₺ koydun, banka her ay 1 ₺ ekledi.'),
  Lesson(title: 'Enflasyon nedir?', level: 'beginner', body: 'Enflasyon fiyatların genel artışıdır. Aynı parayla daha az şey alınır.', example: 'Geçen yıl 100 ₺ olan ekmek bu yıl 110 ₺.'),
  Lesson(title: 'Bütçe nedir?', level: 'beginner', body: 'Bütçe, gelirini nasıl harcadığının planıdır. Önce ihtiyacı yaz, sonra isteği.', example: 'Aylık 10.000 ₺: 6.000 ihtiyaç, 2.000 birikim, 2.000 istek.'),
  Lesson(title: 'Tasarruf nedir?', level: 'beginner', body: 'Tasarruf, harcamayı isteyerek azaltıp geleceğe bırakmaktır.', example: 'Marketten planlı alışverişle ayda 500 ₺ bırakmak.'),
  Lesson(title: 'Kredi kartı asgari ödeme', level: 'intermediate', body: 'Asgari ödeme borcu faiziyle büyütür; borcun tamamını ödemek maliyeti düşürür.', example: '10.000 ₺ borca asgari ödemeyle çok daha uzun sürer.'),
  Lesson(title: 'Para piyasası fonu nedir?', level: 'intermediate', body: 'Fon, birçok kişinin parasının birikimli yatırım aracıdır; getiri garantisi vermez.', example: 'Fonu anlamak için örneklerle öğrenmek gerekir.'),
  Lesson(title: 'BES nedir?', level: 'advanced', body: 'Bireysel Emeklilik Sistemi, devlet katkılı uzun vadeli tasarruf sistemidir.', example: 'Erken başlamak bileşik getiriyi büyütür.'),
  Lesson(title: 'ETF nedir?', level: 'advanced', body: 'ETF, borsa fonudur; sepeti tek üründe takip eder.', example: 'Endeks ETF ile geniş piyasaya erişilir.'),
  Lesson(title: 'Acil durum fonu', level: 'advanced', body: '3–6 aylık gider kadar nakit tampon, borçlanma ihtiyacını azaltır.', example: '10.000 ₺ aylık giderde 30.000 ₺ tampon hedefi.'),
  Lesson(title: 'KKB skoru nedir?', level: 'intermediate', body: 'Kredi Kayıt Bürosu skor, ödeme alışkanlığının özetidir.', example: 'Düzenli ödeme skoru yükseltir.'),
  Lesson(title: 'TÜFE nedir?', level: 'intermediate', body: 'TÜFE, tüketici fiyat endeksidir; enflasyonun ölçüsüdür.', example: 'TÜFE %10 ise sepet %10 pahalandı.'),
  Lesson(title: 'FAST ve EFT nedir?', level: 'beginner', body: 'FAST anlık para transferi, EFT gün içinde kesintili transferdir.', example: 'Hemen göndermek için FAST tercih edilir.'),
  Lesson(title: 'Havale nedir?', level: 'beginner', body: 'Havale, banka üzerinden para göndermektir.', example: 'Kira havalesi her ay aynı gün gider.'),
  Lesson(title: 'Birikim hedefi nasıl kurulur?', level: 'intermediate', body: 'Hedef tutar, tarih ve aylık katkı birlikte planlanır.', example: '12.000 ₺ hedef, 6 ayda ayda 2.000 ₺.'),
];

const List<QuizQuestion> weeklyQuiz = [
  QuizQuestion(question: 'Kumbara neden önemlidir?', options: ['Görünmez olur', 'Parayı biriktirir', 'Harcamayı artırır'], answerIndex: 1),
  QuizQuestion(question: 'İhtiyaç hangisidir?', options: ['Dondurma', 'Su', 'Oyuncak'], answerIndex: 1),
  QuizQuestion(question: 'Harçlık nasıl bölünmeli?', options: ['Hepsini harca', 'Harca-biriktir-paylaş', 'Sakla'], answerIndex: 1),
  QuizQuestion(question: 'Faiz biriktirirken ne olur?', options: ['Azalır', 'Aynı kalır', 'Büyür'], answerIndex: 2),
  QuizQuestion(question: 'Enflasyonda aynı parayla ne olur?', options: ['Daha çok alınır', 'Daha az alınır', 'Değişmez'], answerIndex: 1),
  QuizQuestion(question: 'Bütçe ile ne yapılır?', options: ['Sadece harcanır', 'Plan yapılır', 'Borç alınır'], answerIndex: 1),
  QuizQuestion(question: 'Acil durum fonu ne kadar?', options: ['1 günlük', '3–6 aylık gider', 'Hiç gerek yok'], answerIndex: 1),
  QuizQuestion(question: 'Asgari ödeme ne yapar?', options: ['Borcu bitirir', 'Borcu büyütür', 'Faizi düşürür'], answerIndex: 1),
  QuizQuestion(question: 'FAST ne kadar hızlıdır?', options: ['Günler sürer', 'Anlık', 'Aylar sürer'], answerIndex: 1),
  QuizQuestion(question: 'Tasarruf ne ifade eder?', options: ['Daha çok harcamak', 'Geleceğe bırakmak', 'Borçlanmak'], answerIndex: 1),
];

const List<String> kidBadges = ['İlk Kumbara', 'Haftalık Yıldız', 'Tasarruf Avcısı', 'Koç Yardımcısı'];

const List<String> chatSuggestions = [
  'Bu ay markete ne kadar harcadım?',
  'Aboneliklerimi göster',
  '12 yaşındaki kızıma faiz nedir nasıl anlatırım?',
  'Harçlığımı nasıl biriktirim?',
  'Kredi kartının asgarisini ödesem ne olur?',
  'Bu ay nasıl gidiyoruz?',
];

String lessonPrompt(Lesson lesson) {
  return 'Bana finans okulunda "${lesson.title}" dersini anlat (seviye: ${lesson.level}). Somut örnek ile açıkla, kısa quiz ile bitir.';
}
