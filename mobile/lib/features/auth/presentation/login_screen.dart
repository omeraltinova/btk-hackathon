import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/widgets/state_views.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: EmptyState(icon: Icons.lock_outline, title: 'Giriş yakında')),
    );
  }
}
