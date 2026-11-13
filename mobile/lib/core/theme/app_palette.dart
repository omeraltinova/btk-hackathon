import 'package:flutter/material.dart';

/// Brand colors converted from the OKLCH tokens in `frontend/app/globals.css`.
/// Light/dark follow `:root` and `.dark`; the kid variants follow
/// `:root[data-kid-mode="on"]`. Use these instead of hard-coded colors.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.brightness,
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
  });

  static const AppPalette light = AppPalette(
    brightness: Brightness.light,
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
  );

  static const AppPalette dark = AppPalette(
    brightness: Brightness.dark,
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
  );

  static const AppPalette kidLight = AppPalette(
    brightness: Brightness.light,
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
  );

  static const AppPalette kidDark = AppPalette(
    brightness: Brightness.dark,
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
  );

  static AppPalette select({required Brightness brightness, required bool isKid}) {
    if (isKid) return brightness == Brightness.dark ? kidDark : kidLight;
    return brightness == Brightness.dark ? dark : light;
  }

  final Brightness brightness;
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

  /// Ruled notebook lines (`ledger-sheet`).
  Color get ruledLine => border.withValues(alpha: 0.6);

  /// Red margin line on ledger sheets.
  Color get marginLine => destructive.withValues(alpha: 0.3);

  /// Ledger sheet surface: card tinted 12% with accent.
  Color get ledgerSurface => Color.lerp(card, accent, 0.12) ?? card;

  /// Cash envelope surface: secondary tinted into card.
  Color get envelopeSurface => Color.lerp(card, secondary, 0.62) ?? card;

  /// Receipt tape surface.
  Color get tapeSurface => Color.lerp(card, background, 0.05) ?? card;

  /// Money in: primary green.
  Color get income => primary;

  /// Money out: destructive red.
  Color get expense => destructive;

  /// Birikim (accumulation) reads as mint/green; tasarruf (savings from
  /// spending) reads as gold. Keep this meaning across screens.
  Color get accumulation => primary;
  Color get reduction => accent;

  double get radius => isKid ? 22 : 16;
  double get radiusLarge => isKid ? 30 : 24;

  @override
  AppPalette copyWith({
    Brightness? brightness,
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
  }) => AppPalette(
    brightness: brightness ?? this.brightness,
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
    destructiveForeground: destructiveForeground ?? this.destructiveForeground,
    border: border ?? this.border,
    input: input ?? this.input,
    ring: ring ?? this.ring,
  );

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      isKid: t < 0.5 ? isKid : other.isKid,
      background: Color.lerp(background, other.background, t) ?? background,
      foreground: Color.lerp(foreground, other.foreground, t) ?? foreground,
      card: Color.lerp(card, other.card, t) ?? card,
      primary: Color.lerp(primary, other.primary, t) ?? primary,
      primaryForeground:
          Color.lerp(primaryForeground, other.primaryForeground, t) ?? primaryForeground,
      secondary: Color.lerp(secondary, other.secondary, t) ?? secondary,
      secondaryForeground:
          Color.lerp(secondaryForeground, other.secondaryForeground, t) ?? secondaryForeground,
      muted: Color.lerp(muted, other.muted, t) ?? muted,
      mutedForeground: Color.lerp(mutedForeground, other.mutedForeground, t) ?? mutedForeground,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      accentForeground: Color.lerp(accentForeground, other.accentForeground, t) ?? accentForeground,
      destructive: Color.lerp(destructive, other.destructive, t) ?? destructive,
      destructiveForeground:
          Color.lerp(destructiveForeground, other.destructiveForeground, t) ??
          destructiveForeground,
      border: Color.lerp(border, other.border, t) ?? border,
      input: Color.lerp(input, other.input, t) ?? input,
      ring: Color.lerp(ring, other.ring, t) ?? ring,
    );
  }
}

extension AppPaletteContext on BuildContext {
  /// The palette for this part of the tree (kid-aware, light or dark).
  AppPalette get palette => Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}
