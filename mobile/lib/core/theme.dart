import 'package:flutter/material.dart';

@immutable
class LedgerPalette extends ThemeExtension<LedgerPalette> {
  const LedgerPalette({
    required this.background,
    required this.card,
    required this.foreground,
    required this.muted,
    required this.mutedForeground,
    required this.primary,
    required this.primaryForeground,
    required this.secondary,
    required this.secondaryForeground,
    required this.accent,
    required this.accentForeground,
    required this.destructive,
    required this.border,
    required this.ruleLine,
    required this.marginLine,
    required this.shadowColor,
    required this.chartPalette,
    required this.isDark,
    required this.isKid,
  });

  final Color background;
  final Color card;
  final Color foreground;
  final Color muted;
  final Color mutedForeground;
  final Color primary;
  final Color primaryForeground;
  final Color secondary;
  final Color secondaryForeground;
  final Color accent;
  final Color accentForeground;
  final Color destructive;
  final Color border;
  final Color ruleLine;
  final Color marginLine;
  final Color shadowColor;
  final List<Color> chartPalette;
  final bool isDark;
  final bool isKid;

  static LedgerPalette of(BuildContext context) {
    return Theme.of(context).extension<LedgerPalette>() ??
        LedgerTheme.lightAdultPalette;
  }

  @override
  LedgerPalette copyWith({
    Color? background,
    Color? card,
    Color? foreground,
    Color? muted,
    Color? mutedForeground,
    Color? primary,
    Color? primaryForeground,
    Color? secondary,
    Color? secondaryForeground,
    Color? accent,
    Color? accentForeground,
    Color? destructive,
    Color? border,
    Color? ruleLine,
    Color? marginLine,
    Color? shadowColor,
    List<Color>? chartPalette,
    bool? isDark,
    bool? isKid,
  }) {
    return LedgerPalette(
      background: background ?? this.background,
      card: card ?? this.card,
      foreground: foreground ?? this.foreground,
      muted: muted ?? this.muted,
      mutedForeground: mutedForeground ?? this.mutedForeground,
      primary: primary ?? this.primary,
      primaryForeground: primaryForeground ?? this.primaryForeground,
      secondary: secondary ?? this.secondary,
      secondaryForeground: secondaryForeground ?? this.secondaryForeground,
      accent: accent ?? this.accent,
      accentForeground: accentForeground ?? this.accentForeground,
      destructive: destructive ?? this.destructive,
      border: border ?? this.border,
      ruleLine: ruleLine ?? this.ruleLine,
      marginLine: marginLine ?? this.marginLine,
      shadowColor: shadowColor ?? this.shadowColor,
      chartPalette: chartPalette ?? this.chartPalette,
      isDark: isDark ?? this.isDark,
      isKid: isKid ?? this.isKid,
    );
  }

  @override
  LedgerPalette lerp(ThemeExtension<LedgerPalette>? other, double t) {
    if (other is! LedgerPalette) return this;
    return LedgerPalette(
      background: Color.lerp(background, other.background, t)!,
      card: Color.lerp(card, other.card, t)!,
      foreground: Color.lerp(foreground, other.foreground, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      mutedForeground: Color.lerp(mutedForeground, other.mutedForeground, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryForeground:
          Color.lerp(primaryForeground, other.primaryForeground, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      secondaryForeground:
          Color.lerp(secondaryForeground, other.secondaryForeground, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentForeground:
          Color.lerp(accentForeground, other.accentForeground, t)!,
      destructive: Color.lerp(destructive, other.destructive, t)!,
      border: Color.lerp(border, other.border, t)!,
      ruleLine: Color.lerp(ruleLine, other.ruleLine, t)!,
      marginLine: Color.lerp(marginLine, other.marginLine, t)!,
      shadowColor: Color.lerp(shadowColor, other.shadowColor, t)!,
      chartPalette: t < 0.5 ? chartPalette : other.chartPalette,
      isDark: t < 0.5 ? isDark : other.isDark,
      isKid: t < 0.5 ? isKid : other.isKid,
    );
  }
}

class LedgerTheme {
  // Warm household ledger — Light Adult
  static const LedgerPalette lightAdultPalette = LedgerPalette(
    background: Color(0xFFFAF6EE),
    card: Color(0xFFFDFBF6),
    foreground: Color(0xFF352F28),
    muted: Color(0xFFF1EAE0),
    mutedForeground: Color(0xFF6B6257),
    primary: Color(0xFF275838),
    primaryForeground: Color(0xFFFAF6EE),
    secondary: Color(0xFFDCE7D6),
    secondaryForeground: Color(0xFF243A28),
    accent: Color(0xFFE2A829),
    accentForeground: Color(0xFF332610),
    destructive: Color(0xFFC84332),
    border: Color(0xFFDDD5C7),
    ruleLine: Color(0x22275838),
    marginLine: Color(0x30C84332),
    shadowColor: Color(0x18352F28),
    chartPalette: <Color>[
      Color(0xFF275838),
      Color(0xFFE2A829),
      Color(0xFF2E7D87),
      Color(0xFFC86432),
      Color(0xFF8A508F),
      Color(0xFF6C8E3E),
    ],
    isDark: false,
    isKid: false,
  );

  // Warm household ledger — Dark Adult
  static const LedgerPalette darkAdultPalette = LedgerPalette(
    background: Color(0xFF1A1713),
    card: Color(0xFF231F1A),
    foreground: Color(0xFFEFECE6),
    muted: Color(0xFF2C2721),
    mutedForeground: Color(0xFFA89F93),
    primary: Color(0xFF89C997),
    primaryForeground: Color(0xFF18241B),
    secondary: Color(0xFF2D3B2F),
    secondaryForeground: Color(0xFFDCE7D6),
    accent: Color(0xFFE8B647),
    accentForeground: Color(0xFF261C0A),
    destructive: Color(0xFFE06C5A),
    border: Color(0xFF38322B),
    ruleLine: Color(0x2289C997),
    marginLine: Color(0x33E06C5A),
    shadowColor: Color(0x55000000),
    chartPalette: <Color>[
      Color(0xFF89C997),
      Color(0xFFE8B647),
      Color(0xFF5FC2CC),
      Color(0xFFE88A5A),
      Color(0xFFB884BF),
      Color(0xFF9AC263),
    ],
    isDark: true,
    isKid: false,
  );

  // Kid Lite Mode — Light (`age_status == 'minor'`)
  static const LedgerPalette lightKidPalette = LedgerPalette(
    background: Color(0xFFFCF7FF),
    card: Color(0xFFFFFFFF),
    foreground: Color(0xFF2E2238),
    muted: Color(0xFFF3EAFA),
    mutedForeground: Color(0xFF6A587A),
    primary: Color(0xFF7B3FE4),
    primaryForeground: Color(0xFFFFFFFF),
    secondary: Color(0xFFFFE5F1),
    secondaryForeground: Color(0xFF471B35),
    accent: Color(0xFFFFBE0B),
    accentForeground: Color(0xFF382700),
    destructive: Color(0xFFD9385A),
    border: Color(0xFFE3D4F3),
    ruleLine: Color(0x227B3FE4),
    marginLine: Color(0x2AD9385A),
    shadowColor: Color(0x1A4A2574),
    chartPalette: <Color>[
      Color(0xFF7B3FE4),
      Color(0xFFFFBE0B),
      Color(0xFF00B4D8),
      Color(0xFFF15BB5),
      Color(0xFF2EC4B6),
      Color(0xFFFF7B54),
    ],
    isDark: false,
    isKid: true,
  );

  // Kid Lite Mode — Dark (`age_status == 'minor'`)
  static const LedgerPalette darkKidPalette = LedgerPalette(
    background: Color(0xFF1E1726),
    card: Color(0xFF281F33),
    foreground: Color(0xFFF6F0FC),
    muted: Color(0xFF342842),
    mutedForeground: Color(0xFFB5A4C7),
    primary: Color(0xFFB388FF),
    primaryForeground: Color(0xFF211138),
    secondary: Color(0xFF42273B),
    secondaryForeground: Color(0xFFFFD6EA),
    accent: Color(0xFFFFCA3A),
    accentForeground: Color(0xFF2E2000),
    destructive: Color(0xFFFF6B8B),
    border: Color(0xFF443556),
    ruleLine: Color(0x22B388FF),
    marginLine: Color(0x33FF6B8B),
    shadowColor: Color(0x55000000),
    chartPalette: <Color>[
      Color(0xFFB388FF),
      Color(0xFFFFCA3A),
      Color(0xFF48CAE4),
      Color(0xFFFF70A6),
      Color(0xFF56CFE1),
      Color(0xFFFF9770),
    ],
    isDark: true,
    isKid: true,
  );

  static LedgerPalette resolvePalette({
    required bool isDark,
    required bool isKid,
  }) {
    if (isKid) {
      return isDark ? darkKidPalette : lightKidPalette;
    }
    return isDark ? darkAdultPalette : lightAdultPalette;
  }

  static ThemeData buildTheme({
    required bool isDark,
    required bool isKid,
  }) {
    final palette = resolvePalette(isDark: isDark, isKid: isKid);
    final brightness = isDark ? Brightness.dark : Brightness.light;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: palette.primary,
      onPrimary: palette.primaryForeground,
      secondary: palette.secondary,
      onSecondary: palette.secondaryForeground,
      tertiary: palette.accent,
      onTertiary: palette.accentForeground,
      error: palette.destructive,
      onError: Colors.white,
      surface: palette.card,
      onSurface: palette.foreground,
      outline: palette.border,
    );

    final radius = isKid ? 22.0 : 18.0;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.background,
      cardColor: palette.card,
      dividerColor: palette.border,
      extensions: <ThemeExtension<dynamic>>[palette],
      appBarTheme: AppBarTheme(
        backgroundColor: palette.background,
        foregroundColor: palette.foreground,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: palette.foreground,
          fontSize: 20,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.5,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.card,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        labelStyle: TextStyle(
          color: palette.mutedForeground,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
        hintStyle: TextStyle(
          color: palette.mutedForeground.withValues(alpha: 0.75),
          fontSize: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: palette.primary, width: 1.8),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.primary,
          foregroundColor: palette.primaryForeground,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.foreground,
          side: BorderSide(color: palette.border, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.primary,
          textStyle: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.foreground,
        contentTextStyle: TextStyle(
          color: palette.background,
          fontWeight: FontWeight.w600,
        ),
        actionTextColor: palette.accent,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: palette.border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.card,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
    );
  }
}
