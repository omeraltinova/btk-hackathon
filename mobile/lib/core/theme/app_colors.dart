import 'package:flutter/material.dart';

/// Semantic color tokens translated faithfully from `frontend/app/globals.css`
/// OKLCH definitions across all 4 modes: Adult Light, Adult Dark, Kid Light, Kid Dark.
@immutable
class CuzdanColors extends ThemeExtension<CuzdanColors> {
  const CuzdanColors({
    required this.isKid,
    required this.isDark,
    required this.background,
    required this.foreground,
    required this.card,
    required this.cardForeground,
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
    required this.ledgerFill,
    required this.receiptFill,
    required this.envelopeFill,
    required this.marginRule,
  });

  final bool isKid;
  final bool isDark;
  final Color background;
  final Color foreground;
  final Color card;
  final Color cardForeground;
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
  final Color ledgerFill;
  final Color receiptFill;
  final Color envelopeFill;
  final Color marginRule;

  /// Six-tone accessible chart palette aligned with web `CHART_COLORS`.
  List<Color> get chartPalette => <Color>[
    primary,
    accent,
    const Color(0xFF47A39E),
    const Color(0xFFD6735B),
    const Color(0xFF9E68BA),
    const Color(0xFFB3863C),
  ];

  /// Adult Light — warm cream household ledger paper, deep forest green, kumbara gold.
  static const CuzdanColors adultLight = CuzdanColors(
    isKid: false,
    isDark: false,
    background: Color(0xFFFBF8EE),
    foreground: Color(0xFF281E12),
    card: Color(0xFFFEFDF6),
    cardForeground: Color(0xFF281E12),
    primary: Color(0xFF204B24),
    primaryForeground: Color(0xFFFBF8EE),
    secondary: Color(0xFFE4E8CE),
    secondaryForeground: Color(0xFF233A22),
    muted: Color(0xFFEFEAD9),
    mutedForeground: Color(0xFF6E614E),
    accent: Color(0xFFE8B342),
    accentForeground: Color(0xFF2C2012),
    destructive: Color(0xFFC73F2D),
    destructiveForeground: Color(0xFFFBF8EE),
    border: Color(0xFFDAD3C1),
    input: Color(0xFFE2DCCB),
    ledgerFill: Color(0xFFFCF6E3),
    receiptFill: Color(0xFFFEFDF7),
    envelopeFill: Color(0xFFEEF0DE),
    marginRule: Color(0x47C73F2D),
  );

  /// Adult Dark — warm charcoal-espresso desk, soft sage green, warm gold.
  static const CuzdanColors adultDark = CuzdanColors(
    isKid: false,
    isDark: true,
    background: Color(0xFF1A1610),
    foreground: Color(0xFFEFEAD9),
    card: Color(0xFF241F17),
    cardForeground: Color(0xFFEFEAD9),
    primary: Color(0xFF8EC98A),
    primaryForeground: Color(0xFF16120D),
    secondary: Color(0xFF2E3123),
    secondaryForeground: Color(0xFFDCE2C9),
    muted: Color(0xFF322C23),
    mutedForeground: Color(0xFFB2A794),
    accent: Color(0xFFEAC05B),
    accentForeground: Color(0xFF16120D),
    destructive: Color(0xFFDC5B48),
    destructiveForeground: Color(0xFFF6F2E6),
    border: Color(0xFF433C31),
    input: Color(0xFF433C31),
    ledgerFill: Color(0xFF2A241B),
    receiptFill: Color(0xFF27231A),
    envelopeFill: Color(0xFF292A1E),
    marginRule: Color(0x45DC5B48),
  );

  /// Kid Light — playful buttercream, vibrant plum-violet, aqua mint, sunny amber.
  static const CuzdanColors kidLight = CuzdanColors(
    isKid: true,
    isDark: false,
    background: Color(0xFFFBFBE6),
    foreground: Color(0xFF2D1D44),
    card: Color(0xFFFEFEEF),
    cardForeground: Color(0xFF2D1D44),
    primary: Color(0xFFAC4EC6),
    primaryForeground: Color(0xFFFDFDF2),
    secondary: Color(0xFFC9F2EA),
    secondaryForeground: Color(0xFF173B59),
    muted: Color(0xFFF3F1D6),
    mutedForeground: Color(0xFF5B4F78),
    accent: Color(0xFFF9B83C),
    accentForeground: Color(0xFF382107),
    destructive: Color(0xFFE44D3A),
    destructiveForeground: Color(0xFFFBF8EE),
    border: Color(0xFFD4CCE6),
    input: Color(0xFFE3DDF1),
    ledgerFill: Color(0xFFFAF3FA),
    receiptFill: Color(0xFFF6FDFB),
    envelopeFill: Color(0xFFE2F7F2),
    marginRule: Color(0x00000000),
  );

  /// Kid Dark — twilight plum, luminous lavender-orchid, sunny amber.
  static const CuzdanColors kidDark = CuzdanColors(
    isKid: true,
    isDark: true,
    background: Color(0xFF221837),
    foreground: Color(0xFFF7F1DA),
    card: Color(0xFF31214C),
    cardForeground: Color(0xFFF7F1DA),
    primary: Color(0xFFD98AF0),
    primaryForeground: Color(0xFF201334),
    secondary: Color(0xFF1C405E),
    secondaryForeground: Color(0xFFDAF5F4),
    muted: Color(0xFF352A4A),
    mutedForeground: Color(0xFFB4D3D4),
    accent: Color(0xFFF5BA4B),
    accentForeground: Color(0xFF25173B),
    destructive: Color(0xFFE85B48),
    destructiveForeground: Color(0xFFF7F1DA),
    border: Color(0xFF4E3D6B),
    input: Color(0xFF4E3D6B),
    ledgerFill: Color(0xFF382757),
    receiptFill: Color(0xFF2B284D),
    envelopeFill: Color(0xFF243354),
    marginRule: Color(0x00000000),
  );

  /// 12-color curated spending donut palette matching `SpendingChart.tsx`.
  List<Color> get piePalette => <Color>[
    primary,
    accent,
    const Color(0xFFB36D31),
    const Color(0xFF499C9A),
    const Color(0xFF9E6CAE),
    const Color(0xFFD4745D),
    const Color(0xFF497BA9),
    const Color(0xFF54A383),
    const Color(0xFFB9607A),
    const Color(0xFFA7A845),
    const Color(0xFF6B5A9C),
    const Color(0xFFD77C6C),
  ];

  /// 6-color chat chart palette matching `ChatChart.tsx`.
  List<Color> get chatChartPalette => <Color>[
    primary,
    accent,
    const Color(0xFF9E6CAE),
    const Color(0xFF499C9A),
    const Color(0xFFB36D31),
    const Color(0xFFD4745D),
  ];

  Color pieColorAt(int index) {
    final palette = piePalette;
    if (index < palette.length) return palette[index];
    final hue = (index * 137.508 + 143) % 360;
    return HSLColor.fromAHSL(1, hue, 0.45, isDark ? 0.62 : 0.50).toColor();
  }

  @override
  CuzdanColors copyWith({
    bool? isKid,
    bool? isDark,
    Color? background,
    Color? foreground,
    Color? card,
    Color? cardForeground,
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
    Color? ledgerFill,
    Color? receiptFill,
    Color? envelopeFill,
    Color? marginRule,
  }) {
    return CuzdanColors(
      isKid: isKid ?? this.isKid,
      isDark: isDark ?? this.isDark,
      background: background ?? this.background,
      foreground: foreground ?? this.foreground,
      card: card ?? this.card,
      cardForeground: cardForeground ?? this.cardForeground,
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
      ledgerFill: ledgerFill ?? this.ledgerFill,
      receiptFill: receiptFill ?? this.receiptFill,
      envelopeFill: envelopeFill ?? this.envelopeFill,
      marginRule: marginRule ?? this.marginRule,
    );
  }

  @override
  CuzdanColors lerp(ThemeExtension<CuzdanColors>? other, double t) {
    if (other is! CuzdanColors) return this;
    return CuzdanColors(
      isKid: t < 0.5 ? isKid : other.isKid,
      isDark: t < 0.5 ? isDark : other.isDark,
      background: Color.lerp(background, other.background, t)!,
      foreground: Color.lerp(foreground, other.foreground, t)!,
      card: Color.lerp(card, other.card, t)!,
      cardForeground: Color.lerp(cardForeground, other.cardForeground, t)!,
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
      ledgerFill: Color.lerp(ledgerFill, other.ledgerFill, t)!,
      receiptFill: Color.lerp(receiptFill, other.receiptFill, t)!,
      envelopeFill: Color.lerp(envelopeFill, other.envelopeFill, t)!,
      marginRule: Color.lerp(marginRule, other.marginRule, t)!,
    );
  }
}

extension CuzdanThemeX on BuildContext {
  CuzdanColors get colors =>
      Theme.of(this).extension<CuzdanColors>() ?? CuzdanColors.adultLight;

  TextTheme get textTheme => Theme.of(this).textTheme;
}
