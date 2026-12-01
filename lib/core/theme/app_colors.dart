import 'package:flutter/material.dart';

/// SSHLink design tokens.
///
/// The visual language is intentionally quiet: warm neutral canvas, white
/// surfaces, generous radii and a single high-contrast accent. Every screen is
/// built from these values so the app feels consistent on phone, tablet and
/// desktop.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.surfaceElevated,
    required this.primaryText,
    required this.secondaryText,
    required this.tertiaryText,
    required this.separator,
    required this.accent,
    required this.onAccent,
    required this.brand,
    required this.onBrand,
    required this.success,
    required this.warning,
    required this.danger,
    required this.scrim,
    required this.terminalBackground,
  });

  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color surfaceElevated;
  final Color primaryText;
  final Color secondaryText;
  final Color tertiaryText;
  final Color separator;
  final Color accent;
  final Color onAccent;
  final Color brand;
  final Color onBrand;
  final Color success;
  final Color warning;
  final Color danger;
  final Color scrim;
  final Color terminalBackground;

  static const light = AppColors(
    background: Color(0xFFF5F4F2),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFEFEDE9),
    surfaceElevated: Color(0xFFFFFFFF),
    primaryText: Color(0xFF1A1A1A),
    secondaryText: Color(0xFF6B6B6B),
    tertiaryText: Color(0xFF9A9894),
    separator: Color(0xFFE3E1DE),
    accent: Color(0xFF1A1A1A),
    onAccent: Color(0xFFFFFFFF),
    brand: Color(0xFFC9F45B),
    onBrand: Color(0xFF14160D),
    success: Color(0xFF1F9154),
    warning: Color(0xFFC27523),
    danger: Color(0xFFD03A3A),
    scrim: Color(0x66000000),
    terminalBackground: Color(0xFF101114),
  );

  static const dark = AppColors(
    background: Color(0xFF131416),
    surface: Color(0xFF1D1F22),
    surfaceAlt: Color(0xFF272A2E),
    surfaceElevated: Color(0xFF24262A),
    primaryText: Color(0xFFF5F4F2),
    secondaryText: Color(0xFFA8A5A0),
    tertiaryText: Color(0xFF7B7975),
    separator: Color(0xFF34373C),
    accent: Color(0xFFF5F4F2),
    onAccent: Color(0xFF161719),
    brand: Color(0xFFC9F45B),
    onBrand: Color(0xFF14160D),
    success: Color(0xFF4DC782),
    warning: Color(0xFFEBA64E),
    danger: Color(0xFFFF7070),
    scrim: Color(0x99000000),
    terminalBackground: Color(0xFF0D0E10),
  );

  static AppColors of(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>();
    return colors ?? (Theme.of(context).brightness == Brightness.dark ? dark : light);
  }

  AppColors withAccent(Color color, Color foreground) {
    return copyWith(accent: color, onAccent: foreground);
  }

  @override
  AppColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceAlt,
    Color? surfaceElevated,
    Color? primaryText,
    Color? secondaryText,
    Color? tertiaryText,
    Color? separator,
    Color? accent,
    Color? onAccent,
    Color? brand,
    Color? onBrand,
    Color? success,
    Color? warning,
    Color? danger,
    Color? scrim,
    Color? terminalBackground,
  }) {
    return AppColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      primaryText: primaryText ?? this.primaryText,
      secondaryText: secondaryText ?? this.secondaryText,
      tertiaryText: tertiaryText ?? this.tertiaryText,
      separator: separator ?? this.separator,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      brand: brand ?? this.brand,
      onBrand: onBrand ?? this.onBrand,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      scrim: scrim ?? this.scrim,
      terminalBackground: terminalBackground ?? this.terminalBackground,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      surfaceAlt: mix(surfaceAlt, other.surfaceAlt),
      surfaceElevated: mix(surfaceElevated, other.surfaceElevated),
      primaryText: mix(primaryText, other.primaryText),
      secondaryText: mix(secondaryText, other.secondaryText),
      tertiaryText: mix(tertiaryText, other.tertiaryText),
      separator: mix(separator, other.separator),
      accent: mix(accent, other.accent),
      onAccent: mix(onAccent, other.onAccent),
      brand: mix(brand, other.brand),
      onBrand: mix(onBrand, other.onBrand),
      success: mix(success, other.success),
      warning: mix(warning, other.warning),
      danger: mix(danger, other.danger),
      scrim: mix(scrim, other.scrim),
      terminalBackground: mix(terminalBackground, other.terminalBackground),
    );
  }
}

extension AppColorsX on BuildContext {
  AppColors get colors => AppColors.of(this);
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

class AppRadius {
  const AppRadius._();
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 30;
  static const double hero = 36;
  static const double pill = 999;

  static const BorderRadius card = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius sheet = BorderRadius.vertical(top: Radius.circular(xxl));
  static const BorderRadius pillRadius = BorderRadius.all(Radius.circular(pill));
}

class AppSpacing {
  const AppSpacing._();
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double huge = 48;
}

/// Accent presets offered in Settings → Appearance.
class AccentPreset {
  const AccentPreset(this.name, this.color, this.foreground);
  final String name;
  final Color color;
  final Color foreground;

  static const all = <AccentPreset>[
    AccentPreset('Ink', Color(0xFF1A1A1A), Colors.white),
    AccentPreset('Lime', Color(0xFFC9F45B), Color(0xFF14160D)),
    AccentPreset('Cobalt', Color(0xFF2B59FF), Colors.white),
    AccentPreset('Coral', Color(0xFFF2694B), Colors.white),
    AccentPreset('Violet', Color(0xFF7C5CFF), Colors.white),
    AccentPreset('Mint', Color(0xFF27B786), Colors.white),
  ];

  static AccentPreset byName(String? name) {
    return all.firstWhere((p) => p.name == name, orElse: () => all.first);
  }
}
