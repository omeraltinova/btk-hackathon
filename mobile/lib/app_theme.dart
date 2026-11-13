/// Design tokens for the mobile app — adapted from the web's OKLCH palette
/// in `frontend/app/globals.css` (warm paper background, green primary,
/// amber accent, ledger-sheet cards; kid mode switches to a playful purple
/// theme with larger radii per `:root[data-kid-mode="on"]`).
library;

import 'package:flutter/material.dart';

class AppPalette {
  // Adult light theme (≈ oklch values from globals.css).
  static const background = Color(0xFFFAF8F2);
  static const card = Color(0xFFFFFEFA);
  static const foreground = Color(0xFF37332A);
  static const primary = Color(0xFF2E6B45);
  static const onPrimary = Color(0xFFFAF8F2);
  static const secondary = Color(0xFFDCEBD8);
  static const onSecondary = Color(0xFF37503A);
  static const muted = Color(0xFFEFEAE0);
  static const onMuted = Color(0xFF7A7263);
  static const accent = Color(0xFFE2A33C);
  static const onAccent = Color(0xFF3D3223);
  static const destructive = Color(0xFFC24A2E);
  static const onDestructive = Color(0xFFFAF8F2);
  static const border = Color(0xFFE2DDD1);
  static const success = Color(0xFF2E6B45);

  // Adult dark theme.
  static const darkBackground = Color(0xFF23201B);
  static const darkCard = Color(0xFF2C2822);
  static const darkForeground = Color(0xFFEDE7DC);
  static const darkPrimary = Color(0xFF7FC98F);
  static const darkOnPrimary = Color(0xFF1F2620);
  static const darkSecondary = Color(0xFF3A4A3C);
  static const darkOnSecondary = Color(0xFFD6E8D3);
  static const darkMuted = Color(0xFF3A362F);
  static const darkOnMuted = Color(0xFFB5AFA4);
  static const darkAccent = Color(0xFFE5A94F);
  static const darkDestructive = Color(0xFFD0603F);
  static const darkBorder = Color(0xFF453F35);

  // Kid light theme (purple + teal + orange).
  static const kidBackground = Color(0xFFFBF6EE);
  static const kidCard = Color(0xFFFFFEFB);
  static const kidForeground = Color(0xFF41354F);
  static const kidPrimary = Color(0xFFA457C8);
  static const kidOnPrimary = Color(0xFFFDF9F0);
  static const kidSecondary = Color(0xFFBEE8E0);
  static const kidOnSecondary = Color(0xFF35566B);
  static const kidMuted = Color(0xFFF2EDE2);
  static const kidOnMuted = Color(0xFF7D6E8F);
  static const kidAccent = Color(0xFFF2A64B);
  static const kidDestructive = Color(0xFFD8562F);
  static const kidBorder = Color(0xFFE5DCE8);

  // Kid dark theme.
  static const kidDarkBackground = Color(0xFF2B2438);
  static const kidDarkCard = Color(0xFF38304A);
  static const kidDarkForeground = Color(0xFFF4EEDC);
  static const kidDarkPrimary = Color(0xFFC487E3);
  static const kidDarkOnPrimary = Color(0xFF2E2540);
  static const kidDarkSecondary = Color(0xFF42506B);
  static const kidDarkOnSecondary = Color(0xFFC9E6DF);
  static const kidDarkMuted = Color(0xFF3E3652);
  static const kidDarkOnMuted = Color(0xFFBFC9C2);
  static const kidDarkBorder = Color(0xFF4C4266);
  static const kidDarkDestructive = Color(0xFFE06A45);

  /// Chart palette used by pie/bar charts (mirrors web's oklch rotation).
  static const chartPalette = [
    Color(0xFF2E6B45),
    Color(0xFFE2A33C),
    Color(0xFF8E5BC8),
    Color(0xFF3FA8B4),
    Color(0xFFD0763A),
    Color(0xFFC24A2E),
    Color(0xFF6B8E23),
    Color(0xFF4A78A8),
  ];
}

ThemeData buildTheme({required bool dark, required bool kid}) {
  final Brightness brightness = dark ? Brightness.dark : Brightness.light;
  final seed = kid
      ? (dark ? AppPalette.kidDarkPrimary : AppPalette.kidPrimary)
      : (dark ? AppPalette.darkPrimary : AppPalette.primary);

  final colorScheme = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: brightness,
    primary: kid
        ? (dark ? AppPalette.kidDarkPrimary : AppPalette.kidPrimary)
        : (dark ? AppPalette.darkPrimary : AppPalette.primary),
    onPrimary: kid
        ? (dark ? AppPalette.kidDarkOnPrimary : AppPalette.kidOnPrimary)
        : (dark ? AppPalette.darkOnPrimary : AppPalette.onPrimary),
    secondary: kid
        ? (dark ? AppPalette.kidDarkSecondary : AppPalette.kidSecondary)
        : (dark ? AppPalette.darkSecondary : AppPalette.secondary),
    onSecondary: kid
        ? (dark ? AppPalette.kidDarkOnSecondary : AppPalette.kidOnSecondary)
        : (dark ? AppPalette.darkOnSecondary : AppPalette.onSecondary),
    tertiary: kid
        ? (dark ? AppPalette.kidDarkOnMuted : AppPalette.kidAccent)
        : (dark ? AppPalette.darkAccent : AppPalette.accent),
    surface: kid
        ? (dark ? AppPalette.kidDarkCard : AppPalette.kidCard)
        : (dark ? AppPalette.darkCard : AppPalette.card),
    onSurface: kid
        ? (dark ? AppPalette.kidDarkForeground : AppPalette.kidForeground)
        : (dark ? AppPalette.darkForeground : AppPalette.foreground),
    error: kid
        ? (dark ? AppPalette.kidDarkDestructive : AppPalette.kidDestructive)
        : (dark ? AppPalette.darkDestructive : AppPalette.destructive),
  );

  final cardRadius = BorderRadius.circular(kid ? 24 : 16);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: kid
        ? (dark ? AppPalette.kidDarkBackground : AppPalette.kidBackground)
        : (dark ? AppPalette.darkBackground : AppPalette.background),
    fontFamily: 'Roboto',
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: colorScheme.onSurface,
      ),
      iconTheme: IconThemeData(color: colorScheme.onSurface),
    ),
    cardTheme: CardThemeData(
      color: colorScheme.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: cardRadius,
        side: BorderSide(
          color: kid
              ? (dark ? AppPalette.kidDarkBorder : AppPalette.kidBorder)
              : (dark ? AppPalette.darkBorder : AppPalette.border),
        ),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: kid
          ? (dark ? AppPalette.kidDarkBorder : AppPalette.kidBorder)
          : (dark ? AppPalette.darkBorder : AppPalette.border),
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: kid
          ? (dark ? AppPalette.kidDarkMuted : AppPalette.kidMuted)
          : (dark ? AppPalette.darkMuted : AppPalette.muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(kid ? 18 : 12),
        borderSide: BorderSide(
          color: kid
              ? (dark ? AppPalette.kidDarkBorder : AppPalette.kidBorder)
              : (dark ? AppPalette.darkBorder : AppPalette.border),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(kid ? 18 : 12),
        borderSide: BorderSide(
          color: kid
              ? (dark ? AppPalette.kidDarkBorder : AppPalette.kidBorder)
              : (dark ? AppPalette.darkBorder : AppPalette.border),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(kid ? 18 : 12),
        borderSide: BorderSide(color: colorScheme.primary, width: 1.6),
      ),
      contentPadding: EdgeInsets.symmetric(
        horizontal: kid ? 18 : 14,
        vertical: kid ? 16 : 12,
      ),
      hintStyle: TextStyle(
        color: kid
            ? (dark ? AppPalette.kidDarkOnMuted : AppPalette.kidOnMuted)
            : (dark ? AppPalette.darkOnMuted : AppPalette.onMuted),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        minimumSize: Size(64, kid ? 54 : 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(kid ? 18 : 12),
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: colorScheme.onSurface,
        minimumSize: Size(64, kid ? 54 : 48),
        side: BorderSide(color: colorScheme.outline),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(kid ? 18 : 12),
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: colorScheme.primary,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: kid
          ? (dark ? AppPalette.kidDarkMuted : AppPalette.kidMuted)
          : (dark ? AppPalette.darkMuted : AppPalette.muted),
      selectedColor: colorScheme.secondary,
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
      side: BorderSide(
        color: kid
            ? (dark ? AppPalette.kidDarkBorder : AppPalette.kidBorder)
            : (dark ? AppPalette.darkBorder : AppPalette.border),
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kid ? 14 : 10),
      ),
    ),
    snackBarTheme:SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? AppPalette.darkCard : const Color(0xFF2A2620),
      contentTextStyle: const TextStyle(color: Color(0xFFF3EFE6), fontSize: 14),
      actionTextColor: dark ? AppPalette.darkPrimary : const Color(0xFF9CD3A8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark
          ? (kid ? AppPalette.kidDarkCard : AppPalette.darkCard)
          : (kid ? AppPalette.kidCard : AppPalette.card),
      indicatorColor: colorScheme.secondary,
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurface,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected ? colorScheme.primary : colorScheme.onSurface.withValues(alpha: 0.72),
        );
      }),
      height: 68,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: colorScheme.primary,
      linearTrackColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: colorScheme.primary,
      unselectedLabelColor: colorScheme.onSurface.withValues(alpha: 0.65),
      indicatorColor: colorScheme.primary,
      dividerColor: Colors.transparent,
      labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
    ),
  );
}
