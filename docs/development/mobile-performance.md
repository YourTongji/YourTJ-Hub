# Mobile performance

> Doc type: reference
>
> Status: Active
>
> Owner: Mobile maintainers
>
> Last verified: 2026-12-11

## Startup and rendering

`Current`: native launch markers and Flutter timeline events distinguish the first rasterized frame,
home skeleton, parsed home data, first content and first image. Android reports fully drawn when
useful home content is submitted. These are measurement hooks, not measured startup guarantees.

`Current`: session tokens use serialized secure-storage mutations and an in-memory read cache.
Home can show an account/site/sort-scoped cached first page while refreshing from the server.
The shared offline-cache clear operation removes those pages. Topic details publish network content
before awaiting optional cache persistence. Search and course results use lazy scrolling lists.

`Current`: foreground conversation polling preserves the initial history request and avoids
overlapping loads. Hiding a conversation cancels its request; returning resumes polling.

`Current`: feed media accepts intrinsic dimensions and server variants, selects a suitable source
and bounds decoded image sizes. Gallery and small-image decoding preserve the source aspect ratio.
Legacy URLs retain a fallback layout. The derivative storage and cleanup contract belongs to
[object storage](../operations/object-storage.md).

`Current`: Liquid Glass chrome runs on an in-house Impeller shader pipeline
([0138](../decisions/0138-in-house-impeller-liquid-glass-engine.md)) without third-party glass
packages or PlatformView bridges:
- **Shader compilation and non-blocking preload**: `apps/mobile/packages/ui_kit/shaders/gf_liquid_glass.frag`
  (152-line GLSL 460 bevel-only Snell refraction, outer-bevel dispersion and Fresnel rim shader with
  `#ifdef IMPELLER_TARGET_OPENGLES` Y-flip guard) is registered in `ui_kit/pubspec.yaml`
  (`packages/ui_kit/shaders/gf_liquid_glass.frag`, no `--enable-flutter-gpu` flag) and compiles cleanly
  via `impellerc --runtime-stage-metal --runtime-stage-vulkan --runtime-stage-gles --sksl --iplr`
  (`33 KB` multi-stage IPLR bundle). `app.dart` initiates non-blocking preload via
  `GfGlassShaderCache.ensurePreloading()`; surfaces render seamlessly on Tier B/C until `readyListenable`
  fires, and fall back silently when `ImageFilter.isShaderFilterSupported` is false (Skia, tests,
  HarmonyOS).
- **Hoisted `BackdropGroup`, fixed sigma and Zero Glass-on-Glass**: `AppFoldableGlassScope` wraps root
  floating chrome in a single hoisted `GfGlassGroup` (`BackdropGroup` + shared `BackdropKey`) so
  sibling bars, thumb rails and composers share one backdrop capture per frame; modal overlays mount
  `GfGlassGroup(isolated: true)` with non-blurring scrims (`12%` light / `38%` dark). Blur sigmas
  (`18/22/12` light, `20/24/14` dark) remain strictly constant (never animated per frame),
  `GfGlassSurfaceNestingGuard` suppresses nested `BackdropFilter`s, scrolling list/grid items never
  mount `BackdropFilter`, `GfNavigationMorphSurface` avoids double `canvas.saveLayer`, dead pointer-move
  repaints are removed from `GfGlassButton`, and `GfExternalGlassShadowPainter` paints ambient shadows
  outside clip contours.
- **Automatic thermal, power, OS and accessibility degradation (`Tier A / B / C`)**:
  `FoldableLayoutMetrics` clamps to `Tier B` (grouped blur + 2D rim, zero shader) on iOS `< 26`,
  Android `SDK < 34`, unfolded Android viewports `> 900,000 dp²`, `thermalState == fair` or user
  `Glass Clarity = frosted`; and automatically downgrades to `Tier C` (zero `BackdropFilter`, zero
  shader) on Low Power / Power Save mode, `thermalState` `serious`/`critical`, `Reduce Transparency`,
  `Increase Contrast`, `highContrast`, Android `SDK < 29`, HarmonyOS (`ohos`), Web or `Glass Clarity = off`.
- **Zero-Gradle-dependency Android APK budget preservation**: Android foldable hinge detection consumes
  Flutter's built-in `MediaQuery.displayFeaturesOf(context)` and `MainActivity.kt` reads `PowerManager`
  and `Settings.Global` directly with zero added Gradle or pub dependencies, keeping the arm64 release
  APK within the `<= 3%` ceiling against `android_apk_size_baseline.json`.

## Measurement boundaries

`Current`: the native mobile CI workflow retains an Android arm64 release size report with commit,
Flutter version, build mode and APK size. Its build-only signing key and OEM configuration are not distribution
credentials. It runs for native/dependency changes or manual dispatch, not every Dart change;
see the [CI mapping](testing.md#ci-mapping). Compare reports with matching toolchain, ABI and build
configuration.

`Current`: native Android CI rejects APK growth above 3% of the checked-in
[`android_apk_size_baseline.json`](../../scripts/ci/android_apk_size_baseline.json).
The ceiling is inclusive and measured in whole bytes. The report is uploaded before the gate runs,
so a size regression retains its analysis. This is a fixed baseline, not an automatically advancing
comparison with the previous build. Ordinary builds never rewrite it.

The baseline records the measured source commit, CI run, artifact ID and archive SHA-256.
Flutter version, ABI and build mode must match. The recorded Android build-configuration hash
covers the Gradle wrapper, settings, root/app build scripts and Gradle properties; changes fail
closed rather than compare silently across build settings. This conservative whole-file hash also
detects native dependency versions and comment-only changes in those files; Dart dependency changes
alone remain subject to the size comparison. The initial hash was reconstructed
from its recorded source commit because that older artifact did not contain the hash.
For a toolchain/configuration change or an accepted size increase, inspect the uploaded report and
submit a reviewed baseline update with the new measurement and provenance. Do not raise the limit
or copy a failing size into the baseline merely to make CI green. Build-only signing and OEM inputs
must remain comparable; changing that workflow setup also requires reviewing the baseline.

`Current`: the arm64 baseline includes the Markdown math renderer (`flutter_math_fork`). Its directly
attributable additions are the bundled KaTeX fonts (about 370 KB) and the package's own compiled code
(about 466 KB). The total increase is larger — about 1.11 MB in `libapp.so` and about 1.48 MB in the
APK — so those two items do not explain all of it; the remainder is other AOT and packaging growth that
is not attributed to a single package.

`Partial`: this budget covers builds selected by the native CI policy, not every Dart/asset-only PR.
Budget checker, test and baseline changes select an Android build. It is not a production APK,
store-download or installed-size budget; distribution signing and configuration can change size.

`Partial`: reproducible physical-device cold/warm startup distributions, 120 Hz ProMotion frame-time
percentiles (including Liquid Glass Tier A/B/C raster deltas on iPhone Duo, slab iPhones, Android
foldables and HarmonyOS), and production-equivalent size budgets have not been established. Simulator
debug timings and a passing compile do not establish production performance. Capture profile/release
timelines on target devices before assigning latency or frame-rate guarantees.

Run the relevant package tests and analyzer using the [testing guide](testing.md). Visual acceptance uses a simulator
or device; automated regression tests cover behavior and layout without screenshot baselines.
