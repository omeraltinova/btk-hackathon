import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/core/widgets/state_views.dart';

class IncomeExpenseScreen extends StatelessWidget {
  const IncomeExpenseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppPageScaffold(
      title: 'Gelir / Gider',
      body: Center(child: EmptyState(icon: Icons.stacked_line_chart, title: 'Yakında')),
    );
  }
}
