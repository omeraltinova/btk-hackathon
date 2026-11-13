import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/core/widgets/state_views.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppPageScaffold(
      title: 'Panel',
      body: Center(child: EmptyState(icon: Icons.space_dashboard, title: 'Panel yakında')),
    );
  }
}
