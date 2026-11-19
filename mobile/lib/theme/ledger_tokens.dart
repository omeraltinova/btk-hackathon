import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Palette and geometry tokens converted faithfully from `frontend/app/globals.css`.
@immutable
class LedgerPalette extends ThemeExtension<LedgerPalette> {
  const LedgerPalette({
    required this.background,
    required this.foreground,
    required this.card,
    required this.primary,
    required this.onPrimary,
    required this.secondary,
    required this.onSecondary,
    required this.muted,
    required this.mutedForeground,
    required this.accent,
    required this.onAccent,
    required this.destructive,
    required this.border,
    required this.radius,
    required this.isKid,
    required this.isDark,
  });

  final Color background;
  final Color foreground;
  final Color card;
  final Color primary;
  final Color onPrimary;
  final Color secondary;
  final Color onSecondary;
  final Color muted;
  final Color mutedForeground;
  final Color accent;
  final Color onAccent;
  final Color destructive;
  final Color border;
  final double radius;
  final bool isKid;
  final bool isDark;

  static const standardLight = LedgerPalette(
    background: Color(0xFFFDFAF1),
    foreground: Color(0xFF281B06),
    card: Color(0xFFFFFDF7),
    primary: Color(0xFF184917),
    onPrimary: Color(0xFFFDFAF1),
    secondary: Color(0xFFE0E5C4),
    onSecondary: Color(0xFF1F3313),
    muted: Color(0xFFEFE9D7),
    mutedForeground: Color(0xFF6A5F4A),
    accent: Color(0xFFF4AF38),
    onAccent: Color(0xFF2B1E08),
    destructive: Color(0xFFD33B36),
    border: Color(0xFFD9D2C1),
    radius: 16,
    isKid: false,
    isDark: false,
  );

  static const standardDark = LedgerPalette(
    background: Color(0xFF1A1407),
    foreground: Color(0xFFF0EBDE),
    card: Color(0xFF241D0E),
    primary: Color(0xFF96C885),
    onPrimary: Color(0xFF161105),
    secondary: Color(0xFF2A2E19),
    onSecondary: Color(0xFFD6DBC1),
    muted: Color(0xFF312B1D),
    mutedForeground: Color(0xFFAFA796),
    accent: Color(0xFFF6BC5D),
    onAccent: Color(0xFF161105),
    destructive: Color(0xFFE15A50),
    border: Color(0xFF403A2C),
    radius: 16,
    isKid: false,
    isDark: true,
  );

  static const kidLight = LedgerPalette(
    background: Color(0xFFFCFBE8),
    foreground: Color(0xFF261D3E),
    card: Color(0xFFFFFEF1),
    primary: Color(0xFFA761D5),
    onPrimary: Color(0xFFFCFDF4),
    secondary: Color(0xFFACFAEA),
    onSecondary: Color(0xFF00385E),
    muted: Color(0xFFF1F0D6),
    mutedForeground: Color(0xFF4F5276),
    accent: Color(0xFFFFAA36),
    onAccent: Color(0xFF3E1700),
    destructive: Color(0xFFF54748),
    border: Color(0xFFC7CBEF),
    radius: 24,
    isKid: true,
    isDark: false,
  );

  static const kidDark = LedgerPalette(
    background: Color(0xFF1F1939),
    foreground: Color(0xFFF7F2DF),
    card: Color(0xFF31254D),
    primary: Color(0xFFD798FF),
    onPrimary: Color(0xFF1D1333),
    secondary: Color(0xFF004062),
    onSecondary: Color(0xFFCDF4F6),
    muted: Color(0xFF352E4A),
    mutedForeground: Color(0xFFA7CCCE),
    accent: Color(0xFFFFAF51),
    onAccent: Color(0xFF221838),
    destructive: Color(0xFFF54748),
    border: Color(0xFF4A4165),
    radius: 24,
    isKid: true,
    isDark: true,
  );

  static LedgerPalette resolve({required bool isDark, required bool isKid}) {
    if (isKid) {
      return isDark ? kidDark : kidLight;
    }
    return isDark ? standardDark : standardLight;
  }

  /// Palette matching `SpendingChart.tsx`, `ChatChart.tsx`, and `FamilyClient.tsx`.
  List<Color> get chartColors => <Color>[
    primary,
    accent,
    const Color(0xFFB56124),
    const Color(0xFF299F9C),
    const Color(0xFF9A73B8),
    const Color(0xFFD87972),
    const Color(0xFF007BAD),
    const Color(0xFF4EA683),
    const Color(0xFFB4608A),
    const Color(0xFFAFA851),
    const Color(0xFF5E5A9A),
    const Color(0xFFDF7E86),
  ];

  Color chartColorAt(int index) {
    final palette = chartColors;
    if (index < palette.length) {
      return palette[index];
    }
    // Deterministic HSL harmonic extension for categories > 12.
    final hue = (index * 137.508 + 143) % 360;
    return HSLColor.fromAHSL(1, hue, 0.56, isDark ? 0.62 : 0.48).toColor();
  }

  @override
  LedgerPalette copyWith({
    Color? background,
    Color? foreground,
    Color? card,
    Color? primary,
    Color? onPrimary,
    Color? secondary,
    Color? onSecondary,
    Color? muted,
    Color? mutedForeground,
    Color? accent,
    Color? onAccent,
    Color? destructive,
    Color? border,
    double? radius,
    bool? isKid,
    bool? isDark,
  }) {
    return LedgerPalette(
      background: background ?? this.background,
      foreground: foreground ?? this.foreground,
      card: card ?? this.card,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      secondary: secondary ?? this.secondary,
      onSecondary: onSecondary ?? this.onSecondary,
      muted: muted ?? this.muted,
      mutedForeground: mutedForeground ?? this.mutedForeground,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      destructive: destructive ?? this.destructive,
      border: border ?? this.border,
      radius: radius ?? this.radius,
      isKid: isKid ?? this.isKid,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  LedgerPalette lerp(covariant ThemeExtension<LedgerPalette>? other, double t) {
    if (other is! LedgerPalette) return this;
    return LedgerPalette(
      background: Color.lerp(background, other.background, t)!,
      foreground: Color.lerp(foreground, other.foreground, t)!,
      card: Color.lerp(card, other.card, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      onSecondary: Color.lerp(onSecondary, other.onSecondary, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      mutedForeground: Color.lerp(mutedForeground, other.mutedForeground, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      destructive: Color.lerp(destructive, other.destructive, t)!,
      border: Color.lerp(border, other.border, t)!,
      radius: radius + (other.radius - radius) * t,
      isKid: t < 0.5 ? isKid : other.isKid,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

extension LedgerThemeContext on BuildContext {
  LedgerPalette get ledger =>
      Theme.of(this).extension<LedgerPalette>() ?? LedgerPalette.standardLight;

  TextStyle displayStyle({
    double size = 24,
    FontWeight weight = FontWeight.w800,
    Color? color,
    double height = 1.08,
    double letterSpacing = -0.5,
  }) {
    return GoogleFonts.afacad(
      fontSize: size,
      fontWeight: weight,
      color: color ?? ledger.foreground,
      height: height,
      letterSpacing: letterSpacing,
    );
  }
}

TextTheme _applyGoogleBodyFont(TextTheme base) {
  TextStyle? apply(TextStyle? style) =>
      style == null ? null : GoogleFonts.commissioner(textStyle: style);
  return base.copyWith(
    displayLarge: apply(base.displayLarge),
    displayMedium: apply(base.displayMedium),
    displaySmall: apply(base.displaySmall),
    headlineLarge: apply(base.headlineLarge),
    headlineMedium: apply(base.headlineMedium),
    headlineSmall: apply(base.headlineSmall),
    titleLarge: apply(base.titleLarge),
    titleMedium: apply(base.titleMedium),
    titleSmall: apply(base.titleSmall),
    bodyLarge: apply(base.bodyLarge),
    bodyMedium: apply(base.bodyMedium),
    bodySmall: apply(base.bodySmall),
    labelLarge: apply(base.labelLarge),
    labelMedium: apply(base.labelMedium),
    labelSmall: apply(base.labelSmall),
  );
}

ThemeData buildLedgerTheme({
  required bool isDark,
  required bool isKid,
  bool loadGoogleFonts = true,
}) {
  final palette = LedgerPalette.resolve(isDark: isDark, isKid: isKid);
  final brightness = isDark ? Brightness.dark : Brightness.light;
  final baseTextTheme = ThemeData(brightness: brightness).textTheme;
  final bodyTheme = loadGoogleFonts
      ? _applyGoogleBodyFont(baseTextTheme)
      : baseTextTheme;

  final textTheme = bodyTheme.apply(
    bodyColor: palette.foreground,
    displayColor: palette.foreground,
  );

  final scheme = ColorScheme(
    brightness: brightness,
    primary: palette.primary,
    onPrimary: palette.onPrimary,
    secondary: palette.secondary,
    onSecondary: palette.onSecondary,
    error: palette.destructive,
    onError: Colors.white,
    surface: palette.card,
    onSurface: palette.foreground,
    outline: palette.border,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: palette.background,
    cardColor: palette.card,
    dividerColor: palette.border,
    textTheme: textTheme.copyWith(
      displayLarge: (loadGoogleFonts
              ? GoogleFonts.afacad(textStyle: textTheme.displayLarge)
              : textTheme.displayLarge)
          ?.copyWith(fontWeight: FontWeight.w900, letterSpacing: -1.0),
      displayMedium: (loadGoogleFonts
              ? GoogleFonts.afacad(textStyle: textTheme.displayMedium)
              : textTheme.displayMedium)
          ?.copyWith(fontWeight: FontWeight.w900, letterSpacing: -0.8),
      headlineLarge: (loadGoogleFonts
              ? GoogleFonts.afacad(textStyle: textTheme.headlineLarge)
              : textTheme.headlineLarge)
          ?.copyWith(fontWeight: FontWeight.w900, letterSpacing: -0.7),
      headlineMedium: (loadGoogleFonts
              ? GoogleFonts.afacad(textStyle: textTheme.headlineMedium)
              : textTheme.headlineMedium)
          ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
      titleLarge: (loadGoogleFonts
              ? GoogleFonts.afacad(textStyle: textTheme.titleLarge)
              : textTheme.titleLarge)
          ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.4),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: palette.background,
      foregroundColor: palette.foreground,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: (loadGoogleFonts
              ? GoogleFonts.afacad(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: palette.foreground,
                  letterSpacing: -0.4,
                )
              : TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: palette.foreground,
                )),
    ),
    cardTheme: CardThemeData(
      color: palette.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(palette.radius + 4),
        side: BorderSide(color: palette.border),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.background.withValues(alpha: 0.85),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(palette.radius),
        borderSide: BorderSide(color: palette.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(palette.radius),
        borderSide: BorderSide(color: palette.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(palette.radius),
        borderSide: BorderSide(color: palette.primary, width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(palette.radius),
        borderSide: BorderSide(color: palette.destructive),
      ),
      labelStyle: TextStyle(
        color: palette.mutedForeground,
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
      hintStyle: TextStyle(
        color: palette.mutedForeground.withValues(alpha: 0.72),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: palette.primary,
        foregroundColor: palette.onPrimary,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(palette.radius),
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: palette.foreground,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        side: BorderSide(color: palette.border, width: 1.2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(palette.radius),
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: palette.card.withValues(alpha: 0.96),
      indicatorColor: palette.primary.withValues(alpha: 0.14),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 11.5,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          color: selected ? palette.primary : palette.mutedForeground,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 22,
          color: selected ? palette.primary : palette.mutedForeground,
        );
      }),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: palette.foreground,
      contentTextStyle: TextStyle(
        color: palette.background,
        fontWeight: FontWeight.w700,
      ),
      actionTextColor: palette.accent,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    extensions: <ThemeExtension<dynamic>>[palette],
  );
}
