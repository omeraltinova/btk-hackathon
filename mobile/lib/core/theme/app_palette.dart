import 'package:flutter/material.dart';

/// Color tokens for the household-ledger theme.
///
/// Values are the OKLCH tokens from `frontend/app/globals.css` converted to
/// sRGB (light, dark, kid-light, kid-dark). Kid mode maps to
/// `data-kid-mode="on"`: softer purples/peach/teal, larger radius — triggered
/// by `age_status == 'minor'` exactly like the web `KidModeProvider`.
@immutable
class AppPalette {
  const AppPalette({
    required this.brightness,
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
    required this.radius,
    required this.isKid,
  });

  final Brightness brightness;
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
  final double radius;
  final bool isKid;

  bool get isDark => brightness == Brightness.dark;

  // --- Warm household ledger (adult) ---------------------------------------

  static const light = AppPalette(
    brightness: Brightness.light,
    background: Color(0xFFFDFAF1),
    foreground: Color(0xFF281B06),
    card: Color(0xFFFFFDF7),
    cardForeground: Color(0xFF281B06),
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
    radius: 16,
    isKid: false,
  );

  static const dark = AppPalette(
    brightness: Brightness.dark,
    background: Color(0xFF1A1407),
    foreground: Color(0xFFF0EBDE),
    card: Color(0xFF241D0E),
    cardForeground: Color(0xFFF0EBDE),
    primary: Color(0xFF96C885),
    primaryForeground: Color(0xFF161105),
    secondary: Color(0xFF2A2E19),
    secondaryForeground: Color(0xFFD6DBC1),
    muted: Color(0xFF312B1D),
    mutedForeground: Color(0xFFAFA796),
    accent: Color(0xFFF6BC5D),
    accentForeground: Color(0xFF161105),
    destructive: Color(0xFFE15A50),
    destructiveForeground: Color(0xFFF0EBDE),
    border: Color(0xFF403A2C),
    input: Color(0xFF403A2C),
    ring: Color(0xFF96C885),
    radius: 16,
    isKid: false,
  );

  // --- Kid lite (age_status == minor) ---------------------------------------

  static const kidLight = AppPalette(
    brightness: Brightness.light,
    background: Color(0xFFFCFBE8),
    foreground: Color(0xFF261D3E),
    card: Color(0xFFFFFEF1),
    cardForeground: Color(0xFF261D3E),
    primary: Color(0xFFA761D5),
    primaryForeground: Color(0xFFFCFDF4),
    secondary: Color(0xFFACFAEA),
    secondaryForeground: Color(0xFF00385E),
    muted: Color(0xFFF1F0D6),
    mutedForeground: Color(0xFF4F5276),
    accent: Color(0xFFFFAA36),
    accentForeground: Color(0xFF3E1700),
    destructive: Color(0xFFF54748),
    destructiveForeground: Color(0xFFFCFDF4),
    border: Color(0xFFC7CBEF),
    input: Color(0xFFD8DCF9),
    ring: Color(0xFFC07AF1),
    radius: 24,
    isKid: true,
  );

  static const kidDark = AppPalette(
    brightness: Brightness.dark,
    background: Color(0xFF1F1939),
    foreground: Color(0xFFF7F2DF),
    card: Color(0xFF31254D),
    cardForeground: Color(0xFFF7F2DF),
    primary: Color(0xFFD798FF),
    primaryForeground: Color(0xFF1D1333),
    secondary: Color(0xFF004062),
    secondaryForeground: Color(0xFFCDF4F6),
    muted: Color(0xFF352E4A),
    mutedForeground: Color(0xFFA7CCCE),
    accent: Color(0xFFFFAF51),
    accentForeground: Color(0xFF221838),
    destructive: Color(0xFFF54748),
    destructiveForeground: Color(0xFFF7F2DF),
    border: Color(0xFF4A4165),
    input: Color(0xFF4A4165),
    ring: Color(0xFFD798FF),
    radius: 24,
    isKid: true,
  );

  static AppPalette resolve({required bool dark, required bool kid}) {
    if (kid) return dark ? kidDark : kidLight;
    return dark ? AppPalette.dark : light;
  }

  /// Envelope/goal severity colors derived from the palette contract:
  /// safe → green-ish (primary), watch → gold accent, over → destructive.
  Color severityColor(String severity) => switch (severity) {
        'critical' || 'over' || 'over_limit' => destructive,
        'warning' || 'watch' || 'at_risk' => accent,
        _ => primary,
      };
}

/// Exposes the active [AppPalette] through the widget tree.
class AppPaletteScope extends InheritedWidget {
  const AppPaletteScope({
    super.key,
    required this.palette,
    required super.child,
  });

  final AppPalette palette;

  static AppPalette of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<AppPaletteScope>();
    assert(scope != null, 'AppPaletteScope missing above $context');
    return scope!.palette;
  }

  @override
  bool updateShouldNotify(AppPaletteScope oldWidget) =>
      palette != oldWidget.palette;
}
