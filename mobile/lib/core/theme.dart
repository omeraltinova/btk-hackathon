import 'package:flutter/material.dart';

// sRGB hex equivalents of OKLCH tokens in frontend/app/globals.css.
// Converted via OKLCH -> OKLab -> linear sRGB -> sRGB (Ottosson matrices).
// Do NOT tune by eye; regenerate from the CSS triples if tokens change.
abstract final class AppColors {
  static const Color backgroundLight = Color(0xFFFDFAF1);
  static const Color foregroundLight = Color(0xFF281B06);
  static const Color cardLight = Color(0xFFFFFDF7);
  static const Color primaryLight = Color(0xFF184917);
  static const Color secondaryLight = Color(0xFFE0E5C4);
  static const Color mutedLight = Color(0xFFEFE9D7);
  static const Color mutedFgLight = Color(0xFF6A5F4A);
  static const Color accentLight = Color(0xFFF4AF38);
  static const Color accentFgLight = Color(0xFF2B1E08);
  static const Color destructiveLight = Color(0xFFD33B36);
  static const Color borderLight = Color(0xFFD9D2C1);
  static const Color inputLight = Color(0xFFE1DACB);
  static const Color ringLight = Color(0xFF639E56);

  static const Color backgroundDark = Color(0xFF1A1407);
  static const Color foregroundDark = Color(0xFFF0EBDE);
  static const Color cardDark = Color(0xFF241D0E);
  static const Color primaryDark = Color(0xFF96C885);
  static const Color secondaryDark = Color(0xFF2A2E19);
  static const Color mutedDark = Color(0xFF312B1D);
  static const Color mutedFgDark = Color(0xFFAFA796);
  static const Color accentDark = Color(0xFFF6BC5D);
  static const Color destructiveDark = Color(0xFFE15A50);
  static const Color borderDark = Color(0xFF403A2C);

  static const Color kidPrimary = Color(0xFFA761D5);
  static const Color kidAccent = Color(0xFFFFAA36);
  static const Color kidSecondary = Color(0xFFACFAEA);
  static const Color kidForeground = Color(0xFF261D3E);
  static const Color kidDarkPrimary = Color(0xFFD798FF);
}

ColorScheme _scheme({
  required Color background,
  required Color foreground,
  required Color card,
  required Color primary,
  required Color secondary,
  required Color muted,
  required Color mutedFg,
  required Color accent,
  required Color destructive,
  required Color border,
  required Brightness brightness,
}) {
  return ColorScheme(
    brightness: brightness,
    primary: primary,
    onPrimary: brightness == Brightness.light ? Color(0xFFFFFDF7) : Color(0xFF1A1407),
    secondary: secondary,
    onSecondary: foreground,
    error: destructive,
    onError: Color(0xFFFFFDF7),
    surface: card,
    tertiary: accent,
    onTertiary: foreground,
    onSurface: foreground,
    surfaceContainerHighest: muted,
    onSurfaceVariant: mutedFg,
    outline: border,
    outlineVariant: border,
  );
}

ThemeData _build({
  required ColorScheme scheme,
  required double radius,
  required bool kid,
}) {
  final isDark = scheme.brightness == Brightness.dark;
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(color: scheme.outline),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(radius * 0.8)),
      filled: true,
      fillColor: AppColors.inputLight.withValues(alpha: isDark ? 0.12 : 0.55),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: Size(48, kid ? 56 : 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius * 0.8)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: Size(48, kid ? 56 : 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius * 0.8)),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    ),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius * 1.4)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      showDragHandle: true,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 80,
      indicatorColor: scheme.primary.withValues(alpha: 0.18),
    ),
    listTileTheme: const ListTileThemeData(minVerticalPadding: 12),
  );
  return base;
}

ThemeData adultLightTheme() => _build(
      scheme: _scheme(
        background: AppColors.backgroundLight,
        foreground: AppColors.foregroundLight,
        card: AppColors.cardLight,
        primary: AppColors.primaryLight,
        secondary: AppColors.secondaryLight,
        muted: AppColors.mutedLight,
        mutedFg: AppColors.mutedFgLight,
        accent: AppColors.accentLight,
        destructive: AppColors.destructiveLight,
        border: AppColors.borderLight,
        brightness: Brightness.light,
      ),
      radius: 16,
      kid: false,
    );

ThemeData adultDarkTheme() => _build(
      
      scheme: _scheme(
        background: AppColors.backgroundDark,
        foreground: AppColors.foregroundDark,
        card: AppColors.cardDark,
        primary: AppColors.primaryDark,
        secondary: AppColors.secondaryDark,
        muted: AppColors.mutedDark,
        mutedFg: AppColors.mutedFgDark,
        accent: AppColors.accentDark,
        destructive: AppColors.destructiveDark,
        border: AppColors.borderDark,
        brightness: Brightness.dark,
      ),
      radius: 16,
      kid: false,
    );

ThemeData kidLightTheme() => _build(
      
      scheme: _scheme(
        background: Color(0xFFFFFBF5),
        foreground: AppColors.kidForeground,
        card: Color(0xFFFFFDF7),
        primary: AppColors.kidPrimary,
        secondary: AppColors.kidSecondary,
        muted: Color(0xFFF3E8FF),
        mutedFg: Color(0xFF6B5B7B),
        accent: AppColors.kidAccent,
        destructive: AppColors.destructiveLight,
        border: Color(0xFFE3CFF5),
        brightness: Brightness.light,
      ),
      radius: 24,
      kid: true,
    );

ThemeData kidDarkTheme() => _build(
      
      scheme: _scheme(
        background: Color(0xFF1E1730),
        foreground: Color(0xFFF5EEFF),
        card: Color(0xFF2A2140),
        primary: AppColors.kidDarkPrimary,
        secondary: Color(0xFF204E48),
        muted: Color(0xFF3A2F56),
        mutedFg: Color(0xFFCDBDE8),
        accent: AppColors.kidAccent,
        destructive: AppColors.destructiveDark,
        border: Color(0xFF4A3C66),
        brightness: Brightness.dark,
      ),
      radius: 24,
      kid: true,
    );

BoxShadow hardShadowAccent(BuildContext context, {bool kid = false}) {
  final c = Theme.of(context).colorScheme.tertiary;
  return BoxShadow(
    offset: kid ? const Offset(0, 12) : const Offset(6, 7),
    blurRadius: 0,
    color: c.withValues(alpha: kid ? 0.45 : 0.28),
  );
}

BoxShadow hardShadowPrimary(BuildContext context) {
  final c = Theme.of(context).colorScheme.primary;
  return BoxShadow(offset: const Offset(6, 7), blurRadius: 0, color: c.withValues(alpha: 0.12));
}
