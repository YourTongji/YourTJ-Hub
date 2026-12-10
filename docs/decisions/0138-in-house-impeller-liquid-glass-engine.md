# In-house Impeller Liquid Glass shader engine and three-tier optical ladder

## Status

Accepted
Class: architecture

## Context and Problem Statement

[0120](0120-glass-compose-action.md) extended `GfNavigationSurface` (`BackdropFilter` blur and
saturation without real refraction) to the root compose action and frosted compose menu while
rejecting `liquid_glass_renderer`. Subsequent implementation drift and full-app Liquid Glass auditing
exposed five architectural problems:

1. Flattening `GfGlassTone.prominent` into a 100% opaque primary fill left the outer
   `ClipRRect + BackdropFilter` running an offscreen blur every 120 Hz scroll frame only to paint
   solid pixels over it, while `GfGlassButton`'s pointer-move `ValueNotifier` kept repainting a
   no-op touch-light layer.
2. Five uncoordinated `BackdropFilter` implementations (`GfNavigationSurface`, `GfFloatingSurface`
   with shadows clipped inside `ClipRRect`, legacy `GfGlassSurface`, `MentionPanel`,
   `UserProfilePreview` and `GfMediaCarousel`) bypassed accessibility checks, nested `canvas.saveLayer`
   inside blur painters, and stacked an 8 px full-page blur behind blurred compose menu capsules.
3. `GfTheme.colorsOf(context)` resolved static `GfColors.forBrightness(...)` rather than a
   `ThemeExtension`, silently bypassing server-delivered `GfRuntimeTheme` color overrides across all
   `Gf*` controls.
4. Near-pure-black OLED dark surfaces (`#070707` / `#101010` in `tokens.json`) cannot separate
   floating glass by Gaussian blur alone without smoked surface lift and crisp Fresnel specular rims.
5. The mobile app must sustain 120 Hz ProMotion (`< 8.33 ms` total frame budget) across iOS 15–27
   ([0109](0109-ios-15-floor-for-duo.md)), iPhone Duo, iPad, Android Vulkan/OpenGLES devices (within
   the `<= 3%` arm64 APK growth gate) and HarmonyOS (Flutter OH), without disturbing the Web
   `tokens.css` ↔ mobile `tokens.json` CI mirror (`check_token_mirror.mjs`).

## Decision Drivers

- Deliver authentic Liquid Glass optics (bevel-only Snell refraction, restrained edge dispersion,
  Schlick Fresnel rims, concentric superellipse geometry and progressive scroll-edge blur) strictly on
  floating chrome (`< 12%` viewport area) while keeping content cards, replies, messages, wiki prose
  and timetable cells 100% opaque.
- Reject third-party shader/UI packages (`liquid_glass_renderer`) and PlatformView glass bridges
  (`UIGlassEffect` via `UiKitView`) to preserve 120 Hz frame synchronization, HarmonyOS compilation,
  single-pipeline maintenance and the `<= 3%` Android arm64 APK size gate.
- Preserve the locked Web/mobile `tokens.css` ↔ `tokens.json` mirror from
  [0112](0112-mobile-component-geometry-and-color-roles.md) while propagating runtime site themes
  (`GfRuntimeTheme`) into all `Gf*` and glass components.
- Bound per-frame backdrop cost, eliminate glass-on-glass stacking, and guarantee deterministic
  hardware, thermal, battery and orthogonal accessibility degradation.

## Considered Options

1. In-house Flutter Impeller GLSL shader (`gf_liquid_glass.frag`) + hoisted `BackdropGroup`
   (`GfGlassGroup`) + unified `GfGlassSurface` / `GfGlassLens` / `GfScrollEdgeBlur` +
   `GfGlassThemeExtension` + 3-tier cross-device optical capability ladder (`Tier A / B / C`).
2. Adopt a third-party refraction package (such as `liquid_glass_renderer` or `oc_liquid_glass`).
3. Bridge native iOS `UIGlassEffect` through `UiKitView` PlatformViews on iOS 26+/27+ while keeping a
   separate Flutter renderer for iOS 15–18, Android and HarmonyOS.
4. Retain the single-layer `BackdropFilter`-only design from [0120](0120-glass-compose-action.md)
   without custom refraction, hoisted capture groups or capability tiers.

## Decision Outcome

Choose option 1. This supersedes [0120](0120-glass-compose-action.md) — replacing its
`BackdropFilter`-only rendering contract, `GfNavigationSurface` prominent tone and blurred compose
page scrim — while explicitly carrying forward its rejection of third-party refraction packages, its
root compose placement, spring press semantics and keyboard accessibility, and the component and
token boundaries established in [0039](0039-native-gf-component-foundation.md) and
[0112](0112-mobile-component-geometry-and-color-roles.md).

- **Two-stage in-house Impeller pipeline (`gf_liquid_glass.frag` + hoisted `BackdropGroup`).**
  - *Stage 1 (Hoisted capture)*: `GfGlassGroup` (`gf_glass_group.dart`, mounted at the app root via
    `AppFoldableGlassScope`) wraps page-level non-overlapping chrome in Flutter's `BackdropGroup`
    with a shared `BackdropKey` so sibling floating docks, side thumb rails, top action buttons and
    floating composers share one offscreen readback and fixed-`sigma` blur + saturation pass per
    frame. Modal and overlay routes mount `GfGlassGroup(isolated: true)` to allocate an independent
    `BackdropKey` and avoid overlapping-group artifacts.
  - *Stage 2 (Tier A analytic refraction)*: `apps/mobile/packages/ui_kit/shaders/gf_liquid_glass.frag`
    (152-line GLSL 460 `#version 460 core` + `#include <flutter/runtime_effect.glsl>`, registered in
    `ui_kit/pubspec.yaml` as `packages/ui_kit/shaders/gf_liquid_glass.frag`, compiled via
    `impellerc --runtime-stage-metal --runtime-stage-vulkan --runtime-stage-gles --sksl --iplr` into
    a `33 KB` multi-stage IPLR bundle with no `--enable-flutter-gpu` flag) evaluates a C2-continuous
    rounded-superellipse SDF for bevel-only Snell refraction (`refractionIor = 1.48`,
    `bevelWidth = 8 dp` / `lensBevelWidth = 10 dp`, zero UV displacement across the central reading
    interior), outer-bevel chromatic dispersion (`0.03` light / `0.035` dark, `0.0` in interior), top
    inner sheen, and Schlick Fresnel + directional top-left specular rim lighting.
  - *Impeller invariants*: (a) `#ifdef IMPELLER_TARGET_OPENGLES` Y-axis UV flip guard; (b) constant
    Gaussian `sigma` (`18/22/12` light, `20/24/14` dark; never animated per frame); (c) automatic
    Zero Glass-on-Glass nesting suppression via `GfGlassSurfaceNestingGuard`, zero `BackdropFilter`
    inside scrolling list/grid items, single-pass morph painting in `GfNavigationMorphSurface`
    (removing double `canvas.saveLayer`), non-blurring modal scrims, and external ambient shadows
    painted outside the clip contour via `GfExternalGlassShadowPainter`; (d) non-blocking startup
    shader preload (`GfGlassShaderCache.ensurePreloading()` in `app.dart`) gated by
    `ImageFilter.isShaderFilterSupported` with silent fallback to Tier B/C when compilation fails or
    the backend is non-Impeller; (e) complete omission of `BackdropFilter` on opaque / Tier C / `off`
    / high-contrast / nested surfaces and removal of dead pointer-move repaints in `GfGlassButton`.
- **Unified optical primitives and OLED rim discipline.** Legacy blur surfaces consolidate into
  `GfGlassSurface` (`GfGlassVariant.regular`, `.clear`, `.tinted`, `.bar`; `GfNavigationSurface` and
  `GfFloatingSurface` now delegate to it), `GfGlassGroup`, `GfGlassLens`, `GfScrollEdgeBlur`
  (`GfScrollEdgeStyle.soft` progressive `ShaderMask` fade for feeds/threads/chats/wiki; `.hard` crisp
  separation for structured timetables and dense grids), `GfGlassPillButton`, `GfGlassIconButton` /
  `GfGlassIconButtonGroup`, `GfGlassSegmentedControl` and `GfGlassSearchPill`. Floating glass covers
  `< 12%` of the viewport; all content surfaces stay 100% opaque. On OLED dark themes (`#070707` /
  `#101010`), surfaces apply smoked elevation (`#18181C` / `#1C1C21` / `#202026`) plus a
  1-physical-pixel `gfPhysicalHairline` Fresnel rim (distinct from the 2-physical-pixel `gfHairline`
  content divider).
- **`GfGlassThemeExtension` and locked `tokens.css` ↔ `tokens.json` mirror.** All mobile optical
  parameters (tints, blur sigmas, saturation matrices, IOR, bevel width, dispersion, rim strokes,
  external shadows and Android `+0.04` balanced opacity lift) live in `GfGlassThemeExtension`
  (`apps/mobile/packages/ui_kit/lib/src/theme/gf_glass_theme_extension.dart`), derived dynamically
  from active `GfColors`, `GfGlassClarity` and `GfOpticalTier`. `tokens.css` and `tokens.json` remain
  untouched so `check_token_mirror.mjs` stays strictly green
  ([0112](0112-mobile-component-geometry-and-color-roles.md)). `GfColors` extends
  `ThemeExtension<GfColors>` and is registered in `gfThemeData(...)` alongside
  `GfGlassThemeExtension` so `GfTheme.colorsOf(context)` honors `GfRuntimeTheme` overrides and
  `GfTheme.glassOf(context)` keeps `tinted` CTAs and active lenses synchronized with site themes.
  Automated `ui_kit` contrast tests validate variant × clarity × theme × runtime accent combinations
  against worst-case backgrounds (`>= 4.5:1` text, `>= 3.0:1` icons).
- **Three-tier cross-device optical capability ladder (`GfOpticalTier`) and orthogonal accessibility.**
  - *Tier A (`GfOpticalTier.tierA`)*: iOS `>= 26` (or unspecified iOS major version) and Android
    `SDK >= 34` (viewport area `<= 900,000 dp²`) when `ImageFilter.isShaderFilterSupported` is true,
    `thermalState == nominal`, `lowPowerMode == false` and `Glass Clarity` is `clear` or `balanced`
    → hoisted `BackdropGroup` + `gf_liquid_glass.frag` bevel refraction + Fresnel rim.
  - *Tier B (`GfOpticalTier.tierB`)*: iOS `< 26` (iOS 15–18), Android `29 <= SDK < 34` or large
    unfolded Android screens (`area > 900,000 dp²` fill-rate guard), `thermalState == fair`, user
    `Glass Clarity = frosted`, or `!shaderSupported` → hoisted `BackdropFilter.grouped` fixed blur +
    saturation + 2D `GfGlassRimPainter` Fresnel rim (no shader refraction or dispersion).
  - *Tier C (`GfOpticalTier.tierC`)*: System `Reduce Transparency`, `Increase Contrast` or
    `MediaQuery.highContrast`, Low Power / Power Save mode, `thermalState` `serious` or `critical`,
    Android `SDK < 29`, HarmonyOS (`ohos`), Web, or user `Glass Clarity = off` → zero
    `BackdropFilter` and zero custom shader; high-contrast opaque/scrim surface with external shadow
    and structural border.
  - Passive zero-polling native bridges (`EventChannel("yourtj/optical_environment")` in iOS
    `SceneDelegate.swift` on iOS 15.0+ and `EventChannel("yourtj/android_foldable_optical")` in
    Android `MainActivity.kt`, plus safe no-op defaults on HarmonyOS/Web/tests) feed
    `opticalEnvironmentProvider` and `FoldableLayoutMetrics`. Accessibility decouples
    `usesOpticalBlur` (`tierC` / `off` / `Reduce Transparency` / `Increase Contrast`) from
    `usesFluidMotion` (`disableAnimations` / `effectiveReduceMotion`), so users reducing motion retain
    static frosted glass unless transparency is also reduced; `Accessible Navigation` raises `clear`
    and `balanced` clarity to `frosted`.
- **Verification boundary.** Real-device 120 Hz frame-time percentiles and multi-device visual
  fidelity remain governed by [0047](0047-mobile-visual-acceptance.md) and
  [0121](0121-visual-change-reconciliation.md).

## Pros and Cons of the Options

### In-house Impeller shader, hoisted BackdropGroup and 3-tier ladder (selected)

- Good: single repository-owned rendering pipeline covering iOS 15–27, iPhone Duo, iPad, Android and
  HarmonyOS with a `33 KB` multi-stage shader bundle, zero third-party UI dependencies and no
  experimental engine flags.
- Good: eliminates redundant offscreen readbacks, dead blurs and glass-on-glass stacking while giving
  deterministic thermal, battery, GPU and accessibility degradation.
- Good: keeps `tokens.css` ↔ `tokens.json` untouched while fixing `GfRuntimeTheme` propagation.
- Bad: the repository owns and tests 152 lines of GLSL shader code, uniform plumbing, OpenGLES UV
  orientation guards and device-tier rules.

### Third-party refraction package (`liquid_glass_renderer` / `oc_liquid_glass`)

- Good: ready-made multi-shape refraction effects out of the box.
- Bad: violates the repository-owned UI foundation ([0039](0039-native-gf-component-foundation.md))
  and [0120](0120-glass-compose-action.md)'s dependency boundary, risks coupling to experimental
  `--enable-flutter-gpu` pipelines incompatible with HarmonyOS, and adds AOT code size against the
  `<= 3%` Android arm64 APK gate.

### Native iOS PlatformView (`UiKitView` + `UIGlassEffect`)

- Good: pixel-exact native Apple rendering on iOS 26+/27+.
- Bad: hybrid composition splits render layers and risks frame-sync jank during 120 Hz scrolling and
  live iPhone Duo fold/unfold resizing, cannot safely wrap frequent overlays, and still forces a
  second Flutter implementation for iOS 15–18, Android and HarmonyOS.

### Retain single-layer `BackdropFilter`-only model

- Good: zero GLSL shader maintenance; keeps the [0120](0120-glass-compose-action.md) baseline small.
- Bad: cannot produce bevel refraction or optical drag-lens distortion, lacks hoisted single-pass
  `BackdropGroup` budgeting on wide unfolded Duo canvases, and leaves fragmented blur pipelines and
  OLED dark-mode edge legibility unresolved.

## Links

- [0120](0120-glass-compose-action.md) — `BackdropFilter`-only glass compose action superseded by this record
- [0039](0039-native-gf-component-foundation.md) — repository-owned Gf component foundation
- [0109](0109-ios-15-floor-for-duo.md) — iOS 15.0 deployment floor
- [0112](0112-mobile-component-geometry-and-color-roles.md) — mobile design-role boundary and token lock
- [0136](0136-unified-liquid-glass-overlay-surfaces.md) — Liquid Glass overlay surfaces consuming this engine
- [0137](0137-five-posture-adaptive-duo-layout.md) — five-posture adaptive layout and side thumb rail
- [0047](0047-mobile-visual-acceptance.md) — native visual acceptance boundary
- [0121](0121-visual-change-reconciliation.md) — per-surface visual change declaration and review
- [In-house Liquid Glass GLSL shader](../../apps/mobile/packages/ui_kit/shaders/gf_liquid_glass.frag)
- [Liquid Glass theme extension](../../apps/mobile/packages/ui_kit/lib/src/theme/gf_glass_theme_extension.dart)
- [Unified glass surface primitive](../../apps/mobile/packages/ui_kit/lib/src/components/surfaces/gf_glass_surface.dart)
- [Hoisted glass backdrop group](../../apps/mobile/packages/ui_kit/lib/src/components/surfaces/gf_glass_group.dart)
- [Shader preload cache](../../apps/mobile/packages/ui_kit/lib/src/components/surfaces/gf_glass_shader_cache.dart)
- [Optical preferences and root scope](../../apps/mobile/packages/forum_app/lib/src/theme/glass_preferences_provider.dart)
- [Token mirror CI gate](../../apps/mobile/packages/ui_kit/tool/check_token_mirror.mjs)
- [Mobile geometry and derived color roles](../../apps/mobile/packages/ui_kit/lib/src/theme/gf_design.dart)
- [Android arm64 APK size baseline](../../scripts/ci/android_apk_size_baseline.json)
- [Mobile design system: mobile component roles](../product/mobile-design-system.md#mobile-component-roles)
- [Mobile performance: startup and rendering](../development/mobile-performance.md#startup-and-rendering)
- [Flutter BackdropGroup API](https://api.flutter.dev/flutter/widgets/BackdropGroup-class.html) —
  hoisted shared backdrop capture; consulted 2026-12-10
- [Flutter fragment shaders guide](https://docs.flutter.dev/ui/design/graphics/fragment-shaders) —
  `FragmentProgram` and Impeller shader compilation; consulted 2026-12-10
- [Flutter ImageFilter.shader API](https://api.flutter.dev/flutter/dart-ui/ImageFilter/ImageFilter.shader.html) —
  backdrop shader filtering and runtime capability probe; consulted 2026-12-10
- [Apple HIG: Materials](https://developer.apple.com/design/human-interface-guidelines/materials) —
  Liquid Glass visual hierarchy and contrast guidance; consulted 2026-12-10
- [WCAG 2.1 Contrast (Minimum)](https://www.w3.org/WAI/WCAG21/Understanding/contrast-minimum.html) —
  4.5:1 text and 3.0:1 graphical contrast floors
