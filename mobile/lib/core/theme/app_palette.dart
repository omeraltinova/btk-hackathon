import 'package:flutter/material.dart';

/// Warm household-ledger palette adapted from the web OKLCH tokens.
///
/// The mobile app keeps the same visual language (paper, ink, sage, gold) but
/// re-tunes contrast and touch surfaces for phones. Kid mode gets a softer
/// peach/lavender/teal variant, matching the web `[data-kid-mode="on"]` theme.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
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
    required this.ring,
    required this.rule,
    required this.paperShadow,
    required this.savings,
    required this.savingsSoft,
    required this.warning,
    required this.success,
    required this.isKid,
    required this.isDark,
  });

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
  final Color ring;

  /// Faint ruled-paper line color.
  final Color rule;

  /// Offset paper shadow used by ledger sheets.
  final Color paperShadow;

  /// Accumulation/birikim green.
  final Color savings;
  final Color savingsSoft;

  final Color warning;
  final Color success;
  final bool isKid;
  final bool isDark;

  static const AppPalette light = AppPalette(
    background: Color(0xFFFAF6EC),
    foreground: Color(0xFF2E2A22),
    card: Color(0xFFFDFBF5),
    cardForeground: Color(0xFF2E2A22),
    primary: Color(0xFF1F4D33),
    primaryForeground: Color(0xFFFAF6EC),
    secondary: Color(0xFFE4E8D2),
    secondaryForeground: Color(0xFF2A3D2C),
    muted: Color(0xFFEDE5D6),
    mutedForeground: Color(0xFF6F665A),
    accent: Color(0xFFE9A94D),
    accentForeground: Color(0xFF3A2F1E),
    destructive: Color(0xFFC2452E),
    destructiveForeground: Color(0xFFFAF6EC),
    border: Color(0xFFD8CFC0),
    input: Color(0xFFE2D9CA),
    ring: Color(0xFF5C8A5E),
    rule: Color(0x1F6F665A),
    paperShadow: Color(0x29E9A94D),
    savings: Color(0xFF2F7A4F),
    savingsSoft: Color(0xFFDCEFE2),
    warning: Color(0xFFB57619),
    success: Color(0xFF2F7A4F),
    isKid: false,
    isDark: false,
  );

  static const AppPalette dark = AppPalette(
    background: Color(0xFF221F19),
    foreground: Color(0xFFF0EADF),
    card: Color(0xFF2B2720),
    cardForeground: Color(0xFFF0EADF),
    primary: Color(0xFF9CC79C),
    primaryForeground: Color(0xFF1A201A),
    secondary: Color(0xFF3A3A2C),
    secondaryForeground: Color(0xFFDDE5CE),
    muted: Color(0xFF3A352C),
    mutedForeground: Color(0xFFBDB3A3),
    accent: Color(0xFFE9C06A),
    accentForeground: Color(0xFF2B2214),
    destructive: Color(0xFFD96A52),
    destructiveForeground: Color(0xFF231A16),
    border: Color(0xFF4A4438),
    input: Color(0xFF4A4438),
    ring: Color(0xFF9CC79C),
    rule: Color(0x33BDB3A3),
    paperShadow: Color(0x332B2214),
    savings: Color(0xFF8FD3A8),
    savingsSoft: Color(0xFF2C4034),
    warning: Color(0xFFE3B45F),
    success: Color(0xFF8FD3A8),
    isKid: false,
    isDark: true,
  );

  static const AppPalette kidLight = AppPalette(
    background: Color(0xFFFFF6EE),
    foreground: Color(0xFF3B3145),
    card: Color(0xFFFFFCF8),
    cardForeground: Color(0xFF3B3145),
    primary: Color(0xFF7C5CBF),
    primaryForeground: Color(0xFFFFFCF8),
    secondary: Color(0xFFDDF3EA),
    secondaryForeground: Color(0xFF23544C),
    muted: Color(0xFFF6E7DA),
    mutedForeground: Color(0xFF7A6A62),
    accent: Color(0xFFFFB86B),
    accentForeground: Color(0xFF4A2E12),
    destructive: Color(0xFFC9564B),
    destructiveForeground: Color(0xFFFFFCF8),
    border: Color(0xFFEAD7C8),
    input: Color(0xFFF0DFD0),
    ring: Color(0xFF7C5CBF),
    rule: Color(0x1F7A6A62),
    paperShadow: Color(0x26FFB86B),
    savings: Color(0xFF2F8F83),
    savingsSoft: Color(0xFFDDF3EA),
    warning: Color(0xFFB57619),
    success: Color(0xFF2F8F83),
    isKid: true,
    isDark: false,
  );

  static const AppPalette kidDark = AppPalette(
    background: Color(0xFF2A2433),
    foreground: Color(0xFFF6EDE6),
    card: Color(0xFF352D40),
    cardForeground: Color(0xFFF6EDE6),
    primary: Color(0xFFC7B2F2),
    primaryForeground: Color(0xFF2A2433),
    secondary: Color(0xFF3D4A45),
    secondaryForeground: Color(0xFFDDF3EA),
    muted: Color(0xFF413849),
    mutedForeground: Color(0xFFD3C5C9),
    accent: Color(0xFFFFC98A),
    accentForeground: Color(0xFF3B2A16),
    destructive: Color(0xFFE08A7C),
    destructiveForeground: Color(0xFF2A1D1A),
    border: Color(0xFF544860),
    input: Color(0xFF544860),
    ring: Color(0xFFC7B2F2),
    rule: Color(0x33D3C5C9),
    paperShadow: Color(0x332A1D1A),
    savings: Color(0xFF9BDCCF),
    savingsSoft: Color(0xFF2F4A45),
    warning: Color(0xFFF0C778),
    success: Color(0xFF9BDCCF),
    isKid: true,
    isDark: true,
  );

  static AppPalette of(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>();
    return palette ?? light;
  }

  @override
  AppPalette copyWith({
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
    Color? ring,
    Color? rule,
    Color? paperShadow,
    Color? savings,
    Color? savingsSoft,
    Color? warning,
    Color? success,
    bool? isKid,
    bool? isDark,
  }) {
    return AppPalette(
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
      ring: ring ?? this.ring,
      rule: rule ?? this.rule,
      paperShadow: paperShadow ?? this.paperShadow,
      savings: savings ?? this.savings,
      savingsSoft: savingsSoft ?? this.savingsSoft,
      warning: warning ?? this.warning,
      success: success ?? this.success,
      isKid: isKid ?? this.isKid,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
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
      ring: Color.lerp(ring, other.ring, t)!,
      rule: Color.lerp(rule, other.rule, t)!,
      paperShadow: Color.lerp(paperShadow, other.paperShadow, t)!,
      savings: Color.lerp(savings, other.savings, t)!,
      savingsSoft: Color.lerp(savingsSoft, other.savingsSoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      success: Color.lerp(success, other.success, t)!,
      isKid: t < 0.5 ? isKid : other.isKid,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}
