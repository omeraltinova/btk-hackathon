import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/core/widgets/state_views.dart';

class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppPageScaffold(
      title: 'Aile',
      body: Center(child: EmptyState(icon: Icons.groups, title: 'Aile yakında')),
    );
  }
}
