import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/core/widgets/state_views.dart';

class TransactionsScreen extends StatelessWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppPageScaffold(
      title: 'İşlemler',
      body: Center(child: EmptyState(icon: Icons.receipt_long, title: 'İşlemler yakında')),
    );
  }
}
