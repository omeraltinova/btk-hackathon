import 'package:flutter/material.dart';

import 'app_palette.dart';

/// Typefaces are bundled as variable fonts (`assets/fonts`). Weight is applied
/// through [FontVariation] so Afacad (body) and Commissioner (display) render at
/// the same weights as the web. Prefer these text styles over `FontWeight`.
const String bodyFontFamily = 'Afacad';
const String displayFontFamily = 'Commissioner';

ThemeData buildAppTheme(AppPalette palette) {
  final brightness = palette.brightness;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: palette.primary,
    onPrimary: palette.primaryForeground,
    secondary: palette.secondary,
    onSecondary: palette.secondaryForeground,
    error: palette.destructive,
    onError: palette.destructiveForeground,
    surface: palette.card,
    onSurface: palette.foreground,
    onSurfaceVariant: palette.mutedForeground,
    surfaceContainerHighest: palette.muted,
    outline: palette.border,
    outlineVariant: palette.input,
    tertiary: palette.accent,
    onTertiary: palette.accentForeground,
    primaryContainer: palette.secondary,
    onPrimaryContainer: palette.secondaryForeground,
  );

  final roundedRadius = BorderRadius.circular(palette.radius);
  final buttonShape = RoundedRectangleBorder(borderRadius: roundedRadius);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: bodyFontFamily,
    scaffoldBackgroundColor: palette.background,
    canvasColor: palette.background,
    dividerColor: palette.border,
    textTheme: _textTheme(palette),
    extensions: <ThemeExtension<dynamic>>[palette],
    appBarTheme: AppBarTheme(
      backgroundColor: palette.background,
      foregroundColor: palette.foreground,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: _textTheme(palette).titleLarge,
    ),
    cardTheme: CardThemeData(
      color: palette.card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(palette.radiusLarge),
        side: BorderSide(color: palette.border),
      ),
    ),
    dividerTheme: DividerThemeData(color: palette.border, thickness: 1, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.card,
      isDense: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      labelStyle: TextStyle(color: palette.mutedForeground),
      hintStyle: TextStyle(color: palette.mutedForeground),
      border: OutlineInputBorder(borderRadius: roundedRadius, borderSide: BorderSide(color: palette.input)),
      enabledBorder: OutlineInputBorder(
        borderRadius: roundedRadius,
        borderSide: BorderSide(color: palette.input),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: roundedRadius,
        borderSide: BorderSide(color: palette.primary, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: roundedRadius,
        borderSide: BorderSide(color: palette.destructive),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: roundedRadius,
        borderSide: BorderSide(color: palette.destructive, width: 1.6),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: palette.primary,
        foregroundColor: palette.primaryForeground,
        minimumSize: const Size(0, 50),
        shape: buttonShape,
        textStyle: _textTheme(palette).labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: palette.foreground,
        minimumSize: const Size(0, 50),
        side: BorderSide(color: palette.border, width: 1.2),
        shape: buttonShape,
        textStyle: _textTheme(palette).labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: palette.primary,
        minimumSize: const Size(0, 44),
        textStyle: _textTheme(palette).labelLarge,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: palette.card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: palette.accent.withValues(alpha: 0.4),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => _textTheme(palette).labelMedium?.copyWith(
          color: states.contains(WidgetState.selected) ? palette.foreground : palette.mutedForeground,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? palette.foreground : palette.mutedForeground,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: palette.foreground,
      contentTextStyle: TextStyle(color: palette.background, fontFamily: bodyFontFamily, fontSize: 15),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(palette.radius)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: palette.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(palette.radiusLarge)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: palette.card,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(palette.radiusLarge)),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: palette.primary,
      linearTrackColor: palette.muted,
      circularTrackColor: palette.muted,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? palette.primaryForeground : palette.card,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? palette.primary : palette.muted,
      ),
      trackOutlineColor: WidgetStateProperty.all(palette.border),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: palette.muted,
      selectedColor: palette.accent.withValues(alpha: 0.45),
      side: BorderSide(color: palette.border),
      labelStyle: _textTheme(palette).labelMedium,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
    ),
  );
}

TextTheme _textTheme(AppPalette palette) {
  TextStyle display(double size, double weight, {double? height, double letterSpacing = -0.2}) =>
      TextStyle(
        fontFamily: displayFontFamily,
        fontSize: size,
        height: height,
        letterSpacing: letterSpacing,
        color: palette.foreground,
        fontVariations: <FontVariation>[FontVariation('wght', weight)],
      );

  TextStyle body(double size, double weight, {Color? color, double? height}) => TextStyle(
    fontFamily: bodyFontFamily,
    fontSize: size,
    height: height,
    color: color ?? palette.foreground,
    fontVariations: <FontVariation>[FontVariation('wght', weight)],
  );

  return TextTheme(
    displayLarge: display(46, 800, height: 1),
    displayMedium: display(38, 800, height: 1.02),
    displaySmall: display(32, 800, height: 1.05),
    headlineLarge: display(30, 800),
    headlineMedium: display(26, 700),
    headlineSmall: display(22, 700),
    titleLarge: display(21, 700, letterSpacing: -0.1),
    titleMedium: display(18, 700, letterSpacing: 0),
    titleSmall: body(16, 700),
    bodyLarge: body(17, 400, height: 1.35),
    bodyMedium: body(16, 400, height: 1.35),
    bodySmall: body(14, 400, color: palette.mutedForeground, height: 1.3),
    labelLarge: body(16, 700),
    labelMedium: body(14, 600),
    labelSmall: display(11.5, 700, letterSpacing: 1.1),
  );
}
