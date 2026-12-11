# Five-posture adaptive layout system and asymmetric Duo split

## Status

Accepted
Class: architecture

## Context and Problem Statement

[0037](0037-adaptive-mobile-reading-window.md), [0095](0095-adaptive-ios-interaction-surfaces.md),
[0110](0110-single-column-home-reading.md) and [0111](0111-topic-content-and-comments-panes.md)
established bounded reading windows, an early iPhone Duo side-pocket prototype, single-column Home
reading, and dual-pane topic view, while [0109](0109-ios-15-floor-for-duo.md) raised the iOS
deployment floor to 15.0 for Xcode 27.1+ Duo SDK builds.

Auditing `apps/mobile` against the iPhone Duo hardware geometry (`466×678 pt` 5.4" cover display,
`951×669 pt` 7.6" unfolded inner landscape, `669×951 pt` unfolded inner portrait) and Android
foldables exposed four structural gaps:

1. Twelve inconsistent breakpoint formulas (`600 / 720 / 760 / 800 / 840 / 900 / 1100 / 1120`) were
   scattered across pages, with several pages reading full-screen `MediaQuery.sizeOf` instead of
   `LayoutBuilder` constraints and breaking inside 50/50 Split View.
2. Universal single-column Home reading ([0110](0110-single-column-home-reading.md)) nested a
   `720 px` column inside `ReadingWindow(1120)`, creating double gutters/borders and leaving the
   unfolded `951×669 pt` landscape canvas largely empty, while high-density workflows (`SchedulePage`,
   `NotificationsPage`, `ProfilePage`, `CategoryPage`) remained single-pane.
3. The iOS native bridge in `SceneDelegate.swift` reported `.occlusion` and `statusBarFrame` but
   omitted `.division` (half-folded hinge bounds), `UITraitCollection.verticalBarEdge` (left/right
   edge mirroring in 50/50 Split View) and trait size classes, while Android foldable
   `MediaQuery.displayFeatures` were not unified into the layout layer. Only the root shell and
   `TopicPage` used the Duo side pocket, and its rail degraded to plain `TextButton`s without
   draggable optical lens gestures.
4. `Info.plist` keeps `UIApplicationSupportsMultipleScenes = false`; flipping it without engine and
   storage isolation would expose global navigator keys, session overlays, foreground SSE streams and
   encrypted `user_work.sqlite` writes to concurrent multi-engine corruption.

## Decision Drivers

- Converge scattered width breakpoints into one container-constrained (`LayoutBuilder`) posture
  taxonomy across iPhone Duo, slab iPhones, iPads, Android foldables/phones and HarmonyOS without
  device-name checks or `userInterfaceIdiom == .pad` gating.
- Use unfolded `951×669 pt` horizontal space for genuine master-detail hierarchy while keeping the
  split divider off the 50% physical hinge centerline and preserving `>= 280–320 pt` of visible
  reading height above full-width landscape floating keyboards.
- Maintain zero-reset continuity (active route, selected detail, scroll position, unsent drafts,
  attachments and anonymous persona) across fold, unfold, rotation and 50/50 Split View transitions.
- Protect single-engine state ownership and encrypted SQLite integrity until multi-scene isolation is
  independently verified.

## Considered Options

1. Canonical 5-posture `GfWindowClass` / `FoldableLayoutMetrics` system, asymmetric 3-zone
   master-detail split (`35.5% / 55% / 9.5%`) with a right-edge vertical thumb rail
   (`GfSideThumbRail`), unified native hinge/edge signals, and deferred multi-scene
   (`UIApplicationSupportsMultipleScenes = false`).
2. Retain universal single-column Home reading ([0110](0110-single-column-home-reading.md)) and only
   fix the double-gutter bug and scattered width breakpoints.
3. Adopt a symmetric `50% / 50%` split with a persistent bottom navigation bar on unfolded landscape
   screens and enable `UIApplicationSupportsMultipleScenes = true` immediately.

## Decision Outcome

Choose option 1. This supersedes [0110](0110-single-column-home-reading.md) and refines the adaptive
window foundations in [0037](0037-adaptive-mobile-reading-window.md) and
[0095](0095-adaptive-ios-interaction-surfaces.md). [0109](0109-ios-15-floor-for-duo.md) (iOS 15.0
deployment floor) and [0111](0111-topic-content-and-comments-panes.md) (topic post/comments
dual-pane scroll mapping at `>= 840` scaled width, now upgraded onto unified glass surfaces) continue
to apply.

- **Canonical 5-posture window taxonomy (`GfWindowClass`).** `FoldableLayoutMetrics`
  (`foldable_layout_metrics.dart`, distributed via `FoldableLayoutScope` inside
  `AppFoldableGlassScope`) classifies every container strictly from container constraints, clamped
  text scale `textScale.clamp(1.0, 1.4)`, safe areas and native geometry signals (pages never inspect
  full-screen `MediaQuery.sizeOf` or device model strings for split decisions):
  1. `compactSlab` (`width < 430`, or `width < 580 && height >= 760`): single-column stack with
     `56 dp` floating bottom glass dock (`GfFloatingTabDock`) and progressive scroll-edge blur.
  2. `duoCover` (`430 <= width < 580 && height < 760`, covering the `466×678 pt` Duo cover display
     and `~470×669 pt` 50/50 Split View halves): single-column compact layout with auto-compact
     `52 dp` `GfFloatingTabDock` (or mini edge rail when an iOS 27.1 side pocket is active,
     mirroring to the leading edge in left split halves).
  3. `duoInnerPortrait` (`580 <= width < 820`, e.g. `669×951 pt`): bottom floating glass dock
     leveraging the tall portrait viewport, bounded single-column reading (`<= 720 dp`) and dynamic
     top-right clearance (`radialHudTopRightInset`, falling back to `150 dp` on Duo phone portrait)
     for the horizontal radial status HUD.
  4. `duoInnerLandscape` (`820 <= width < 1100`, or `width >= 1100 && textScale > 1.4`, e.g.
     `951×669 pt` Duo inner landscape and unfolded Android foldables): asymmetric 3-zone split
     (`GfAdaptiveSplitView`) paired with `GfSideThumbRail` (`88 dp` corridor width).
  5. `largeTablet` (`width >= 1100 && textScale <= 1.4`): persistent `220 dp` left extended glass
     sidebar (`ReadingNavigationRail`) paired with wide multi-pane workspaces (bounded prose,
     full-width grids and timetables).
- **Asymmetric 3-zone master-detail split (`GfAdaptiveSplitView`, `GfSplitPreset`).** In
  `duoInnerLandscape` (and `largeTablet` without a floating side corridor), `GfAdaptiveSplitView`
  splits workspaces with subtle `base100` vs `canvasGrouped` luminance separation and a
  1-physical-pixel `gfPhysicalHairline` divider, avoiding the 50% physical hinge centerline via
  `GfSplitGeometry.resolve` (nudging the seam clear of any active vertical `hingeRect` with `12 dp`
  clearance or inserting a hinge gap):
  - `GfSplitPreset.forum` and `GfSplitPreset.chat`: `35.5% / 55.0% / 9.5%` (Home and Category feeds
    with embedded live `TopicPage` detail, Messages directory + chat, Notifications list + live
    preview; Courses catalog/detail, Profile, Settings at `33%` override, Decorations at `38%`
    override).
  - `GfSplitPreset.schedule`: `56.0% / 34.5% / 9.5%` (7-day `ScheduleTimeGrid` with sticky
    `GfScrollEdgeStyle.hard` weekday header + candidate/conflict inspector).
  - `GfSplitPreset.wiki`: `28.0% / 62.5% / 9.5%` (collapsible namespace/TOC sidebar + `680 pt` prose
    reader; Campus hub uses `masterFractionOverride: 0.24`).
  - `GfSplitPreset.search`: `32.0% / 58.5% / 9.5%` (filters + ranked results alongside live preview).
  - `GfSplitPreset.publish`: `46.0% / 44.5% / 9.5%` (editor + full-height live Markdown preview with
    the legacy `520 dp` cap removed and a Duo focus-mode toggle).
  - Unlike [0095](0095-adaptive-ios-interaction-surfaces.md)'s competing second Hot topic list
    rejected by [0110](0110-single-column-home-reading.md), Home pairs the single active feed with
    the selected topic (no duplicate Hot list or width-triggered extra fetch) and falls back cleanly
    to a single centered `720 dp` column without double borders on compact, portrait and enlarged-text
    (`> 1.4×`) windows. `ReadingPageWindowScope.isBoundedOf` checks `GfAdaptiveSplitPaneScope.isInside`
    and `ReadingPageWindow` omits vertical borders when no gutter exists.
- **Right-edge vertical thumb rail (`GfSideThumbRail`) and keyboard survival.** `GfSideThumbRail`
  (`gf_side_thumb_rail.dart`) replaces the plain `TextButton` side-pocket rail with a `56 dp`
  floating Liquid Glass vertical capsule anchored in the lower thumb arc (`>= 48×48 dp` hit targets,
  `12 dp` outer edge buffer against system edge-swipe conflicts), featuring vertical `GfGlassLens`
  drag-scrubbing, haptic ticks, optional top action/compose orbs and side-anchored long-press menus
  (`GfDockMenuPlacement.beside`). Secondary pages reuse the corridor via `railSlot` /
  `TopicSideActions` / `ScheduleSideActions`. `FoldableLayoutMetrics.railEdge` resolves
  `railEdgeOverrideProvider` (`auto` / `trailing` / `leading` in Settings › Appearance) over native
  `verticalBarEdge` (mirroring automatically to `leading` in the left half of iOS 27.1 50/50 Split
  View), defaulting to `trailing`. During `isLandscapeKeyboardCrunch` (`viewInsets.bottom > 120` on
  `duoInnerLandscape`), `GfSideThumbRail` dims (`opacity: 0.36`) and applies `IgnorePointer` without
  reflowing split widths, while `GfFloatingComposer` / `GfChatInput` compacts (`maxLines: 2`) inside
  the detail pane to preserve readable context above the keyboard.
- **Unified native geometry signals and zero-reset continuity.** `YourTJReservedRegionsBridge` in
  `SceneDelegate.swift` (`EventChannel("yourtj/window_reserved_regions")`, passive `UIUpdateLink` +
  `registerForTraitChanges`, backward-compatible v2 payload under `#if compiler(>=6.4)` and
  `@available(iOS 27.1, *)`) emits `divisionRects` (`.division` active hinge rects),
  `verticalBarEdge` (`"leading"` / `"trailing"` / `"unspecified"`), `horizontalSizeClass`,
  `verticalSizeClass` and `userInterfaceIdiom` alongside v1 `width`, `height`, `safeArea` and
  `occlusions` (bridging the upstream Flutter iOS `displayFeatures` gap). Android consumes Flutter's
  built-in `MediaQuery.displayFeaturesOf(context)` with zero added Gradle dependencies (protecting
  the `<= 3%` arm64 APK gate), and `GfNativePlatformBridge` falls back silently to no-op defaults on
  HarmonyOS, Web and tests. `GfAdaptiveSplitView` keeps one unified master element tree path across
  split/single transitions (alongside `StatefulNavigationShell` and `PageStorageKey` / `GlobalKey`
  reparenting) so scroll offsets, editors, drafts, attachments and anonymous personas survive
  fold/unfold/resize transitions.
- **Delayed multi-scene (`UIApplicationSupportsMultipleScenes = false`).** `Info.plist` retains
  `UIApplicationSupportsMultipleScenes = false`. Enabling multiple scenes is explicitly deferred until
  a separate architecture review verifies `FlutterEngineGroup` lifecycle isolation, scene-scoped
  `ProviderScope` and navigator ownership, foreground SSE fan-out safety and concurrent write safety
  for encrypted `user_work.sqlite`.
- **Verification boundary.** Native acceptance on actual iPhone Duo simulators/devices across all
  postures, asymmetric safe areas, keyboard crunch and Side Touch ID authentication prompts remains
  governed by [0047](0047-mobile-visual-acceptance.md), [0109](0109-ios-15-floor-for-duo.md) and
  [0121](0121-visual-change-reconciliation.md).

## Pros and Cons of the Options

### Five-posture system, asymmetric 3-zone split and delayed multi-scene (selected)

- Good: replaces 12 inconsistent breakpoints with one container-driven contract shared across iPhone
  Duo, 50/50 Split View, iPad, Android foldables and HarmonyOS.
- Good: reclaims vertical height in `951×669 pt` landscape via `GfSideThumbRail`, keeps the
  master-detail divider clear of the 50% hinge crease, and delivers real multi-pane productivity
  without repeating competing topic feeds.
- Good: avoids multi-engine SQLite/SSE/navigator race conditions by deferring multi-scene until state
  isolation is proven.
- Bad: adds split-handoff state coordination across Home and secondary workspaces and defers same-app
  side-by-side windows until multi-scene isolation lands.

### Retain single-column Home reading and patch breakpoints only

- Good: keeps Home layout simple and minimizes state handoff complexity.
- Bad: leaves unfolded `951×669 pt` screens looking like stretched slab layouts with wide empty
  gutters and fails to unlock dual-pane browsing, scheduling and messaging parity.

### Symmetric 50/50 split, persistent bottom bar and immediate multi-scene

- Good: superficially uniform divider math and immediate same-app dual-window support.
- Bad: places the pane divider directly on the 50% physical hinge crease, wastes scarce `669 pt`
  landscape height on a bottom bar (starving keyboard-visible context below `280 pt`), and risks
  concurrent write/state corruption across shared navigator keys, SSE streams and encrypted SQLite.

## Links

- [0110](0110-single-column-home-reading.md) — single-column Home reading superseded by this record
- [0037](0037-adaptive-mobile-reading-window.md) — adaptive mobile reading window foundation refined here
- [0095](0095-adaptive-ios-interaction-surfaces.md) — wide-window workspace baseline refined here
- [0109](0109-ios-15-floor-for-duo.md) — iOS 15.0 deployment floor inherited here
- [0111](0111-topic-content-and-comments-panes.md) — topic post/comments dual-pane scroll mapping
- [0136](0136-unified-liquid-glass-overlay-surfaces.md) — hinge- and quadrant-safe Liquid Glass overlays
- [0138](0138-in-house-impeller-liquid-glass-engine.md) — Impeller glass shader engine and optical tiers
- [0047](0047-mobile-visual-acceptance.md) — native visual acceptance boundary
- [0121](0121-visual-change-reconciliation.md) — per-surface visual change declaration and review
- [Foldable layout metrics and native bridge](../../apps/mobile/packages/ui_kit/lib/src/layout/foldable_layout_metrics.dart)
- [Adaptive split view and presets](../../apps/mobile/packages/ui_kit/lib/src/layout/gf_adaptive_split_view.dart)
- [Floating tab dock](../../apps/mobile/packages/ui_kit/lib/src/components/gf_floating_tab_dock.dart)
- [Vertical side thumb rail](../../apps/mobile/packages/ui_kit/lib/src/components/gf_side_thumb_rail.dart)
- [Glass and rail preferences scope](../../apps/mobile/packages/forum_app/lib/src/theme/glass_preferences_provider.dart)
- [iOS reserved-regions bridge](../../apps/mobile/packages/forum_app/ios/Runner/SceneDelegate.swift)
- [iOS multi-scene configuration](../../apps/mobile/packages/forum_app/ios/Runner/Info.plist)
- [Android foldable optical bridge](../../apps/mobile/packages/forum_app/android/app/src/main/kotlin/tj/yourtj/forum_app/MainActivity.kt)
- [Adaptive navigation shell](../../apps/mobile/packages/forum_app/lib/src/navigation/reading_window.dart)
- [Window reserved regions model](../../apps/mobile/packages/forum_app/lib/src/navigation/window_reserved_regions.dart)
- [Mobile experience: navigation and reading](../product/mobile-experience.md#navigation-and-reading)
- [Mobile layout standard: navigation and windows](../product/mobile-design-system.md#navigation-and-windows)
- [Mobile state and cache: state ownership](../architecture/mobile-state-and-cache.md#state-ownership)
- [Apple: Prepare your app for iPhone Duo](https://developer.apple.com/videos/play/tech-talks/111461/) —
  SDK, reserved regions, side-rail ergonomics and size-class rules; consulted 2026-12-10
- [Apple HIG: Layout](https://developer.apple.com/design/human-interface-guidelines/layout) —
  adaptable hierarchy and safe-area alignment; consulted 2026-12-10
- [Flutter issue #192515](https://github.com/flutter/flutter/issues/192515) — iOS `displayFeatures`
  tracking for foldable hinges
- [Flutter issue #193062](https://github.com/flutter/flutter/issues/193062) — iOS foldable geometry
  support tracking
