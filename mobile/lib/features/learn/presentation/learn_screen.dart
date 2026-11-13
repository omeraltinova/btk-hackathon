import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/core/widgets/state_views.dart';

class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppPageScaffold(
      title: 'Finans Okulu',
      body: Center(child: EmptyState(icon: Icons.menu_book, title: 'Dersler yakında')),
    );
  }
}
