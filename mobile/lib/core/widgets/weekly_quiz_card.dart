import 'dart:convert';

import 'package:flutter/material.dart';

import '../storage/session_store.dart';
import '../theme/app_palette.dart';
import 'ledger_widgets.dart';

/// Haftalık finans sorusu — direct port of the web `WeeklyQuizCard`.
/// Curated literacy questions rotate by ISO week; the answered state is
/// persisted under the same `cuzdan-kocu.weekly-quiz` storage key so the
/// two clients stay interchangeable.
class WeeklyQuizCard extends StatefulWidget {
  const WeeklyQuizCard({super.key});

  @override
  State<WeeklyQuizCard> createState() => _WeeklyQuizCardState();
}

class _Question {
  const _Question(this.prompt, this.options, this.explanation);

  final String prompt;
  final List<String> options;
  final String explanation;

  static const correctIndex = 0;
}

// Same curated list as WEEKLY_QUESTIONS on the web — educational only,
// no product/fund recommendation (P7, A-4).
const _questions = [
  _Question(
    "Para bankaya yatırıldığında faiz hangi yönde çalışır?",
    [
      "Mevduat sahibinin lehine — banka ekstra kazanç öder.",
      "Banka müşteriden ek ücret talep eder.",
      "Hiçbir taraf için fark yaratmaz.",
    ],
    "Mevduatta banka, paranı bir süre kullanmak için sana faiz öder. "
        "Kredi kullanırken durum tersine döner ve faizi sen ödersin.",
  ),
  _Question(
    "Yüksek enflasyon ortamında 'alım gücü' kavramına ne olur?",
    ["Genelde azalır.", "Otomatik olarak artar.", "Etkilenmez."],
    "Enflasyon mal ve hizmet fiyatlarını artırdığı için aynı parayla "
        "daha az şey alınır; bu da alım gücünün azaldığı anlamına gelir.",
  ),
  _Question(
    "Acil durum fonu için genel olarak önerilen hedef tutar nedir?",
    [
      "Aylık zorunlu giderlerin 3–6 katı.",
      "Yıllık gelirin yarısı.",
      "Üç günlük market giderine eşit bir tutar.",
    ],
    "Zorunlu giderleri (kira, fatura, market, taksit) 3–6 ay karşılayacak "
        "bir tampon yaygın kullanılan eşiktir.",
  ),
  _Question(
    "Kredi kartında sadece asgari ödeme yapmanın olası sonucu nedir?",
    [
      "Kalan bakiye faizlenmeye devam eder ve borç zamanla büyüyebilir.",
      "Borç anında kapanır.",
      "Faiz oranı otomatik olarak sıfırlanır.",
    ],
    "Asgari ödeme sadece gecikmeyi önler; kalan bakiye bileşik faizle "
        "birlikte sonraki dönemlere aktarılır.",
  ),
  _Question(
    "Zarf bütçesi yaklaşımında 'zarf' ne işe yarar?",
    [
      "Her gider kategorisine ay başından önceden bir üst limit ayırır.",
      "Banka dekontlarını saklamak için kullanılır.",
      "Yatırım enstrümanlarının sınıflandırılmasıdır.",
    ],
    "Her kategoriye ay başından önceden limit konur; ay içinde harcama "
        "bu zarflar içinde tutulmaya çalışılır.",
  ),
  _Question(
    "Bileşik faizde 'faizin faizi' ne anlama gelir?",
    [
      "Önceki dönemin faizi yeni anaparaya eklenir ve sonraki faiz "
          "onun üzerinden hesaplanır.",
      "Bankaya iki kat komisyon ödenir.",
      "Faiz oranı her yıl yarıya iner.",
    ],
    "Anapara × (1 + faiz oranı) ^ dönem sayısı; her dönem kazanılan "
        "faizin bir sonraki dönem anaparaya katılması demektir.",
  ),
  _Question(
    "Aylık 230 ₺ olan bir aboneliğin yıllık etkisi yaklaşık ne kadardır?",
    ["Yaklaşık 2.760 ₺.", "Yaklaşık 460 ₺.", "Yaklaşık 11.500 ₺."],
    "230 ₺ × 12 ay ≈ 2.760 ₺. Küçük tutarların yıllığa çevrilmesi "
        "gerçek bütçe etkisini netleştirir.",
  ),
  _Question(
    "Karar verirken 'ihtiyaç' ve 'istek' farkı neden önemlidir?",
    [
      "Önce ihtiyaçlar karşılanır; istekler bütçe ve hedefe göre "
          "ertelenebilir.",
      "İhtiyaçlar istekten daima daha pahalıdır.",
      "Aralarında pratik bir fark yoktur.",
    ],
    "İhtiyaçlar (kira, market, fatura) önceliklendirilir. İstekler "
        "bütçe ve birikim hedefiyle dengelenerek planlanır.",
  ),
  _Question(
    "'Önce ayır, sonra harca' yaklaşımının özü nedir?",
    [
      "Maaş gelir gelmez belirli bir oranı otomatik olarak ayrı bir "
          "hesaba aktarmak.",
      "Ay sonunda kalan tutarı biriktirmek.",
      "Birikim ihtimale bırakmak.",
    ],
    "Otomatik talimatla maaş günü tasarruf hesabına aktarım; harcama "
        "eğiliminin geliri tüketmesini engeller.",
  ),
  _Question(
    "Kredi kartı ekstresinde 'son ödeme tarihi' neyi gösterir?",
    [
      "Faiz veya gecikme cezası doğmadan ödeme yapılması gereken son "
          "günü.",
      "Kartın ilk kullanıldığı tarihi.",
      "Banka şubesinin kapanış tarihini.",
    ],
    "Son ödeme tarihinden önce yapılan ödeme gecikme cezası veya faiz "
        "oluşturmaz.",
  ),
];

const _storageKey = 'cuzdan-kocu.weekly-quiz';

/// ISO-8601 week id ("2025-W42") — same rotation seed as the web's
/// `getIsoWeekId` so both clients show the same question each week.
String _isoWeekId(DateTime date) {
  final target = DateTime.utc(date.year, date.month, date.day);
  final dayNumber = (target.weekday) % 7; // Mon=1..Sun=7 → 0..6
  final shifted = target.subtract(Duration(days: dayNumber - 3));
  final firstThursday = DateTime.utc(shifted.year, 1, 4);
  final weekNumber = 1 +
      (((shifted.difference(firstThursday).inDays / 86400000) -
                  3 +
                  (firstThursday.weekday % 7)) /
              7)
          .round();
  return '${shifted.year}-W${weekNumber.toString().padLeft(2, '0')}';
}

class _WeeklyQuizCardState extends State<WeeklyQuizCard> {
  String? _weekId;
  int? _selected;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = _isoWeekId(DateTime.now());
    int? answered;
    try {
      final raw = (await SessionStore.prefs).getString(_storageKey);
      if (raw != null) {
        final parsed = jsonDecode(raw) as Map<String, dynamic>;
        if (parsed['weekId'] == id) {
          answered = parsed['answeredIndex'] as int?;
        }
      }
    } catch (_) {/* malformed storage ignored like the web */}
    if (mounted) {
      setState(() {
        _weekId = id;
        _selected = answered;
      });
    }
  }

  Future<void> _answer(int index) async {
    if (_selected != null) return;
    setState(() => _selected = index);
    try {
      await (await SessionStore.prefs).setString(
        _storageKey,
        jsonEncode({
          'weekId': _weekId,
          'answeredIndex': index,
          'correct': index == _Question.correctIndex,
        }),
      );
    } catch (_) {/* best-effort persistence */}
  }

  @override
  Widget build(BuildContext context) {
    if (_weekId == null) return const SizedBox.shrink();
    final palette = AppPaletteScope.of(context);
    final weekNum = int.tryParse(_weekId!.split('W').last) ?? 0;
    final question = _questions[weekNum % _questions.length];
    final answered = _selected != null;
    final correct = _selected == _Question.correctIndex;

    return ReceiptTape(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const StampLabel('Haftanın Sorusu'),
          const SizedBox(height: 10),
          Text(
            question.prompt,
            style: const TextStyle(
                fontWeight: FontWeight.w800, fontSize: 14.5, height: 1.35),
          ),
          const SizedBox(height: 10),
          for (final (i, option) in question.options.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: InkWell(
                onTap: answered ? null : () => _answer(i),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: !answered
                        ? palette.secondary.withValues(alpha: 0.35)
                        : i == _Question.correctIndex
                            ? palette.primary.withValues(alpha: 0.15)
                            : i == _selected
                                ? palette.destructive
                                    .withValues(alpha: 0.12)
                                : palette.muted.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: !answered
                          ? palette.border.withValues(alpha: 0.7)
                          : i == _Question.correctIndex
                              ? palette.primary
                              : i == _selected
                                  ? palette.destructive
                                  : palette.border.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(option,
                            style: const TextStyle(
                                fontSize: 12.5, height: 1.3)),
                      ),
                      if (answered && i == _Question.correctIndex)
                        Icon(Icons.check_circle,
                            size: 17, color: palette.primary)
                      else if (answered && i == _selected)
                        Icon(Icons.cancel,
                            size: 17, color: palette.destructive),
                    ],
                  ),
                ),
              ),
            ),
          if (answered) ...[
            const SizedBox(height: 4),
            Text(
              correct ? 'Doğru! 🎉' : 'Bu sefer olmadı — haftaya yeni soru.',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
                color: correct ? palette.primary : palette.destructive,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              question.explanation,
              style: TextStyle(
                fontSize: 12,
                height: 1.4,
                color: palette.mutedForeground,
              ),
            ),
          ] else
            Text(
              'Bir şıkka dokun; cevap haftalık olarak yenilenir.',
              style: TextStyle(
                  fontSize: 11, color: palette.mutedForeground),
            ),
        ],
      ),
    );
  }
}
