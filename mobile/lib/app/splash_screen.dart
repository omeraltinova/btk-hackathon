import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';

/// Shown while the stored session is read. Keeps the first frame calm and on-brand.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: palette.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                color: palette.primary,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(8),
                  bottomRight: Radius.circular(18),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Icon(Icons.account_balance_wallet, color: palette.primaryForeground, size: 36),
              ),
            ),
            const SizedBox(height: 16),
            Text('Cüzdan Koçu', style: textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text(
              'Ev bütçesi defteri',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 24),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
