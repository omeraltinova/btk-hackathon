import 'package:flutter/material.dart';

/// Design tokens ported from the web client's OKLCH palette
/// (`frontend/app/globals.css`). The "warm ledger / notebook" identity is
/// preserved: cream paper, deep green primary, amber accent, hard offset
/// shadows instead of soft blurs.
class AppColors {
  AppColors._();

  // ---- Light theme (converted from OKLCH) ----
  static const Color lightBackground = Color(0xFFFDFAF1);
  static const Color lightForeground = Color(0xFF281B06);
  static const Color lightCard = Color(0xFFFFFDF7);
  static const Color lightPrimary = Color(0xFF184917);
  static const Color lightPrimaryFg = Color(0xFFFDFAF1);
  static const Color lightSecondary = Color(0xFFE0E5C4);
  static const Color lightSecondaryFg = Color(0xFF1F3313);
  static const Color lightMuted = Color(0xFFEFE9D7);
  static const Color lightMutedFg = Color(0xFF6A5F4A);
  static const Color lightAccent = Color(0xFFF4AF38);
  static const Color lightAccentFg = Color(0xFF2B1E08);
  static const Color lightDestructive = Color(0xFFD33B36);
  static const Color lightDestructiveFg = Color(0xFFFDFAF1);
  static const Color lightBorder = Color(0xFFD9D2C1);
  static const Color lightInput = Color(0xFFE1DACB);
  static const Color lightRing = Color(0xFF639E56);

  // ---- Dark theme (converted from OKLCH) ----
  static const Color darkBackground = Color(0xFF1A1407);
  static const Color darkForeground = Color(0xFFF0EBDE);
  static const Color darkCard = Color(0xFF241D0E);
  static const Color darkPrimary = Color(0xFF96C885);
  static const Color darkPrimaryFg = Color(0xFF161105);
  static const Color darkSecondary = Color(0xFF2A2E19);
  static const Color darkSecondaryFg = Color(0xFFD6DBC1);
  static const Color darkMuted = Color(0xFF312B1D);
  static const Color darkMutedFg = Color(0xFFAFA796);
  static const Color darkAccent = Color(0xFFF6BC5D);
  static const Color darkAccentFg = Color(0xFF161105);
  static const Color darkDestructive = Color(0xFFE15A50);
  static const Color darkDestructiveFg = Color(0xFFF6F1E7);
  static const Color darkBorder = Color(0xFF403A2C);
  static const Color darkInput = Color(0xFF403A2C);
  static const Color darkRing = Color(0xFF96C885);

  /// Semantic palette resolved per brightness; widgets use this instead of
  /// hard-coded hex values so dark mode stays consistent.
  static LedgerPalette of(Brightness brightness) =>
      brightness == Brightness.dark ? const LedgerPalette.dark() : const LedgerPalette.light();
}

/// One bundle of resolved colors for the current brightness.
class LedgerPalette {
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
    required this.onDestructive,
    required this.border,
    required this.input,
    required this.ring,
    required this.brightness,
  });

  const LedgerPalette.light()
      : this(
          brightness: Brightness.light,
          background: AppColors.lightBackground,
          foreground: AppColors.lightForeground,
          card: AppColors.lightCard,
          primary: AppColors.lightPrimary,
          onPrimary: AppColors.lightPrimaryFg,
          secondary: AppColors.lightSecondary,
          onSecondary: AppColors.lightSecondaryFg,
          muted: AppColors.lightMuted,
          mutedForeground: AppColors.lightMutedFg,
          accent: AppColors.lightAccent,
          onAccent: AppColors.lightAccentFg,
          destructive: AppColors.lightDestructive,
          onDestructive: AppColors.lightDestructiveFg,
          border: AppColors.lightBorder,
          input: AppColors.lightInput,
          ring: AppColors.lightRing,
        );

  const LedgerPalette.dark()
      : this(
          brightness: Brightness.dark,
          background: AppColors.darkBackground,
          foreground: AppColors.darkForeground,
          card: AppColors.darkCard,
          primary: AppColors.darkPrimary,
          onPrimary: AppColors.darkPrimaryFg,
          secondary: AppColors.darkSecondary,
          onSecondary: AppColors.darkSecondaryFg,
          muted: AppColors.darkMuted,
          mutedForeground: AppColors.darkMutedFg,
          accent: AppColors.darkAccent,
          onAccent: AppColors.darkAccentFg,
          destructive: AppColors.darkDestructive,
          onDestructive: AppColors.darkDestructiveFg,
          border: AppColors.darkBorder,
          input: AppColors.darkInput,
          ring: AppColors.darkRing,
        );

  final Brightness brightness;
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
  final Color onDestructive;
  final Color border;
  final Color input;
  final Color ring;

  /// Income green (slightly brighter than primary for charts).
  Color get income => const Color(0xFF3E7C36);

  /// Expense red, softer than destructive for charts.
  Color get expense => const Color(0xFFD33B36);

  /// Chart series colors, ledger-sticker style.
  List<Color> get chartSeries => const [
        Color(0xFF184917),
        Color(0xFFF4AF38),
        Color(0xFF639E56),
        Color(0xFFB05E27),
        Color(0xFF7A8B4A),
        Color(0xFF8A4E85),
        Color(0xFF3E7C9E),
        Color(0xFFC2452F),
        Color(0xFF5B6D33),
        Color(0xFF9C7B3B),
      ];
}
