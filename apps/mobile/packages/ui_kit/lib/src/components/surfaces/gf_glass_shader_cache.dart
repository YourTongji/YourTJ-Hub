import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../theme/gf_glass_theme_extension.dart';

/// Lazy singleton cache for YourTJ's in-house Impeller Liquid Glass shader
/// (`packages/ui_kit/shaders/gf_liquid_glass.frag`).
///
/// Safe on all backends:
/// - In `flutter test`, Skia, or HarmonyOS where [ui.ImageFilter.isShaderFilterSupported]
///   is false or shader compilation is unavailable, [warmUp] resolves to `null`
///   without throwing, and consumers degrade seamlessly to Tier B / Tier C.
/// - On Impeller (Metal / Vulkan), [warmUp] compiles the program asynchronously
///   once and notifies [readyListenable] so mounted surfaces upgrade smoothly.
abstract final class GfGlassShaderCache {
  /// Package-qualified asset key declared in `ui_kit/pubspec.yaml`.
  static const String assetPath = 'packages/ui_kit/shaders/gf_liquid_glass.frag';

  static ui.FragmentProgram? _program;
  static Future<ui.FragmentProgram?>? _pending;
  static bool _failed = false;
  static bool? _debugSupportedOverride;

  static final ValueNotifier<bool> _readyNotifier = ValueNotifier<bool>(false);

  /// Fires `true` once the shader program is loaded and ready for use.
  static ValueListenable<bool> get readyListenable => _readyNotifier;

  /// The compiled [ui.FragmentProgram], or `null` if not loaded or unsupported.
  static ui.FragmentProgram? get program => _program;

  /// Whether the running backend supports [ui.ImageFilter.shader].
  static bool get isSupported =>
      _debugSupportedOverride ?? ui.ImageFilter.isShaderFilterSupported;

  /// Whether a compiled shader program is available in memory.
  static bool get isReady => _program != null;

  /// Whether Tier A shader filtering can currently be instantiated.
  static bool get canUseShader => isSupported && _program != null;

  /// Triggers a non-blocking lazy preload if not already started.
  static void ensurePreloading() {
    if (_program != null || _pending != null || _failed || !isSupported) {
      return;
    }
    unawaited(warmUp());
  }

  /// Asynchronously loads and caches the Liquid Glass [ui.FragmentProgram].
  ///
  /// Never throws; returns `null` when shader filtering is unsupported or
  /// asset loading fails.
  static Future<ui.FragmentProgram?> warmUp() {
    if (_program != null) {
      return Future<ui.FragmentProgram?>.value(_program);
    }
    if (_failed || !isSupported) {
      return Future<ui.FragmentProgram?>.value(null);
    }
    final Future<ui.FragmentProgram?>? inflight = _pending;
    if (inflight != null) return inflight;

    final Future<ui.FragmentProgram?> load = _loadInternal();
    _pending = load;
    return load;
  }

  static Future<ui.FragmentProgram?> _loadInternal() async {
    try {
      final ui.FragmentProgram compiled = await ui.FragmentProgram.fromAsset(
        assetPath,
      );
      _program = compiled;
      _readyNotifier.value = true;
      return compiled;
    } catch (_) {
      _failed = true;
      _readyNotifier.value = false;
      return null;
    } finally {
      _pending = null;
    }
  }

  /// Creates and configures a [ui.FragmentShader] instance matching
  /// `gf_liquid_glass.frag`'s uniform layout.
  ///
  /// Returns `null` if shader filtering is unsupported or not yet compiled.
  /// The caller owns the returned shader and MUST dispose it when replaced or
  /// unmounted.
  static ui.FragmentShader? createConfiguredShader({
    required double cornerRadiusPx,
    required double bevelWidthPx,
    required double refractionStrength,
    required double dispersionStrength,
    required Color tintColor,
    required double rimTopLeftOpacity,
    required double rimBottomRightOpacity,
    required double innerSheenOpacity,
    required bool isDark,
  }) {
    if (!canUseShader) return null;
    try {
      final ui.FragmentShader shader = _program!.fragmentShader();
      // Indices 0..1 (`u_size`) are populated automatically by Impeller.
      shader
        ..setFloat(2, cornerRadiusPx)
        ..setFloat(3, bevelWidthPx)
        ..setFloat(4, refractionStrength)
        ..setFloat(5, dispersionStrength)
        ..setFloat(6, tintColor.r)
        ..setFloat(7, tintColor.g)
        ..setFloat(8, tintColor.b)
        ..setFloat(9, tintColor.a)
        ..setFloat(10, rimTopLeftOpacity)
        ..setFloat(11, rimBottomRightOpacity)
        ..setFloat(12, innerSheenOpacity)
        ..setFloat(13, isDark ? 1.0 : 0.0);
      return shader;
    } catch (_) {
      return null;
    }
  }

  /// Convenience helper deriving shader parameters from [glassTheme] and
  /// [clarity].
  static ui.FragmentShader? createForTheme({
    required GfGlassThemeExtension glassTheme,
    required GfGlassClarity clarity,
    required Color tintColor,
    required double cornerRadiusDp,
    required double devicePixelRatio,
    double refractionScale = 1.0,
    double? bevelWidthDp,
  }) {
    final double dpr = devicePixelRatio > 0 ? devicePixelRatio : 2.0;
    final double iorDelta = (glassTheme.refractionIor - 1.0).clamp(0.0, 1.0);
    final double refraction =
        iorDelta *
        0.55 *
        glassTheme.refractionMultiplier(clarity) *
        refractionScale;
    final double dispersion =
        glassTheme.chromaticDispersion *
        glassTheme.dispersionMultiplier(clarity) *
        refractionScale;
    return createConfiguredShader(
      cornerRadiusPx: cornerRadiusDp * dpr,
      bevelWidthPx: (bevelWidthDp ?? glassTheme.bevelWidth) * dpr,
      refractionStrength: refraction.clamp(0.0, 1.0),
      dispersionStrength: dispersion.clamp(0.0, 0.2),
      tintColor: tintColor,
      rimTopLeftOpacity: glassTheme.rimTopLeft.a,
      rimBottomRightOpacity: glassTheme.rimBottomRight.a,
      innerSheenOpacity: glassTheme.innerSheen.a,
      isDark: glassTheme.isDark,
    );
  }

  /// Resets singleton state for unit tests.
  @visibleForTesting
  static void resetForTest() {
    _program = null;
    _pending = null;
    _failed = false;
    _debugSupportedOverride = null;
    _readyNotifier.value = false;
  }

  /// Overrides support detection or injects a test program in unit tests.
  @visibleForTesting
  static void debugConfigureForTest({
    bool? supported,
    ui.FragmentProgram? program,
    bool failed = false,
  }) {
    _debugSupportedOverride = supported;
    _program = program;
    _failed = failed;
    _pending = null;
    _readyNotifier.value = program != null;
  }
}
