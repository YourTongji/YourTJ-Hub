import 'package:flutter/material.dart';

/// Design-token color palette, mirrored 1:1 from
/// `apps/gooseforum/resource/src/styles/tokens.css` (oklch converted to sRGB
/// hex, fixed in `tokens.json`).
@immutable
class GfColors extends ThemeExtension<GfColors> {
  const GfColors({
    required this.base100,
    required this.base200,
    required this.base300,
    required this.baseContent,
    required this.iconMuted,
    required this.line,
    required this.primary,
    required this.primaryContent,
    required this.secondary,
    required this.secondaryContent,
    required this.accent,
    required this.accentContent,
    required this.neutral,
    required this.neutralContent,
    required this.info,
    required this.infoContent,
    required this.success,
    required this.successContent,
    required this.warning,
    required this.warningContent,
    required this.error,
    required this.errorContent,
  });

  /// Surface base. `--gf-color-base-100`.
  final Color base100;

  /// Slightly raised surface / hover fill. `--gf-color-base-200`.
  final Color base200;

  /// Chip / pressed fill. `--gf-color-base-300`.
  final Color base300;

  /// Primary text on base surfaces. `--gf-color-base-content`.
  final Color baseContent;

  /// Muted icons. `--gf-color-icon-muted`.
  final Color iconMuted;

  /// Hairline borders / dividers. `--gf-color-line`.
  final Color line;

  /// Brand / interactive emphasis. `--gf-color-primary`.
  final Color primary;

  /// Text / icons on primary fills. `--gf-color-primary-content`.
  final Color primaryContent;

  /// Static outgoing-message surface, separate from the editable site palette.
  /// `--gf-color-message-outgoing`, shared by light and dark themes.
  Color get messageOutgoing => const Color(0xFF2563EB);

  /// Text and icons on outgoing-message surfaces (including links and cards).
  /// `--gf-color-message-outgoing-content`.
  Color get messageOutgoingContent => const Color(0xFFFFFFFF);

  /// Secondary surface (tabs, subtle fills). `--gf-color-secondary`.
  final Color secondary;

  /// Text on secondary fills. `--gf-color-secondary-content`.
  final Color secondaryContent;

  /// Accent highlight. `--gf-color-accent`.
  final Color accent;

  /// Text / icons on accent fills. `--gf-color-accent-content`.
  final Color accentContent;

  /// Inverted / active tab fill. `--gf-color-neutral`.
  final Color neutral;

  /// Text on neutral fills. `--gf-color-neutral-content`.
  final Color neutralContent;

  /// Informational status. `--gf-color-info`.
  final Color info;

  /// Text on info fills. `--gf-color-info-content`.
  final Color infoContent;

  /// Success status. `--gf-color-success`.
  final Color success;

  /// Text on success fills. `--gf-color-success-content`.
  final Color successContent;

  /// Warning status. `--gf-color-warning`.
  final Color warning;

  /// Text on warning fills. `--gf-color-warning-content`.
  final Color warningContent;

  /// Error / destructive status. `--gf-color-error`.
  final Color error;

  /// Text on error fills. `--gf-color-error-content`.
  final Color errorContent;

  /// All 22 editable site-theme color tokens keyed by their `tokens.css` names (without the
  /// `color-` prefix). Used by tests to keep `GfColors` in sync with
  /// `tokens.json`.
  Map<String, Color> get asMap => {
        'base-100': base100,
        'base-200': base200,
        'base-300': base300,
        'base-content': baseContent,
        'icon-muted': iconMuted,
        'line': line,
        'primary': primary,
        'primary-content': primaryContent,
        'secondary': secondary,
        'secondary-content': secondaryContent,
        'accent': accent,
        'accent-content': accentContent,
        'neutral': neutral,
        'neutral-content': neutralContent,
        'info': info,
        'info-content': infoContent,
        'success': success,
        'success-content': successContent,
        'warning': warning,
        'warning-content': warningContent,
        'error': error,
        'error-content': errorContent,
      };

  /// Light palette (`:root` in `tokens.css`).
  static const GfColors light = GfColors(
    base100: Color(0xFFFFFFFF),
    base200: Color(0xFFF8FAFC),
    base300: Color(0xFFF3F4F6),
    baseContent: Color(0xFF020618),
    iconMuted: Color(0xFF62748E),
    line: Color(0xFFE2E8F0),
    primary: Color(0xFF2563EB),
    primaryContent: Color(0xFFF8FAFC),
    secondary: Color(0xFFF1F5F9),
    secondaryContent: Color(0xFF0F172B),
    accent: Color(0xFF00BC7D),
    accentContent: Color(0xFF03130C),
    neutral: Color(0xFF0F172B),
    neutralContent: Color(0xFFF8FAFC),
    info: Color(0xFF3B82F6),
    infoContent: Color(0xFFEFF6FF),
    success: Color(0xFF00A63E),
    successContent: Color(0xFFF0FDF4),
    warning: Color(0xFFFE9A00),
    warningContent: Color(0xFFFFFBEB),
    error: Color(0xFFE7000B),
    errorContent: Color(0xFFFEF2F2),
  );

  /// Dark palette (`[data-theme="gf-dark"]` in `tokens.css`).
  static const GfColors dark = GfColors(
    base100: Color(0xFF101010),
    base200: Color(0xFF070707),
    base300: Color(0xFF1F1F1F),
    baseContent: Color(0xFFE6E6E6),
    iconMuted: Color(0xFFA8A8A8),
    line: Color(0xFF303030),
    primary: Color(0xFF439BF7),
    primaryContent: Color(0xFF070707),
    secondary: Color(0xFF1F1F1F),
    secondaryContent: Color(0xFFE6E6E6),
    accent: Color(0xFF00C950),
    accentContent: Color(0xFF070707),
    neutral: Color(0xFFE6E6E6),
    neutralContent: Color(0xFF070707),
    info: Color(0xFF58B1EB),
    infoContent: Color(0xFF070707),
    success: Color(0xFF00D593),
    successContent: Color(0xFF070707),
    warning: Color(0xFFFFB900),
    warningContent: Color(0xFF070707),
    error: Color(0xFFFF637E),
    errorContent: Color(0xFF070707),
  );

  /// Picks the palette for a [Brightness].
  static GfColors forBrightness(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  @override
  GfColors copyWith({
    Color? base100,
    Color? base200,
    Color? base300,
    Color? baseContent,
    Color? iconMuted,
    Color? line,
    Color? primary,
    Color? primaryContent,
    Color? secondary,
    Color? secondaryContent,
    Color? accent,
    Color? accentContent,
    Color? neutral,
    Color? neutralContent,
    Color? info,
    Color? infoContent,
    Color? success,
    Color? successContent,
    Color? warning,
    Color? warningContent,
    Color? error,
    Color? errorContent,
  }) {
    return GfColors(
      base100: base100 ?? this.base100,
      base200: base200 ?? this.base200,
      base300: base300 ?? this.base300,
      baseContent: baseContent ?? this.baseContent,
      iconMuted: iconMuted ?? this.iconMuted,
      line: line ?? this.line,
      primary: primary ?? this.primary,
      primaryContent: primaryContent ?? this.primaryContent,
      secondary: secondary ?? this.secondary,
      secondaryContent: secondaryContent ?? this.secondaryContent,
      accent: accent ?? this.accent,
      accentContent: accentContent ?? this.accentContent,
      neutral: neutral ?? this.neutral,
      neutralContent: neutralContent ?? this.neutralContent,
      info: info ?? this.info,
      infoContent: infoContent ?? this.infoContent,
      success: success ?? this.success,
      successContent: successContent ?? this.successContent,
      warning: warning ?? this.warning,
      warningContent: warningContent ?? this.warningContent,
      error: error ?? this.error,
      errorContent: errorContent ?? this.errorContent,
    );
  }

  @override
  GfColors lerp(ThemeExtension<GfColors>? other, double t) {
    if (other is! GfColors) return this;
    return GfColors(
      base100: Color.lerp(base100, other.base100, t)!,
      base200: Color.lerp(base200, other.base200, t)!,
      base300: Color.lerp(base300, other.base300, t)!,
      baseContent: Color.lerp(baseContent, other.baseContent, t)!,
      iconMuted: Color.lerp(iconMuted, other.iconMuted, t)!,
      line: Color.lerp(line, other.line, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryContent: Color.lerp(primaryContent, other.primaryContent, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      secondaryContent: Color.lerp(secondaryContent, other.secondaryContent, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentContent: Color.lerp(accentContent, other.accentContent, t)!,
      neutral: Color.lerp(neutral, other.neutral, t)!,
      neutralContent: Color.lerp(neutralContent, other.neutralContent, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoContent: Color.lerp(infoContent, other.infoContent, t)!,
      success: Color.lerp(success, other.success, t)!,
      successContent: Color.lerp(successContent, other.successContent, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningContent: Color.lerp(warningContent, other.warningContent, t)!,
      error: Color.lerp(error, other.error, t)!,
      errorContent: Color.lerp(errorContent, other.errorContent, t)!,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is GfColors &&
            other.base100 == base100 &&
            other.base200 == base200 &&
            other.base300 == base300 &&
            other.baseContent == baseContent &&
            other.iconMuted == iconMuted &&
            other.line == line &&
            other.primary == primary &&
            other.primaryContent == primaryContent &&
            other.secondary == secondary &&
            other.secondaryContent == secondaryContent &&
            other.accent == accent &&
            other.accentContent == accentContent &&
            other.neutral == neutral &&
            other.neutralContent == neutralContent &&
            other.info == info &&
            other.infoContent == infoContent &&
            other.success == success &&
            other.successContent == successContent &&
            other.warning == warning &&
            other.warningContent == warningContent &&
            other.error == error &&
            other.errorContent == errorContent;
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
    base100,
    base200,
    base300,
    baseContent,
    iconMuted,
    line,
    primary,
    primaryContent,
    secondary,
    secondaryContent,
    accent,
    accentContent,
    neutral,
    neutralContent,
    info,
    infoContent,
    success,
    successContent,
    warning,
    warningContent,
    error,
    errorContent,
  ]);
}
