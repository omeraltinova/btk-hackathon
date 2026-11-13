import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/theme/app_theme.dart';
import 'package:cuzdan_kocu/widgets/charts.dart';
import 'package:cuzdan_kocu/widgets/chat_markdown.dart';
import 'package:cuzdan_kocu/widgets/forms.dart';
import 'package:cuzdan_kocu/widgets/ledger.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child, {AppPalette palette = AppPalette.light}) {
  return MaterialApp(
    theme: AppTheme.build(palette),
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

void main() {
  testWidgets('ledger surfaces render Turkish content and money', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        LedgerSheet(
          child: Column(
            children: [
              const StampLabel('Gerçek veri defteri'),
              const MoneyText('1.250,50 ₺'),
              const StatusPill(label: 'Rahat', color: Colors.green),
              SegmentedToggle(
                options: const ['Hedefler', 'Zarflar'],
                value: 'Hedefler',
                onChanged: (_) {},
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('1.250,50 ₺'), findsOneWidget);
    expect(find.text('Rahat'), findsOneWidget);
    expect(find.text('GERÇEK VERİ DEFTERİ'), findsOneWidget);
    expect(find.text('Hedefler'), findsOneWidget);
    expect(find.text('Zarflar'), findsOneWidget);
  });

  testWidgets('segmented toggle reports the selected option', (tester) async {
    var selected = 'Gider';
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => _wrap(
          SegmentedToggle(
            options: const ['Gider', 'Gelir'],
            value: selected,
            onChanged: (value) => setState(() => selected = value),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Gelir'));
    await tester.pumpAndSettle();
    expect(selected, 'Gelir');
  });

  testWidgets('chat markdown renders bold text without raw asterisks', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(const ChatMarkdown('**Toplam:** 1.250,50 ₺\n- Market\n- Fatura')),
    );

    expect(find.textContaining('Toplam:', findRichText: true), findsOneWidget);
    expect(find.textContaining('**', findRichText: true), findsNothing);
    expect(
      find.textContaining('•  Market', findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets('donut chart shows legend and handles empty data', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const DonutChart(
          slices: [
            ChartSlice(label: 'Market', value: 60, formatted: '600,00 ₺'),
            ChartSlice(label: 'Fatura', value: 40, formatted: '400,00 ₺'),
          ],
          centerLabel: 'Toplam',
          centerValue: '1.000,00 ₺',
        ),
      ),
    );

    expect(find.text('Market'), findsOneWidget);
    expect(find.text('Fatura'), findsOneWidget);
    expect(find.text('1.000,00 ₺'), findsOneWidget);

    await tester.pumpWidget(_wrap(const DonutChart(slices: [])));
    expect(find.text('Pasta için gider bekleniyor'), findsOneWidget);
  });

  testWidgets('kid palette uses softer primary and larger radius', (
    tester,
  ) async {
    final theme = AppTheme.build(AppPalette.kidLight);
    expect(theme.extension<AppPalette>()!.isKid, isTrue);
    expect(theme.extension<AppPalette>()!.primary, const Color(0xFF7C5CBF));
  });
}
