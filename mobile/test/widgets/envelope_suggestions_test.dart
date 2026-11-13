import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/theme/app_theme.dart';
import 'package:cuzdan_kocu/features/goals/presentation/envelope_widgets.dart';

void main() {
  testWidgets('the zarf name field suggests existing names and fills the one picked', (
    tester,
  ) async {
    final name = TextEditingController();
    final budget = TextEditingController();
    final focus = FocusNode();
    addTearDown(() {
      name.dispose();
      budget.dispose();
      focus.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppPalette.light),
        home: Scaffold(
          body: EnvelopeCreateForm(
            nameController: name,
            nameFocus: focus,
            budgetController: budget,
            busy: false,
            onSubmit: () {},
            suggestions: const <String>['Market', 'Fatura', 'Okul'],
          ),
        ),
      ),
    );

    await tester.tap(find.byType(TextField).first);
    await tester.enterText(find.byType(TextField).first, 'ma');
    await tester.pumpAndSettle();

    expect(find.text('Market'), findsOneWidget);
    expect(find.text('Okul'), findsNothing);

    await tester.tap(find.text('Market'));
    await tester.pumpAndSettle();
    expect(name.text, 'Market');
  });
}
