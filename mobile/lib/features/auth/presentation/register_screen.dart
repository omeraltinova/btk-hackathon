import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/widgets/state_views.dart';

class RegisterScreen extends StatelessWidget {
  const RegisterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: EmptyState(icon: Icons.person_add_alt, title: 'Kayıt yakında')),
    );
  }
}
