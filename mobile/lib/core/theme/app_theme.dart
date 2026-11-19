import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Builds the bespoke Cüzdan Koçu ThemeData pairing Commissioner (display) +
/// Afacad (body) with the 4-mode household-ledger / kid-lite palette.
ThemeData buildCuzdanTheme({
  required Brightness brightness,
  required bool isKid,
}) {
  final c = switch ((brightness, isKid)) {
    (Brightness.light, false) => CuzdanColors.adultLight,
    (Brightness.dark, false) => CuzdanColors.adultDark,
    (Brightness.light, true) => CuzdanColors.kidLight,
    (Brightness.dark, true) => CuzdanColors.kidDark,
  };

  final baseBody = brightness == Brightness.dark
      ? ThemeData.dark().textTheme
      : ThemeData.light().textTheme;

  TextStyle display(double size, FontWeight weight, {double height = 1.08}) {
    return GoogleFonts.commissioner(
      fontSize: size,
      fontWeight: weight,
      height: height,
      letterSpacing: size >= 24 ? -0.6 : -0.25,
      color: c.foreground,
    );
  }

  TextStyle body(double size, FontWeight weight, {Color? color}) {
    return GoogleFonts.afacad(
      fontSize: size,
      fontWeight: weight,
      height: 1.4,
      color: color ?? c.foreground,
    );
  }

  final textTheme = baseBody.copyWith(
    displayLarge: display(34, FontWeight.w900, height: 1.02),
    displayMedium: display(28, FontWeight.w900, height: 1.06),
    displaySmall: display(24, FontWeight.w800, height: 1.08),
    headlineLarge: display(24, FontWeight.w900, height: 1.12),
    headlineMedium: display(21, FontWeight.w800, height: 1.16),
    headlineSmall: display(18, FontWeight.w800, height: 1.2),
    titleLarge: display(18, FontWeight.w800, height: 1.22),
    titleMedium: display(16, FontWeight.w700, height: 1.25),
    titleSmall: display(14, FontWeight.w700, height: 1.25),
    bodyLarge: body(16, FontWeight.w500),
    bodyMedium: body(14.5, FontWeight.w500),
    bodySmall: body(13, FontWeight.w500, color: c.mutedForeground),
    labelLarge: display(14, FontWeight.w700),
    labelMedium: display(12, FontWeight.w700),
    labelSmall: GoogleFonts.commissioner(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.4,
      color: c.mutedForeground,
    ),
  );

  final buttonRadius = BorderRadius.circular(isKid ? 20 : 999);
  final inputRadius = BorderRadius.circular(isKid ? 20 : 16);

  final colorScheme = ColorScheme(
    brightness: brightness,
    primary: c.primary,
    onPrimary: c.primaryForeground,
    secondary: c.secondary,
    onSecondary: c.secondaryForeground,
    error: c.destructive,
    onError: c.destructiveForeground,
    surface: c.card,
    onSurface: c.cardForeground,
    surfaceContainerHighest: c.muted,
    onSurfaceVariant: c.mutedForeground,
    outline: c.border,
    outlineVariant: c.border.withValues(alpha: 0.55),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: c.background,
    textTheme: textTheme,
    extensions: <ThemeExtension<dynamic>>[c],
    appBarTheme: AppBarTheme(
      backgroundColor: c.background.withValues(alpha: 0.94),
      foregroundColor: c.foreground,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      centerTitle: false,
      titleTextStyle: display(18, FontWeight.w800),
    ),
    dividerTheme: DividerThemeData(
      color: c.border.withValues(alpha: 0.75),
      thickness: 1,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.primary,
        foregroundColor: c.primaryForeground,
        disabledBackgroundColor: c.primary.withValues(alpha: 0.45),
        disabledForegroundColor: c.primaryForeground.withValues(alpha: 0.8),
        minimumSize: const Size(48, 46),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: buttonRadius),
        textStyle: display(14, FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.foreground,
        backgroundColor: c.card.withValues(alpha: 0.7),
        side: BorderSide(color: c.border),
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: buttonRadius),
        textStyle: display(13.5, FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.primary,
        minimumSize: const Size(44, 40),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: buttonRadius),
        textStyle: display(13.5, FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.background.withValues(alpha: 0.85),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      hintStyle: body(14.5, FontWeight.w400, color: c.mutedForeground),
      labelStyle: body(14, FontWeight.w600, color: c.mutedForeground),
      border: OutlineInputBorder(
        borderRadius: inputRadius,
        borderSide: BorderSide(color: c.input),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: inputRadius,
        borderSide: BorderSide(color: c.input),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: inputRadius,
        borderSide: BorderSide(color: c.primary, width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: inputRadius,
        borderSide: BorderSide(color: c.destructive, width: 1.4),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: inputRadius,
        borderSide: BorderSide(color: c.destructive, width: 1.8),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: c.border),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.card,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: c.muted.withValues(alpha: 0.65),
      selectedColor: c.primary,
      side: BorderSide(color: c.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      labelStyle: body(13, FontWeight.w700),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.foreground,
      contentTextStyle: body(14, FontWeight.w600, color: c.background),
      actionTextColor: c.accent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}
