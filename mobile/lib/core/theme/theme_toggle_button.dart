import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/theme/theme_mode_controller.dart';

/// Light and dark switch for app bars: the mobile form of the web header's theme button.
/// Its labels match the web, so kids who use both see the same wording.
class ThemeToggleButton extends ConsumerWidget {
  const ThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    return IconButton(
      tooltip: isDark ? 'Tema: koyu (açığa geç)' : 'Tema: açık (karanlığa geç)',
      icon: Icon(isDark ? Icons.dark_mode_outlined : Icons.light_mode_outlined),
      onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
    );
  }
}
