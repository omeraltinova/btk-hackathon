import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_palette.dart';

/// Builds the Cüzdan Koçu material theme from a palette.
///
/// The web app pairs Afacad (display) with Commissioner (body); both fonts are
/// bundled under `assets/fonts` so the app renders identically offline.
class AppTheme {
  AppTheme._();

  static const String displayFont = 'Commissioner';
  static const String bodyFont = 'Afacad';

  static ThemeData build(AppPalette palette) {
    final scheme = ColorScheme(
      brightness: palette.isDark ? Brightness.dark : Brightness.light,
      primary: palette.primary,
      onPrimary: palette.primaryForeground,
      secondary: palette.secondary,
      onSecondary: palette.secondaryForeground,
      error: palette.destructive,
      onError: palette.destructiveForeground,
      surface: palette.card,
      onSurface: palette.cardForeground,
      surfaceContainerHighest: palette.muted,
      onSurfaceVariant: palette.mutedForeground,
      outline: palette.border,
      outlineVariant: palette.rule,
      shadow: palette.paperShadow,
      scrim: Colors.black54,
      inverseSurface: palette.foreground,
      onInverseSurface: palette.background,
      inversePrimary: palette.accent,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      fontFamily: bodyFont,
      scaffoldBackgroundColor: palette.background,
      canvasColor: palette.background,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
    );

    final body = base.textTheme.apply(
      bodyColor: palette.foreground,
      displayColor: palette.foreground,
      fontFamily: bodyFont,
    );

    final textTheme = body.copyWith(
      displayLarge: TextStyle(
        fontFamily: displayFont,
        fontSize: 38,
        height: 1.05,
        fontWeight: FontWeight.w700,
        color: palette.foreground,
        letterSpacing: -0.6,
      ),
      displayMedium: TextStyle(
        fontFamily: displayFont,
        fontSize: 32,
        height: 1.08,
        fontWeight: FontWeight.w700,
        color: palette.foreground,
        letterSpacing: -0.4,
      ),
      displaySmall: TextStyle(
        fontFamily: displayFont,
        fontSize: 27,
        height: 1.12,
        fontWeight: FontWeight.w700,
        color: palette.foreground,
      ),
      headlineLarge: TextStyle(
        fontFamily: displayFont,
        fontSize: 24,
        height: 1.15,
        fontWeight: FontWeight.w700,
        color: palette.foreground,
      ),
      headlineMedium: TextStyle(
        fontFamily: displayFont,
        fontSize: 21,
        height: 1.2,
        fontWeight: FontWeight.w600,
        color: palette.foreground,
      ),
      headlineSmall: TextStyle(
        fontFamily: displayFont,
        fontSize: 18,
        height: 1.25,
        fontWeight: FontWeight.w600,
        color: palette.foreground,
      ),
      titleLarge: TextStyle(
        fontFamily: displayFont,
        fontSize: 17,
        height: 1.25,
        fontWeight: FontWeight.w600,
        color: palette.foreground,
      ),
      titleMedium: TextStyle(
        fontFamily: bodyFont,
        fontSize: 15,
        height: 1.3,
        fontWeight: FontWeight.w600,
        color: palette.foreground,
      ),
      titleSmall: TextStyle(
        fontFamily: bodyFont,
        fontSize: 13,
        height: 1.3,
        fontWeight: FontWeight.w600,
        color: palette.foreground,
      ),
      bodyLarge: TextStyle(
        fontFamily: bodyFont,
        fontSize: 15.5,
        height: 1.5,
        fontWeight: FontWeight.w400,
        color: palette.foreground,
      ),
      bodyMedium: TextStyle(
        fontFamily: bodyFont,
        fontSize: 14,
        height: 1.45,
        fontWeight: FontWeight.w400,
        color: palette.foreground,
      ),
      bodySmall: TextStyle(
        fontFamily: bodyFont,
        fontSize: 12.5,
        height: 1.4,
        fontWeight: FontWeight.w400,
        color: palette.mutedForeground,
      ),
      labelLarge: TextStyle(
        fontFamily: bodyFont,
        fontSize: 14,
        height: 1.2,
        fontWeight: FontWeight.w600,
        color: palette.foreground,
      ),
      labelMedium: TextStyle(
        fontFamily: bodyFont,
        fontSize: 12,
        height: 1.2,
        fontWeight: FontWeight.w600,
        color: palette.mutedForeground,
        letterSpacing: 0.2,
      ),
      labelSmall: TextStyle(
        fontFamily: bodyFont,
        fontSize: 10.5,
        height: 1.2,
        fontWeight: FontWeight.w600,
        color: palette.mutedForeground,
        letterSpacing: 0.4,
      ),
    );

    return base.copyWith(
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[palette],
      appBarTheme: AppBarTheme(
        backgroundColor: palette.background,
        foregroundColor: palette.foreground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.headlineSmall,
        systemOverlayStyle: palette.isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
      cardTheme: CardThemeData(
        color: palette.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(palette.isKid ? 24 : 18),
          side: BorderSide(color: palette.border.withValues(alpha: 0.9)),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: palette.border.withValues(alpha: 0.7),
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.card,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: palette.mutedForeground.withValues(alpha: 0.8),
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: palette.mutedForeground,
        ),
        floatingLabelStyle: textTheme.bodySmall?.copyWith(
          color: palette.primary,
          fontWeight: FontWeight.w600,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.input),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.input),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.ring, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.destructive),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.destructive, width: 1.6),
        ),
        errorStyle: textTheme.bodySmall?.copyWith(color: palette.destructive),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.primary,
          foregroundColor: palette.primaryForeground,
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: textTheme.labelLarge?.copyWith(
            color: palette.primaryForeground,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.foreground,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          side: BorderSide(color: palette.border),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.primary,
          textStyle: textTheme.labelLarge?.copyWith(color: palette.primary),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: palette.foreground,
          minimumSize: const Size(44, 44),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: palette.primary,
        foregroundColor: palette.primaryForeground,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.card,
        selectedColor: palette.secondary,
        disabledColor: palette.muted,
        labelStyle: textTheme.bodySmall?.copyWith(color: palette.foreground),
        secondaryLabelStyle: textTheme.bodySmall?.copyWith(
          color: palette.secondaryForeground,
        ),
        side: BorderSide(color: palette.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: palette.secondary,
        elevation: 0,
        height: palette.isKid ? 76 : 70,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            color: selected ? palette.primary : palette.mutedForeground,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            fontSize: palette.isKid ? 12 : 11,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: palette.isKid ? 27 : 24,
            color: selected ? palette.primary : palette.mutedForeground,
          );
        }),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.card,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: palette.card,
        modalBarrierColor: Colors.black.withValues(alpha: 0.42),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(palette.isKid ? 30 : 24),
          ),
        ),
        showDragHandle: true,
        dragHandleColor: palette.border,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: palette.border),
        ),
        titleTextStyle: textTheme.headlineSmall,
        contentTextStyle: textTheme.bodyMedium,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.foreground,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: palette.background,
        ),
        actionTextColor: palette.accent,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: palette.primary,
        linearTrackColor: palette.muted,
        circularTrackColor: palette.muted,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.primaryForeground;
          }
          return palette.mutedForeground;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.primary;
          return palette.muted;
        }),
        trackOutlineColor: WidgetStateProperty.all(palette.border),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return palette.primary;
            }
            return palette.card;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return palette.primaryForeground;
            }
            return palette.foreground;
          }),
          side: WidgetStateProperty.all(BorderSide(color: palette.border)),
          textStyle: WidgetStateProperty.all(textTheme.labelLarge),
          padding: WidgetStateProperty.all(
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: palette.foreground,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: textTheme.bodySmall?.copyWith(color: palette.background),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: palette.mutedForeground,
        textColor: palette.foreground,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}
