// Theme system adapting Cüzdan Koçu's warm Turkish household-ledger aesthetic
// (`frontend/app/globals.css` + `.impeccable.md`) for native mobile.
//
// Supports all 4 visual states:
// 1. Adult Light (default — warm cream paper, deep ink, forest green, kumbara gold)
// 2. Adult Dark (warm espresso cover, parchment ink, sage green, warm gold)
// 3. KidLite Light (auto-triggered when `age_status == 'minor'` — sunny cream,
//    berry orchid, sky aqua, tangerine gold, softer bubbly radii)
// 4. KidLite Dark (`age_status == 'minor'` + dark mode)

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

@immutable
class LedgerTokens extends ThemeExtension<LedgerTokens> {
  const LedgerTokens({
    required this.isDark,
    required this.isKid,
    required this.background,
    required this.foreground,
    required this.card,
    required this.primary,
    required this.primaryForeground,
    required this.secondary,
    required this.secondaryForeground,
    required this.muted,
    required this.mutedForeground,
    required this.accent,
    required this.accentForeground,
    required this.destructive,
    required this.destructiveForeground,
    required this.border,
    required this.input,
    required this.ring,
    required this.chartPalette,
  });

  final bool isDark;
  final bool isKid;
  final Color background;
  final Color foreground;
  final Color card;
  final Color primary;
  final Color primaryForeground;
  final Color secondary;
  final Color secondaryForeground;
  final Color muted;
  final Color mutedForeground;
  final Color accent;
  final Color accentForeground;
  final Color destructive;
  final Color destructiveForeground;
  final Color border;
  final Color input;
  final Color ring;
  final List<Color> chartPalette;

  static const LedgerTokens adultLight = LedgerTokens(
    isDark: false,
    isKid: false,
    background: Color(0xFFFDFAF1),
    foreground: Color(0xFF281B06),
    card: Color(0xFFFFFDF7),
    primary: Color(0xFF184917),
    primaryForeground: Color(0xFFFDFAF1),
    secondary: Color(0xFFE0E5C4),
    secondaryForeground: Color(0xFF1F3313),
    muted: Color(0xFFEFE9D7),
    mutedForeground: Color(0xFF6A5F4A),
    accent: Color(0xFFF4AF38),
    accentForeground: Color(0xFF2B1E08),
    destructive: Color(0xFFD33B36),
    destructiveForeground: Color(0xFFFDFAF1),
    border: Color(0xFFD9D2C1),
    input: Color(0xFFE1DACB),
    ring: Color(0xFF639E56),
    chartPalette: <Color>[
      Color(0xFF184917),
      Color(0xFFF4AF38),
      Color(0xFFB56124),
      Color(0xFF299F9C),
      Color(0xFF9A73B8),
      Color(0xFFD87972),
      Color(0xFF007BAD),
      Color(0xFF4EA683),
    ],
  );

  static const LedgerTokens adultDark = LedgerTokens(
    isDark: true,
    isKid: false,
    background: Color(0xFF1A1407),
    foreground: Color(0xFFF0EBDE),
    card: Color(0xFF241D0E),
    primary: Color(0xFF96C885),
    primaryForeground: Color(0xFF161105),
    secondary: Color(0xFF2A2E19),
    secondaryForeground: Color(0xFFD6DBC1),
    muted: Color(0xFF312B1D),
    mutedForeground: Color(0xFFAFA796),
    accent: Color(0xFFF6BC5D),
    accentForeground: Color(0xFF161105),
    destructive: Color(0xFFE15A50),
    destructiveForeground: Color(0xFFF6F1E7),
    border: Color(0xFF403A2C),
    input: Color(0xFF403A2C),
    ring: Color(0xFF96C885),
    chartPalette: <Color>[
      Color(0xFF96C885),
      Color(0xFFF6BC5D),
      Color(0xFF47B8B5),
      Color(0xFFE88A7E),
      Color(0xFFB98FD8),
      Color(0xFFD68247),
      Color(0xFF56A8D4),
      Color(0xFF68C29D),
    ],
  );

  static const LedgerTokens kidLight = LedgerTokens(
    isDark: false,
    isKid: true,
    background: Color(0xFFFCFBE8),
    foreground: Color(0xFF261D3E),
    card: Color(0xFFFFFEF1),
    primary: Color(0xFFA761D5),
    primaryForeground: Color(0xFFFCFDF4),
    secondary: Color(0xFFACFAEA),
    secondaryForeground: Color(0xFF00385E),
    muted: Color(0xFFF1F0D6),
    mutedForeground: Color(0xFF4F5276),
    accent: Color(0xFFFFAA36),
    accentForeground: Color(0xFF3E1700),
    destructive: Color(0xFFF54748),
    destructiveForeground: Color(0xFFFDFAF1),
    border: Color(0xFFC7CBEF),
    input: Color(0xFFD8DCF9),
    ring: Color(0xFFC07AF1),
    chartPalette: <Color>[
      Color(0xFFA761D5),
      Color(0xFFFFAA36),
      Color(0xFF299F9C),
      Color(0xFFF54748),
      Color(0xFF007BAD),
      Color(0xFF4EA683),
    ],
  );

  static const LedgerTokens kidDark = LedgerTokens(
    isDark: true,
    isKid: true,
    background: Color(0xFF1F1939),
    foreground: Color(0xFFF7F2DF),
    card: Color(0xFF31254D),
    primary: Color(0xFFD798FF),
    primaryForeground: Color(0xFF1D1333),
    secondary: Color(0xFF004062),
    secondaryForeground: Color(0xFFCDF4F6),
    muted: Color(0xFF352E4A),
    mutedForeground: Color(0xFFA7CCCE),
    accent: Color(0xFFFFAF51),
    accentForeground: Color(0xFF221838),
    destructive: Color(0xFFE15A50),
    destructiveForeground: Color(0xFFF6F1E7),
    border: Color(0xFF4A4165),
    input: Color(0xFF4A4165),
    ring: Color(0xFFD798FF),
    chartPalette: <Color>[
      Color(0xFFD798FF),
      Color(0xFFFFAF51),
      Color(0xFF5EE0D6),
      Color(0xFFFF7D7D),
      Color(0xFF7EC8FF),
      Color(0xFF8BE2AA),
    ],
  );

  Color chartColor(int index) => chartPalette[index % chartPalette.length];

  @override
  LedgerTokens copyWith({
    bool? isDark,
    bool? isKid,
    Color? background,
    Color? foreground,
    Color? card,
    Color? primary,
    Color? primaryForeground,
    Color? secondary,
    Color? secondaryForeground,
    Color? muted,
    Color? mutedForeground,
    Color? accent,
    Color? accentForeground,
    Color? destructive,
    Color? destructiveForeground,
    Color? border,
    Color? input,
    Color? ring,
    List<Color>? chartPalette,
  }) {
    return LedgerTokens(
      isDark: isDark ?? this.isDark,
      isKid: isKid ?? this.isKid,
      background: background ?? this.background,
      foreground: foreground ?? this.foreground,
      card: card ?? this.card,
      primary: primary ?? this.primary,
      primaryForeground: primaryForeground ?? this.primaryForeground,
      secondary: secondary ?? this.secondary,
      secondaryForeground: secondaryForeground ?? this.secondaryForeground,
      muted: muted ?? this.muted,
      mutedForeground: mutedForeground ?? this.mutedForeground,
      accent: accent ?? this.accent,
      accentForeground: accentForeground ?? this.accentForeground,
      destructive: destructive ?? this.destructive,
      destructiveForeground:
          destructiveForeground ?? this.destructiveForeground,
      border: border ?? this.border,
      input: input ?? this.input,
      ring: ring ?? this.ring,
      chartPalette: chartPalette ?? this.chartPalette,
    );
  }

  @override
  LedgerTokens lerp(ThemeExtension<LedgerTokens>? other, double t) {
    if (other is! LedgerTokens) return this;
    return LedgerTokens(
      isDark: t < 0.5 ? isDark : other.isDark,
      isKid: t < 0.5 ? isKid : other.isKid,
      background: Color.lerp(background, other.background, t)!,
      foreground: Color.lerp(foreground, other.foreground, t)!,
      card: Color.lerp(card, other.card, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryForeground: Color.lerp(
        primaryForeground,
        other.primaryForeground,
        t,
      )!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      secondaryForeground: Color.lerp(
        secondaryForeground,
        other.secondaryForeground,
        t,
      )!,
      muted: Color.lerp(muted, other.muted, t)!,
      mutedForeground: Color.lerp(mutedForeground, other.mutedForeground, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentForeground: Color.lerp(
        accentForeground,
        other.accentForeground,
        t,
      )!,
      destructive: Color.lerp(destructive, other.destructive, t)!,
      destructiveForeground: Color.lerp(
        destructiveForeground,
        other.destructiveForeground,
        t,
      )!,
      border: Color.lerp(border, other.border, t)!,
      input: Color.lerp(input, other.input, t)!,
      ring: Color.lerp(ring, other.ring, t)!,
      chartPalette: t < 0.5 ? chartPalette : other.chartPalette,
    );
  }
}

extension LedgerThemeContext on BuildContext {
  LedgerTokens get ledger =>
      Theme.of(this).extension<LedgerTokens>() ?? LedgerTokens.adultLight;

  TextStyle displayStyle({
    double fontSize = 24,
    FontWeight fontWeight = FontWeight.w800,
    Color? color,
    double height = 1.08,
    double letterSpacing = -0.5,
    bool tabular = false,
  }) {
    final tokens = ledger;
    final base = CuzdanTheme.useGoogleFonts
        ? GoogleFonts.afacad(
            fontSize: fontSize,
            fontWeight: fontWeight,
            color: color ?? tokens.foreground,
            height: height,
            letterSpacing: letterSpacing,
          )
        : TextStyle(
            fontSize: fontSize,
            fontWeight: fontWeight,
            color: color ?? tokens.foreground,
            height: height,
            letterSpacing: letterSpacing,
          );
    return tabular
        ? base.copyWith(
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          )
        : base;
  }

  TextStyle eyebrowStyle({Color? color}) {
    final tokens = ledger;
    final base = CuzdanTheme.useGoogleFonts
        ? GoogleFonts.afacad(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: color ?? tokens.mutedForeground,
            letterSpacing: 2.0,
          )
        : TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: color ?? tokens.mutedForeground,
            letterSpacing: 2.0,
          );
    return base;
  }
}

class CuzdanTheme {
  CuzdanTheme._();

  /// Disabled in unit/widget tests so tests never trigger network font fetches.
  static bool useGoogleFonts = true;

  static ThemeData build({required bool isDark, required bool isKid}) {
    final tokens = isKid
        ? (isDark ? LedgerTokens.kidDark : LedgerTokens.kidLight)
        : (isDark ? LedgerTokens.adultDark : LedgerTokens.adultLight);
    final radius = isKid ? 20.0 : 16.0;

    final baseTextTheme = isDark
        ? ThemeData.dark().textTheme
        : ThemeData.light().textTheme;
    final bodyFontFamily = useGoogleFonts
        ? GoogleFonts.commissioner().fontFamily
        : null;

    final textTheme = baseTextTheme.apply(
      fontFamily: bodyFontFamily,
      bodyColor: tokens.foreground,
      displayColor: tokens.foreground,
    );

    final scheme = ColorScheme(
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: tokens.primary,
      onPrimary: tokens.primaryForeground,
      primaryContainer: tokens.secondary,
      onPrimaryContainer: tokens.secondaryForeground,
      secondary: tokens.secondary,
      onSecondary: tokens.secondaryForeground,
      secondaryContainer: tokens.accent.withValues(alpha: 0.25),
      onSecondaryContainer: tokens.accentForeground,
      tertiary: tokens.accent,
      onTertiary: tokens.accentForeground,
      error: tokens.destructive,
      onError: tokens.destructiveForeground,
      surface: tokens.card,
      onSurface: tokens.foreground,
      onSurfaceVariant: tokens.mutedForeground,
      outline: tokens.border,
      outlineVariant: tokens.border.withValues(alpha: 0.6),
      shadow: Colors.black.withValues(alpha: isDark ? 0.45 : 0.12),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      scaffoldBackgroundColor: tokens.background,
      colorScheme: scheme,
      textTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[tokens],
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.card.withValues(alpha: 0.94),
        foregroundColor: tokens.foreground,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: tokens.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: tokens.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.background.withValues(alpha: isDark ? 0.72 : 0.85),
        contentPadding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: isKid ? 15 : 13,
        ),
        labelStyle: TextStyle(
          color: tokens.mutedForeground,
          fontWeight: FontWeight.w600,
          fontSize: 13.5,
        ),
        hintStyle: TextStyle(
          color: tokens.mutedForeground.withValues(alpha: 0.78),
          fontSize: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: tokens.input),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: tokens.input),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: tokens.ring, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: tokens.destructive),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: tokens.primary,
          foregroundColor: tokens.primaryForeground,
          minimumSize: Size(44, isKid ? 50 : 46),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.foreground,
          minimumSize: Size(44, isKid ? 48 : 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          side: BorderSide(color: tokens.border),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: tokens.primary,
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: tokens.foreground,
        contentTextStyle: TextStyle(
          color: tokens.background,
          fontWeight: FontWeight.w600,
          fontSize: 13.5,
        ),
        actionTextColor: tokens.accent,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tokens.card,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: tokens.card,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: tokens.border),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: tokens.border.withValues(alpha: 0.75),
        thickness: 1,
      ),
    );
  }
}
