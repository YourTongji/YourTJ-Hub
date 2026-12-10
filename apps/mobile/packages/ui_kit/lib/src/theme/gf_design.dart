import 'package:flutter/material.dart';
import 'dart:math' as math;

import 'gf_colors.dart';

/// Mobile component geometry and derived colour roles.
///
/// The colour tokens in `tokens.json` stay a 1:1 mirror of the Web palette.
/// This file owns the mobile-only layer built on top of them: one spacing
/// grid, one radius scale, one set of control heights, text emphasis levels,
/// surface roles and elevations. Components read these instead of literal
/// numbers so that every surface, field and row shares the same rhythm.

/// 4pt spacing grid. Page gutters use [gutter]; groups are separated by
/// [section].
abstract final class GfSpace {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  /// Horizontal page inset and inset-group margin.
  static const double gutter = 16;

  /// Vertical gap between grouped sections.
  static const double section = 24;
}

/// Radius scale. Nested shapes stay concentric: an inner radius equals the
/// outer radius minus the padding between them.
///
/// - [xs] static tags and metadata labels
/// - [sm] icon tiles, tooltips, small thumbnails
/// - [md] form fields, menu items, images inside cards, callouts
/// - [lg] cards, inset groups, menus, toasts, message bubbles
/// - [xl] dialogs and bottom sheets
/// - [full] buttons, chips, search, segmented controls, avatars
abstract final class GfRadius {
  static const double xs = 6;
  static const double sm = 10;
  static const double md = 14;
  static const double lg = 20;
  static const double xl = 28;
  static const double full = 999;

  /// Concentric inner radius: `max(minRadius, outerRadius - inset)`.
  static double concentric(
    double outerRadius,
    double inset, {
    double minRadius = 8.0,
  }) => outerRadius.isFinite
      ? math.max(minRadius, outerRadius - inset)
      : outerRadius;
}

/// Painted control heights. Touch targets stay at least [touch] regardless
/// of the painted height.
abstract final class GfControl {
  static const double compact = 32;
  static const double regular = 40;
  static const double large = 48;

  /// Text fields and the full-width actions aligned with them.
  static const double field = 52;

  /// Minimum interactive target.
  static const double touch = 44;

  /// Single-line list row.
  static const double row = 52;
}

/// Glyph sizes on the shared 24px ReIcon grid.
abstract final class GfIconSize {
  static const double sm = 16;
  static const double md = 20;
  static const double lg = 24;
}

/// Shadow levels. Dark surfaces rely on their lighter fill and a hairline;
/// callers use [GfColorRoles.elevation] to pick the right treatment.
abstract final class GfElevation {
  static const Color _ink = Color(0xFF0F172A);

  /// Resting raised surface: segmented thumbs, emphasized cards.
  static final List<BoxShadow> low = <BoxShadow>[
    BoxShadow(
      color: _ink.withValues(alpha: 0.04),
      offset: const Offset(0, 1),
      blurRadius: 6,
    ),
  ];

  /// Floating UI: menus, toasts, floating bars and actions.
  static final List<BoxShadow> mid = <BoxShadow>[
    BoxShadow(
      color: _ink.withValues(alpha: 0.08),
      offset: const Offset(0, 8),
      blurRadius: 20,
      spreadRadius: -4,
    ),
    BoxShadow(
      color: _ink.withValues(alpha: 0.04),
      offset: const Offset(0, 2),
      blurRadius: 4,
    ),
  ];

  /// Modal surfaces above a scrim.
  static final List<BoxShadow> high = <BoxShadow>[
    BoxShadow(
      color: _ink.withValues(alpha: 0.14),
      offset: const Offset(0, 16),
      blurRadius: 36,
      spreadRadius: -8,
    ),
  ];
}

/// Semantic tone for badges, callouts, icon tiles and toasts.
enum GfTone { neutral, primary, info, success, warning, error }

/// Colour roles derived from the mirrored palette.
///
/// Text uses exactly four emphasis levels, fills are translucent so they read
/// the same on plain and grouped surfaces, and tones expose a soft background
/// plus a foreground that keeps text contrast on it.
extension GfColorRoles on GfColors {
  bool get isDark => base100.computeLuminance() < 0.5;

  // Text emphasis.
  Color get textPrimary => baseContent;
  Color get textSecondary => iconMuted;
  Color get textPlaceholder => iconMuted.withValues(alpha: isDark ? 0.7 : 0.78);
  Color get textDisabled => baseContent.withValues(alpha: 0.32);

  // Surfaces.
  /// Default page canvas (feeds, detail pages, chats).
  Color get canvas => base100;

  /// Canvas behind inset groups (settings, forms, profile editing).
  Color get canvasGrouped => isDark ? base200 : const Color(0xFFF4F5F7);

  /// Card and inset-group surface on [canvasGrouped].
  Color get surfaceGrouped => isDark ? const Color(0xFF18181B) : base100;

  /// Raised surface for menus, sheets, dialogs and toasts.
  Color get surfaceRaised => isDark ? const Color(0xFF1E1E22) : base100;

  /// Borderless tonal surface for banners, shortcuts, cards, quotes and search
  /// discovery tiles on [canvas].
  Color get surfaceTonal =>
      isDark ? const Color(0xFF1A1A1E) : const Color(0xFFF5F6F8);

  /// Pressed tonal state, active neutral chips, and secondary pill tracks.
  Color get surfaceTonalStrong =>
      isDark ? const Color(0xFF242429) : const Color(0xFFECEDF1);

  /// Subtle section divider band between major regions (e.g. topic body and
  /// replies).
  Color get surfaceBand =>
      isDark ? const Color(0xFF0A0A0C) : const Color(0xFFF3F4F6);

  /// Quiet fill for fields, chips, tracks, incoming bubbles and secondary
  /// buttons. Translucent so it adapts to the surface beneath.
  Color get fill => baseContent.withValues(alpha: isDark ? 0.07 : 0.045);

  /// Pressed or emphasized fill.
  Color get fillStrong => baseContent.withValues(alpha: isDark ? 0.13 : 0.085);

  /// Whisper-thin hairline separators.
  Color get separator => isDark
      ? Colors.white.withValues(alpha: 0.09)
      : baseContent.withValues(alpha: 0.07);

  /// Subtle hairline ring around rounded feed media so light screenshots keep
  /// clean edges on white canvases.
  Color get mediaBorder => isDark
      ? Colors.white.withValues(alpha: 0.08)
      : baseContent.withValues(alpha: 0.06);

  /// Visible outline for outline buttons and selected cards.
  Color get outline => baseContent.withValues(alpha: isDark ? 0.16 : 0.11);

  /// Selected chip and soft primary backgrounds.
  Color get primarySoft => primary.withValues(alpha: isDark ? 0.18 : 0.09);

  /// Press overlay for content-coloured controls.
  Color get pressed => baseContent.withValues(alpha: isDark ? 0.1 : 0.06);

  /// Modal barrier.
  Color get scrim => Colors.black.withValues(alpha: isDark ? 0.6 : 0.36);

  /// Tone base colour.
  Color tone(GfTone tone) => switch (tone) {
    GfTone.neutral => iconMuted,
    GfTone.primary => primary,
    GfTone.info => info,
    GfTone.success => success,
    GfTone.warning => warning,
    GfTone.error => error,
  };

  /// Soft background for a tone.
  Color toneSoft(GfTone value) => value == GfTone.neutral
      ? fill
      : tone(value).withValues(alpha: isDark ? 0.18 : 0.09);

  /// Small status labels keep 4.5:1 contrast on the neutral surfaces that
  /// host them. Derive the foreground without altering shared palette tokens.
  Color toneOnSoft(GfTone value) {
    final base = tone(value);
    final surfaces = [base100, base200, base300, surfaceRaised, surfaceTonal];
    for (var step = 0; step <= 20; step++) {
      final foreground = Color.lerp(base, baseContent, step / 20)!;
      final readable = surfaces.every((surface) {
        final background = Color.alphaBlend(toneSoft(value), surface);
        final a = foreground.computeLuminance(),
            b = background.computeLuminance();
        return (math.max(a, b) + .05) / (math.min(a, b) + .05) >= 4.55;
      });
      if (readable) return foreground;
    }
    return baseContent;
  }

  /// Shadow for a raised surface; dark mode keeps surfaces flat.
  List<BoxShadow> elevation(List<BoxShadow> level) =>
      isDark ? const <BoxShadow>[] : level;
}

/// Hairline thickness: two device pixels, so separators stay crisp on every
/// density without reading as heavy rules.
double gfHairline(BuildContext context) {
  final double ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2;
  return (2 / ratio).clamp(0.5, 1.0);
}

/// Strictly one physical device pixel (`1.0 / devicePixelRatio`), reserved for
/// Liquid Glass Fresnel specular rim strokes (distinct from [gfHairline]).
double gfPhysicalHairline(BuildContext context) {
  final double ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
  if (ratio <= 0) return 0.5;
  return 1.0 / ratio;
}
