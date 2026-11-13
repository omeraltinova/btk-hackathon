import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/widgets/app_page_scaffold.dart';
import 'package:cuzdan_kocu/core/widgets/state_views.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppPageScaffold(
      title: 'Hesap',
      body: Center(child: EmptyState(icon: Icons.person, title: 'Hesap yakında')),
    );
  }
}
