import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/theme/app_theme.dart';
import 'package:cuzdan_kocu/core/widgets/cash_envelope.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/core/widgets/money_text.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/core/widgets/stamp_label.dart';
import 'package:cuzdan_kocu/core/widgets/state_views.dart';

Widget _host(AppPalette palette, Widget child) => MaterialApp(
  theme: buildAppTheme(palette),
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  for (final palette in <AppPalette>[AppPalette.light, AppPalette.kidLight, AppPalette.dark]) {
    testWidgets('renders the ledger kit in ${palette.brightness.name} (kid: ${palette.isKid})', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          palette,
          Column(
            children: <Widget>[
              const MoneyText.api('1250.50'),
              const MoneyText.kurus(-45000, signed: true),
              const StampLabel('Birikim'),
              const LedgerSheet(child: Text('Defter sayfası')),
              const ReceiptTape(child: Text('Fiş özeti')),
              const CashEnvelope(child: Text('Market zarfı')),
              const EmptyState(icon: Icons.inbox, title: 'Henüz kayıt yok'),
              ErrorState(message: 'Bir sorun çıktı', onRetry: () {}),
            ],
          ),
        ),
      );
      expect(find.text('1.250,50 ₺'), findsOneWidget);
      expect(find.text('-450,00 ₺'), findsOneWidget);
      expect(find.text('BİRİKİM'), findsOneWidget);
      expect(find.text('Defter sayfası'), findsOneWidget);
      expect(find.text('Fiş özeti'), findsOneWidget);
      expect(find.text('Market zarfı'), findsOneWidget);
      expect(find.text('Henüz kayıt yok'), findsOneWidget);
      expect(find.text('Tekrar dene'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  test('kid palettes differ from the classic palette', () {
    expect(AppPalette.kidLight.primary, isNot(AppPalette.light.primary));
    expect(AppPalette.select(brightness: Brightness.dark, isKid: true), AppPalette.kidDark);
  });
}
