import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';

/// Starter questions, as on the web (`ADULT_SUGGESTIONS` / `KID_SUGGESTIONS`).
const List<String> adultChatSuggestions = <String>[
  'Bu ay markete ne kadar harcadım?',
  'Market harcamam ay ay nasıl değişti?',
  'Hedeflerimi göster',
  'Aboneliklerim nasıl gidiyor?',
  'Çocuğuma faiz nedir kumbarayla anlat',
];

const List<String> kidChatSuggestions = <String>[
  'Harçlığımı nasıl biriktiririm?',
  'Faiz nedir, kumbarayla anlatır mısın?',
  'Bu ay nereye para harcamışım?',
  'Bayram paramı nasıl saklamalıyım?',
];

const String _adultTitle = 'Koç akışı hazır';
const String _adultBody =
    'Son sohbetin varsa burada açılır; yeni konuşma başlatmak için üstteki düğmeyi kullanabilirsin.';
const String _kidTitle = 'Koçun seni dinliyor';
const String _kidBody =
    "Harçlığın, kumbaran veya merak ettiğin bir şey hakkında soru sorabilirsin. Örneğin: 'Faiz nedir?' ya da 'Harçlığımı nasıl biriktiririm?'";
const String _promptsEyebrow = 'Deneyebileceğin sorular';

/// Intro card shown before the first message. The starter questions fill the
/// composer when tapped; they are not sent automatically (as on the web).
class ChatEmptyState extends StatelessWidget {
  const ChatEmptyState({
    super.key,
    required this.isKid,
    required this.suggestions,
    required this.onSuggestion,
  });

  final bool isKid;
  final List<String> suggestions;
  final void Function(String suggestion) onSuggestion;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodyMedium?.copyWith(color: palette.mutedForeground);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        ReceiptTape(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.smart_toy_outlined, size: 28, color: palette.primary),
              const SizedBox(height: 14),
              Text(isKid ? _kidTitle : _adultTitle, style: textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(isKid ? _kidBody : _adultBody, style: muted),
              const SizedBox(height: 18),
              Row(
                children: <Widget>[
                  Icon(Icons.auto_awesome, size: 14, color: palette.primary),
                  const SizedBox(width: 6),
                  Text(
                    upperTr(_promptsEyebrow),
                    style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final suggestion in suggestions)
                    ActionChip(
                      label: Text(suggestion),
                      onPressed: () => onSuggestion(suggestion),
                      backgroundColor: palette.card,
                      side: BorderSide(color: palette.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(palette.radius),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
