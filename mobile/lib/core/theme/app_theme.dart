import 'package:flutter/material.dart';

import 'app_palette.dart';

/// Builds the Material theme from an [AppPalette].
///
/// Typography pairs Commissioner (body) with Afacad (display) — the same
/// Google-font pairing the web client loads via next/font — with Turkish
/// glyph coverage throughout.
class AppTheme {
  AppTheme._();

  static const String bodyFamily = 'Commissioner';
  static const String displayFamily = 'Afacad';

  static ThemeData build(AppPalette palette) {
    final base = ThemeData(
      brightness: palette.brightness,
      useMaterial3: true,
      fontFamily: bodyFamily,
    );

    final scheme = ColorScheme(
      brightness: palette.brightness,
      primary: palette.primary,
      onPrimary: palette.primaryForeground,
      secondary: palette.secondary,
      onSecondary: palette.secondaryForeground,
      error: palette.destructive,
      onError: palette.destructiveForeground,
      surface: palette.card,
      onSurface: palette.foreground,
      surfaceContainerHighest: palette.muted,
      onSurfaceVariant: palette.mutedForeground,
      outline: palette.border,
      outlineVariant: palette.input,
      tertiary: palette.accent,
      onTertiary: palette.accentForeground,
      shadow: Colors.black.withValues(alpha: palette.isDark ? 0.4 : 0.12),
      surfaceTint: Colors.transparent,
    );

    final textTheme = base.textTheme
        .apply(
          bodyColor: palette.foreground,
          displayColor: palette.foreground,
          fontFamily: bodyFamily,
        )
        .copyWith(
          displayLarge: TextStyle(
            fontFamily: displayFamily,
            fontSize: 40,
            fontWeight: FontWeight.w700,
            letterSpacing: -1,
            height: 1.05,
            color: palette.foreground,
          ),
          displayMedium: TextStyle(
            fontFamily: displayFamily,
            fontSize: 32,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
            height: 1.08,
            color: palette.foreground,
          ),
          headlineLarge: TextStyle(
            fontFamily: displayFamily,
            fontSize: 26,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: palette.foreground,
          ),
          headlineMedium: TextStyle(
            fontFamily: displayFamily,
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: palette.foreground,
          ),
          headlineSmall: TextStyle(
            fontFamily: displayFamily,
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: palette.foreground,
          ),
          titleLarge: TextStyle(
            fontFamily: displayFamily,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.foreground,
          ),
          titleMedium: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            color: palette.foreground,
          ),
        );

    final radius = BorderRadius.circular(palette.radius);

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.background,
      textTheme: textTheme,
      dividerColor: palette.border,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: palette.foreground,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.headlineSmall,
      ),
      cardTheme: CardThemeData(
        color: palette.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: palette.border),
        ),
        margin: EdgeInsets.zero,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.card,
        shape: RoundedRectangleBorder(borderRadius: radius),
        titleTextStyle: textTheme.headlineSmall,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(palette.radius + 8),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.foreground,
        contentTextStyle: TextStyle(
          color: palette.background,
          fontFamily: bodyFamily,
          fontWeight: FontWeight.w600,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.card,
        indicatorColor: palette.accent.withValues(alpha: 0.35),
        elevation: 0,
        height: palette.isKid ? 72 : 66,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 11.5,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w600,
            color: states.contains(WidgetState.selected)
                ? palette.foreground
                : palette.mutedForeground,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? palette.accentForeground
                : palette.mutedForeground,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.primary,
          foregroundColor: palette.primaryForeground,
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          minimumSize: Size(0, palette.isKid ? 52 : 46),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(palette.isKid ? 20 : 12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.foreground,
          side: BorderSide(color: palette.border, width: 1.4),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          minimumSize: Size(0, palette.isKid ? 50 : 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(palette.isKid ? 20 : 12),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.primary,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.card,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        hintStyle: TextStyle(color: palette.mutedForeground),
        labelStyle: TextStyle(color: palette.mutedForeground),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(palette.isKid ? 18 : 12),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(palette.isKid ? 18 : 12),
          borderSide: BorderSide(color: palette.input),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(palette.isKid ? 18 : 12),
          borderSide: BorderSide(color: palette.ring, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(palette.isKid ? 18 : 12),
          borderSide: BorderSide(color: palette.destructive),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: palette.foreground,
        unselectedLabelColor: palette.mutedForeground,
        indicatorColor: palette.primary,
        labelStyle:
            const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        unselectedLabelStyle:
            const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: palette.secondary.withValues(alpha: 0.5),
        selectedColor: palette.accent.withValues(alpha: 0.4),
        labelStyle: TextStyle(color: palette.foreground, fontSize: 13),
        side: BorderSide(color: palette.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(palette.isKid ? 16 : 10),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: palette.primary,
        linearTrackColor: palette.muted,
        circularTrackColor: palette.muted,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.primaryForeground
              : palette.mutedForeground,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.primary
              : palette.input,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: palette.accent,
        foregroundColor: palette.accentForeground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(palette.isKid ? 22 : 16),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? palette.primary
                : palette.card,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? palette.primaryForeground
                : palette.foreground,
          ),
          side: WidgetStateProperty.all(BorderSide(color: palette.border)),
          textStyle: WidgetStateProperty.all(
            const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
        ),
      ),
    );
  }
}
