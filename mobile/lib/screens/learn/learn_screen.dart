import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_palette.dart';
import '../../core/widgets/ledger_widgets.dart';
import '../../state/app_state.dart';
import '../chat/chat_screen.dart';

/// Dersler / Öğren — `/learn` counterpart. Finans Okulu lessons are produced
/// by the coach agent: picking a lesson starts a chat with the level-aware
/// prompt (same flow as the web, which routes the lesson request to /chat).
class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key});

  static const _lessons = <(String, String, String)>[
    // (level, title, prompt)
    ('Başlangıç', 'Bütçe nedir, neden önemli?',
        'Bana başlangıç seviyesinde bütçe dersini anlat.'),
    ('Başlangıç', 'Gelir-gider takibi nasıl yapılır?',
        'Bana gelir-gider takibi dersini anlat.'),
    ('Başlangıç', 'Zarf yöntemiyle para yönetimi',
        'Bana zarf yöntemi dersini anlat.'),
    ('Orta', 'Acil durum fonu oluşturmak',
        'Bana acil durum fonu dersini anlat.'),
    ('Orta', 'Abonelik ve düzenli giderleri kontrol etmek',
        'Bana abonelik yönetimi dersini anlat.'),
    ('Orta', 'Birikim hedefi belirlemek',
        'Bana birikim hedefi belirleme dersini anlat.'),
    ('İleri', 'Faiz ve enflasyonun para üzerindeki etkisi',
        'Bana faiz ve enflasyon dersini anlat.'),
    ('İleri', 'Aile içinde finansal sorumluluk paylaşımı',
        'Bana aile içi finansal sorumluluk dersini anlat.'),
  ];

  static const _kidLessons = <(String, String)>[
    ('Para nedir, ne işe yarar?', 'Bana parayı anlatan bir ders ver.'),
    ('Kumbara nasıl doldurulur?', 'Bana para biriktirme dersini anlat.'),
    ('İstek mi, ihtiyaç mı?', 'İstek ve ihtiyaç farkını anlatan ders ver.'),
    ('Harçlığımı nasıl planlarım?', 'Harçlık planı dersini anlat.'),
  ];

  void _startLesson(BuildContext context, String prompt) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatScreen(pendingMessage: prompt),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    final state = context.watch<AppState>();
    final isKid = state.isKidMode;

    if (isKid) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const LedgerSectionHeader(title: 'Öğren'),
          for (final (title, prompt) in _kidLessons)
            LedgerCard(
              ledgerLines: false,
              margin: const EdgeInsets.only(bottom: 10),
              onTap: () => _startLesson(context, prompt),
              child: Row(
                children: [
                  const Text('🎓', style: TextStyle(fontSize: 24)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(title,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5)),
                  ),
                  Icon(Icons.play_circle_outline,
                      color: palette.primary),
                ],
              ),
            ),
        ],
      );
    }

    final levels = <String, List<(String, String, String)>>{};
    for (final l in _lessons) {
      levels.putIfAbsent(l.$1, () => []).add(l);
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        LedgerCard(
          color: palette.accent.withValues(alpha: 0.12),
          margin: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const StampLabel('Finans Okulu'),
              const SizedBox(height: 8),
              Text(
                'Seviyene göre hazırlanmış dersler. Bir derse dokun, '
                'Koç sana anlatsın.',
                style: TextStyle(
                  fontSize: 13,
                  color: palette.mutedForeground,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => _startLesson(
                  context,
                  'Bana özel bir finans dersi hazırla: ',
                ),
                icon: const Icon(Icons.auto_awesome, size: 18),
                label: const Text('Özel ders iste'),
              ),
            ],
          ),
        ),
        for (final entry in levels.entries) ...[
          LedgerSectionHeader(title: entry.key),
          for (final (_, title, prompt) in entry.value)
            LedgerCard(
              ledgerLines: false,
              margin: const EdgeInsets.only(bottom: 10),
              onTap: () => _startLesson(context, prompt),
              child: Row(
                children: [
                  Icon(Icons.menu_book_outlined,
                      color: palette.primary, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(title,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14)),
                  ),
                  Icon(Icons.play_circle_outline,
                      color: palette.primary),
                ],
              ),
            ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}
