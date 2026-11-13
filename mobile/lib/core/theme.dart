import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Cüzdan Koçu design system, ported from the web app (`globals.css`).
///
/// Warm "ledger/notebook" theme: paper cream + deep forest-green primary +
/// amber accent in light mode; warm near-black + sage primary in dark mode.
/// Kid mode swaps to a playful purple/peach/teal palette with larger radii.
///
/// Body font: Afacad. Display font: Commissioner. Both ship latin-ext
/// coverage for Turkish glyphs (ğşıçöü).
class AppColors {
  const AppColors._();

  // Light theme
  static const lightBackground = Color(0xFFFDFAF1);
  static const lightForeground = Color(0xFF281B06);
  static const lightCard = Color(0xFFFFFDF7);
  static const lightPrimary = Color(0xFF184917);
  static const lightPrimaryFg = Color(0xFFFDFAF1);
  static const lightSecondary = Color(0xFFE0E5C4);
  static const lightSecondaryFg = Color(0xFF1F3313);
  static const lightMuted = Color(0xFFEFE9D7);
  static const lightMutedFg = Color(0xFF6A5F4A);
  static const lightAccent = Color(0xFFF4AF38);
  static const lightAccentFg = Color(0xFF2B1E08);
  static const lightDestructive = Color(0xFFD33B36);
  static const lightBorder = Color(0xFFD9D2C1);
  static const lightRing = Color(0xFF639E56);

  // Dark theme
  static const darkBackground = Color(0xFF1A1407);
  static const darkForeground = Color(0xFFF0EBDE);
  static const darkCard = Color(0xFF241D0E);
  static const darkPrimary = Color(0xFF96C885);
  static const darkPrimaryFg = Color(0xFF161105);
  static const darkSecondary = Color(0xFF2A2E19);
  static const darkSecondaryFg = Color(0xFFD6DBC1);
  static const darkMuted = Color(0xFF312B1D);
  static const darkMutedFg = Color(0xFFAFA796);
  static const darkAccent = Color(0xFFF6BC5D);
  static const darkAccentFg = Color(0xFF161105);
  static const darkDestructive = Color(0xFFE15A50);
  static const darkBorder = Color(0xFF403A2C);

  // Kid mode (light)
  static const kidBackground = Color(0xFFFCFBE8);
  static const kidForeground = Color(0xFF261D3E);
  static const kidCard = Color(0xFFFFFEF1);
  static const kidPrimary = Color(0xFFA761D5);
  static const kidSecondary = Color(0xFFACFAEA);
  static const kidAccent = Color(0xFFFFAA36);
  static const kidMutedFg = Color(0xFF4F5276);
  static const kidBorder = Color(0xFFC7CBEF);
  static const kidRing = Color(0xFFC07AF1);
  static const kidDestructive = Color(0xFFF54748);

  // Kid mode (dark)
  static const kidDarkBackground = Color(0xFF1F1939);
  static const kidDarkForeground = Color(0xFFF7F2DF);
  static const kidDarkCard = Color(0xFF31254D);
  static const kidDarkPrimary = Color(0xFFD798FF);
  static const kidDarkSecondary = Color(0xFF004062);
  static const kidDarkSecondaryFg = Color(0xFFCDF4F6);
  static const kidDarkAccent = Color(0xFFFFAF51);
  static const kidDarkBorder = Color(0xFF4A4165);
}

/// Shape language: pill buttons, asymmetric ledger cards
/// (`1.6rem 1.6rem 1rem 1.6rem` ≈ 26/26/16/26).
class AppShapes {
  const AppShapes._();

  static const double radius = 16;
  static const double kidRadius = 24;

  static const ledgerCardBorder = BorderRadius.only(
    topLeft: Radius.circular(26),
    topRight: Radius.circular(26),
    bottomLeft: Radius.circular(26),
    bottomRight: Radius.circular(16),
  );

  static const kidCardBorder = BorderRadius.all(Radius.circular(36));
}

ThemeData buildLightTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.lightPrimary,
    onPrimary: AppColors.lightPrimaryFg,
    secondary: AppColors.lightSecondary,
    onSecondary: AppColors.lightSecondaryFg,
    tertiary: AppColors.lightAccent,
    onTertiary: AppColors.lightAccentFg,
    error: AppColors.lightDestructive,
    onError: Colors.white,
    surface: AppColors.lightCard,
    onSurface: AppColors.lightForeground,
    surfaceContainerHighest: AppColors.lightMuted,
    onSurfaceVariant: AppColors.lightMutedFg,
    outline: AppColors.lightBorder,
  );
  return _buildTheme(scheme, AppColors.lightBackground, kid: false);
}

ThemeData buildDarkTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: AppColors.darkPrimary,
    onPrimary: AppColors.darkPrimaryFg,
    secondary: AppColors.darkSecondary,
    onSecondary: AppColors.darkSecondaryFg,
    tertiary: AppColors.darkAccent,
    onTertiary: AppColors.darkAccentFg,
    error: AppColors.darkDestructive,
    onError: Colors.black,
    surface: AppColors.darkCard,
    onSurface: AppColors.darkForeground,
    surfaceContainerHighest: AppColors.darkMuted,
    onSurfaceVariant: AppColors.darkMutedFg,
    outline: AppColors.darkBorder,
  );
  return _buildTheme(scheme, AppColors.darkBackground, kid: false);
}

ThemeData buildKidTheme({required bool dark}) {
  final scheme = ColorScheme(
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: dark ? AppColors.kidDarkPrimary : AppColors.kidPrimary,
    onPrimary: dark ? AppColors.darkPrimaryFg : Colors.white,
    secondary: dark ? AppColors.kidDarkSecondary : AppColors.kidSecondary,
    onSecondary:
        dark ? AppColors.kidDarkSecondaryFg : AppColors.kidForeground,
    tertiary: dark ? AppColors.kidDarkAccent : AppColors.kidAccent,
    onTertiary: AppColors.lightForeground,
    error: AppColors.kidDestructive,
    onError: Colors.white,
    surface: dark ? AppColors.kidDarkCard : AppColors.kidCard,
    onSurface: dark ? AppColors.kidDarkForeground : AppColors.kidForeground,
    surfaceContainerHighest:
        dark ? AppColors.kidDarkBorder : AppColors.lightMuted,
    onSurfaceVariant: dark ? AppColors.darkMutedFg : AppColors.kidMutedFg,
    outline: dark ? AppColors.kidDarkBorder : AppColors.kidBorder,
  );
  return _buildTheme(
    scheme,
    dark ? AppColors.kidDarkBackground : AppColors.kidBackground,
    kid: true,
  );
}

ThemeData _buildTheme(ColorScheme scheme, Color background, {required bool kid}) {
  final body = GoogleFonts.afacadTextTheme();
  final display = GoogleFonts.commissionerTextTheme();
  final textTheme = body.copyWith(
    displayLarge: display.displayLarge,
    displayMedium: display.displayMedium,
    displaySmall: display.displaySmall,
    headlineLarge: display.headlineLarge,
    headlineMedium: display.headlineMedium,
    headlineSmall: display.headlineSmall,
    titleLarge: display.titleLarge,
    titleMedium: display.titleMedium,
    titleSmall: display.titleSmall,
  );

  final radius = kid ? 20.0 : 16.0;
  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(kid ? 20 : 999),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    textTheme: textTheme,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: buttonShape,
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        shape: buttonShape,
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: buttonShape,
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: buttonShape,
        minimumSize: const Size(48, 48),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(color: scheme.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(color: scheme.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: AppShapes.ledgerCardBorder,
      ),
      elevation: 0,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: textTheme.titleLarge?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w700,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: scheme.primary.withValues(alpha: 0.15),
      labelTextStyle: WidgetStatePropertyAll(
        textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
      ),
    ),
    chipTheme: scheme.brightness == Brightness.light
        ? null
        : ChipThemeData(
            backgroundColor: scheme.surfaceContainerHighest,
            labelStyle: TextStyle(color: scheme.onSurface),
          ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      showDragHandle: true,
    ),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),
    ),
  );
}
