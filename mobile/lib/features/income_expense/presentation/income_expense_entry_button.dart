import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Kid-mode entry to "Gelir / Gider". Kids have no "Daha" tab, so the web's ledger tab
/// strip becomes an app bar action on the kid pages.
class IncomeExpenseEntryButton extends StatelessWidget {
  const IncomeExpenseEntryButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Gelir / Gider',
      icon: const Icon(Icons.stacked_line_chart),
      onPressed: () => context.push('/income-expense'),
    );
  }
}
