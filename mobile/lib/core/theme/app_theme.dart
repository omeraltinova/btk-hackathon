import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';

/// App-wide Material themes for the "warm ledger" identity.
///
/// Mobile adaptation of the web design: same palette and rounded, slightly
/// playful shapes, but touch targets are >= 48dp and shadows are lighter so
/// they read well on small screens.
class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final bool isDark = brightness == Brightness.dark;
    final p = AppColors.of(brightness);
    final ColorScheme scheme = ColorScheme(
      brightness: brightness,
      primary: p.primary,
      onPrimary: p.onPrimary,
      secondary: p.secondary,
      onSecondary: p.onSecondary,
      error: p.destructive,
      onError: p.onDestructive,
      surface: p.card,
      onSurface: p.foreground,
      surfaceContainerHighest: p.muted,
      onSurfaceVariant: p.mutedForeground,
      outline: p.border,
      outlineVariant: p.border,
      tertiary: p.accent,
      onTertiary: p.onAccent,
    );

    final TextStyle baseText = TextStyle(
      fontFamily: 'sans',
      color: p.foreground,
      height: 1.35,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.background,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: p.background.withValues(alpha: 0.96),
        foregroundColor: p.foreground,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: baseText.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        systemOverlayStyle: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      ),
      cardTheme: CardThemeData(
        color: p.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: p.border.withValues(alpha: 0.9)),
        ),
      ),
      dividerTheme: DividerThemeData(color: p.border.withValues(alpha: 0.7), thickness: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.card,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: baseText.copyWith(color: p.mutedForeground, fontSize: 14),
        labelStyle: baseText.copyWith(color: p.mutedForeground, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.ring, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.destructive),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.destructive, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
              bottomLeft: Radius.circular(16),
              bottomRight: Radius.circular(9),
            ),
            side: BorderSide(color: p.primary.withValues(alpha: 0.4)),
          ),
          textStyle: baseText.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.foreground,
          minimumSize: const Size(64, 48),
          side: BorderSide(color: p.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: baseText.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.primary,
          textStyle: baseText.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.muted.withValues(alpha: 0.5),
        side: BorderSide(color: p.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        labelStyle: baseText.copyWith(fontSize: 12, fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.card.withValues(alpha: 0.97),
        indicatorColor: p.primary.withValues(alpha: 0.16),
        height: 68,
        elevation: 0,
        labelTextStyle: WidgetStatePropertyAll(
          baseText.copyWith(fontSize: 11, fontWeight: FontWeight.w700),
        ),
      ),
      drawerTheme: const DrawerThemeData(),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.foreground,
        contentTextStyle: baseText.copyWith(color: p.background, fontSize: 13.5),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.card,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
            bottomLeft: Radius.circular(14),
            bottomRight: Radius.circular(24),
          ),
          side: BorderSide(color: p.border.withValues(alpha: 0.8)),
        ),
        titleTextStyle: baseText.copyWith(fontSize: 17, fontWeight: FontWeight.w800),
        contentTextStyle: baseText.copyWith(fontSize: 14),
        barrierColor: Colors.black.withValues(alpha: 0.45),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        modalBackgroundColor: Colors.transparent,
        showDragHandle: false,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: p.primary,
        unselectedLabelColor: p.mutedForeground,
        indicatorColor: p.primary,
        labelStyle: baseText.copyWith(fontSize: 13, fontWeight: FontWeight.w800),
        unselectedLabelStyle: baseText.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
        dividerColor: Colors.transparent,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? p.onPrimary : p.mutedForeground,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? p.primary : p.input,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: p.primary),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: p.foreground,
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: baseText.copyWith(color: p.background, fontSize: 12),
      ),
    );
  }
}
