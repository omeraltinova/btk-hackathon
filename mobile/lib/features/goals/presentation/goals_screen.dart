import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/core/widgets/state_views.dart';

/// Hedefler + Zarflar. Query parameters come from the web routes:
/// `sekme` (`zarflar` or `hedefler`), `hedef` (goal id) and `zarf` (envelope slug).
class GoalsScreen extends StatelessWidget {
  const GoalsScreen({
    super.key,
    this.initialTab,
    this.selectedGoalId,
    this.selectedEnvelopeSlug,
  });

  final String? initialTab;
  final String? selectedGoalId;
  final String? selectedEnvelopeSlug;

  @override
  Widget build(BuildContext context) {
    return const AppPageScaffold(
      title: 'Hedefler',
      body: Center(child: EmptyState(icon: Icons.flag, title: 'Hedefler yakında')),
    );
  }
}
