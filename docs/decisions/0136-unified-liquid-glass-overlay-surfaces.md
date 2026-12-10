# Unified Liquid Glass overlay surfaces

## Status

Accepted
Class: architecture

## Context and Problem Statement

[0095](0095-adaptive-ios-interaction-surfaces.md) switched transient Gf menus, action sheets and
confirmations to Flutter Cupertino presentation on iOS. [0100](0100-material-interaction-surfaces-on-ios.md)
rolled those surfaces back to opaque Material across every platform for two reasons: Cupertino sheets
diverged visually from the rest of the app shell, and anchored Cupertino menus on wide windows (iPad)
aligned from the trigger's left edge and could cover neighboring content or appear offset.

With mobile navigation chrome moving to unified Liquid Glass
([0138](0138-in-house-impeller-liquid-glass-engine.md)) and five-posture iPhone Duo and foldable
adaptation ([0137](0137-five-posture-adaptive-duo-layout.md)), retaining opaque flat Material sheets,
menus, dialogs and toasts recreates a split visual language between translucent chrome and opaque
modals. In addition, the legacy 760 dp global sheet centering rule can place wide modals across an
active folding hinge (`.division` or Android `FoldingFeature`), and thick opaque headers can clip
interactive forms on the short `466×678 pt` iPhone Duo cover display.

## Decision Drivers

- Provide one cohesive Liquid Glass overlay language across iOS, iPhone Duo, iPad, Android and
  HarmonyOS without reintroducing platform-split skins.
- Preserve existing `Gf*` and `showGf*` call-site APIs, action values, cancellation, destructive
  semantics, form validation, keyboard avoidance and Flutter focus/IME behavior.
- Eliminate wide-window anchor offset/occlusion and keep transient surfaces clear of active physical
  folding hinges, system status HUDs and cover-screen keyboards.
- Guarantee WCAG contrast (`>= 4.5:1` text, `>= 3.0:1` icons), zero glass-on-glass backdrop stacking,
  system accessibility fallback and user-selectable clarity control.

## Considered Options

1. Build repository-owned cross-platform Liquid Glass overlay surfaces in `ui_kit` backed by
   `GfGlassSurface`, hinge- and quadrant-safe positioning, 4-mode `Glass Clarity` and accessibility
   fallback.
2. Keep opaque Material transient surfaces from [0100](0100-material-interaction-surfaces-on-ios.md)
   on every platform while applying Liquid Glass only to navigation chrome.
3. Restore Flutter Cupertino sheets/menus on iOS (as in
   [0095](0095-adaptive-ios-interaction-surfaces.md)) or bridge native UIKit `UIGlassEffect` overlays
   through platform channels while keeping Material on Android and HarmonyOS.

## Decision Outcome

Choose option 1. This supersedes [0100](0100-material-interaction-surfaces-on-ios.md) and replaces
the iOS Cupertino overlay layer from [0095](0095-adaptive-ios-interaction-surfaces.md) while
retaining the repository-owned component foundation in
[0039](0039-native-gf-component-foundation.md) and the mobile geometry/color role layer in
[0112](0112-mobile-component-geometry-and-color-roles.md).

- **Unified Liquid Glass overlay family.** `GfBottomSheet`, `GfActionSheet`, `GfContextMenu`,
  `GfPopoverMenu`, `GfMenuSurface`, `GfAlertDialog`, `GfModal`, `GfToast` and
  `GfFloatingStatusPill` render through the shared `GfGlassSurface` primitive
  ([0138](0138-in-house-impeller-liquid-glass-engine.md)) with concentric superellipse geometry
  (`GfRadius.concentric(outer, inset)` / `gfConcentricRadius`, floor `8 dp`), 1-physical-pixel
  `gfPhysicalHairline` Fresnel specular rims and external difference-clipped shadows:
  - `GfBottomSheet` (`showGfBottomSheet`) and `GfActionSheet` (`showGfGlassActionSheet`,
    `showGfActionSheet`) render inside `GfGlassGroup(isolated: true)` + `GfGlassSurface.regular(useSheetBlur: true)`
    with `28 dp` concentric superellipse corners, a centered drag handle, `gfPhysicalHairline`
    dividers and a detached Liquid Glass cancel pill on action sheets. On compact `DuoCover` heights
    (`466×678 pt`), form sheets clamp safely above the software keyboard. On wide and unfolded
    windows, `GfOverlayPlacement` (`auto`, `center`, `leading`, `trailing`) confines sheets within a
    single hinge-free half-pane instead of straddling an active fold.
  - `GfPopoverMenu` (`GfPopoverMenuItem`, `GfPopoverMenuButton`, `showGfPopoverMenu`,
    `showGfAnchoredGlassPopover`) and `GfMenuSurface` (`GfMenuItem`, `showGfMenu`, preserving
    `GfPopupMenuButton` compatibility) render `24 dp` floating glass menus with `>= 44 dp` touch rows,
    concentric `18 dp` selection highlights, leading icons, active checkmarks and explicit destructive
    styling. `GfContextMenu` (`showGfContextMenu`, `GfContextMenuLayout.grid` and `.list`,
    complementing `GfDockMenu`) provides `26 dp` floating grid and list long-press menus for posts,
    comments and chat messages, with `ExcludeSemantics` around tile visuals so screen readers announce
    each action label once with its tap action.
  - `GfAlertDialog` (`showGfAlertDialog`, `GfDialogAction`) and `GfModal` (`showGfModal`) render
    inside `GfGlassGroup(isolated: true)` + `GfGlassSurface.regular(useSheetBlur: true, borderRadius: 28)`
    with hinge-safe `insetPadding`. `showGfAlertDialog` applies a `frosted` opacity bias for
    distraction-free confirmation copy, `StadiumBorder` capsule actions and non-barrier-dismissible
    confirmation semantics.
  - `GfToast` (`showGfToast`, `GfToastPosition.top` / `.bottom`) and `GfFloatingStatusPill` render
    floating glass capsules that clear `FoldableLayoutMetrics.radialHudTopRightInset`, active vertical
    hinges and bottom keyboard insets, and announce messages via `SemanticsService.sendAnnouncement`
    when assistive navigation is active.
- **Hinge- and quadrant-safe positioning.** `GfOverlayAnchorGeometry` (`gf_overlay_positioning.dart`)
  implements `solvePopoverRect` (returning `GfPopoverPlacement`) and `solveModalSafeRect` across all
  transient surfaces using trigger bounds, safe areas, `occlusionRects` and
  `FoldableLayoutMetrics.hingeRect` / `divisionRects` ([0137](0137-five-posture-adaptive-duo-layout.md)).
  Popovers and context menus center relative to their trigger, auto-flip vertically and horizontally
  across quadrants to stay clear of screen edges and triggers, stay confined to the triggering
  half-pane under Book (vertical) or Tabletop (horizontal) hinges, bloom from the trigger via
  `transformOrigin` (`0.86 → 1.0` spring scale, `150 ms` fade under Reduce Motion), and auto-dismiss
  on fold/viewport geometry changes. This resolves the iPad left-edge anchor defect recorded in
  [0100](0100-material-interaction-surfaces-on-ios.md).
- **Zero glass-on-glass, 4-mode `Glass Clarity` and accessibility fallback.** Every modal/overlay
  route dims the backdrop with `GfOverlayAnchorGeometry.barrierScrim` (`12%` light / `38%` dark, no
  second full-screen `BackdropFilter`), allocates an isolated `GfGlassGroup(isolated: true)`
  `BackdropKey` separate from the root chrome group, and suppresses nested `BackdropFilter`s via
  `GfGlassSurfaceNestingGuard` ([0138](0138-in-house-impeller-liquid-glass-engine.md)). Overlays
  automatically follow the persisted 4-mode `Glass Clarity` setting (`clear`, `balanced` default,
  `frosted`, `off`), the 3-tier optical capability ladder (`Tier A / B / C`), and orthogonal
  accessibility rules: `Reduce Transparency` and `Increase Contrast` force opaque high-contrast
  Tier C surfaces with crisp structural borders (`>= 4.5:1` / `>= 7.0:1`), `Reduce Motion` swaps
  spring scale/slide motion for `150–180 ms` fades without stripping static blur unless transparency
  is also reduced, and `Accessible Navigation` raises `clear`/`balanced` clarity to `frosted` to keep
  VoiceOver/TalkBack focus rings legible.
- **Retained boundaries.** Flutter text selection, IME, autofill, keyboard focus traversal, Material
  form controls (dropdown fields, radio rows, switches, sliders), Cupertino utilities predating
  [0095](0095-adaptive-ios-interaction-surfaces.md) (iOS page transitions, back gesture, loading
  indicator, localizations), and visual acceptance/reconciliation rules
  ([0047](0047-mobile-visual-acceptance.md), [0121](0121-visual-change-reconciliation.md)) continue
  to apply unchanged.

## Pros and Cons of the Options

### Unified repository-owned Liquid Glass overlays (selected)

- Good: delivers one consistent visual and motion grammar across navigation chrome and transient
  overlays on iOS, iPhone Duo, iPad, Android and HarmonyOS.
- Good: fixes wide-window anchor occlusion and hinge straddling centrally inside `ui_kit` while
  keeping existing `showGf*` call sites, action semantics and Flutter input behavior intact.
- Good: guarantees uniform accessibility fallback, contrast testing and 4-mode user clarity control.
- Bad: places anchor geometry, dismissal lifecycle and contrast regression maintenance directly on
  the repository's `ui_kit` layer.

### Keep opaque Material transient surfaces

- Good: minimal immediate diff and zero backdrop cost on modals.
- Bad: leaves an unmistakable visual seam between Liquid Glass navigation bars/composers and flat
  opaque sheets, menus and dialogs, and still requires hinge-safe positioning work for iPhone Duo.

### Restore Flutter Cupertino or bridge native UIKit overlays on iOS

- Good: closely matches native iOS sheets on supported OS versions.
- Bad: reintroduces platform-divergent visual styles across iOS/Android/HarmonyOS, requires a second
  implementation for iOS 15–18 and non-Apple targets, and native PlatformView overlays complicate
  Flutter focus, keyboard routing, gesture handoff and 120 Hz fold/resize synchronization.

## Links

- [0100](0100-material-interaction-surfaces-on-ios.md) — Material iOS interaction surfaces
  superseded by this record
- [0095](0095-adaptive-ios-interaction-surfaces.md) — earlier Cupertino overlay layer replaced here
- [0039](0039-native-gf-component-foundation.md) — repository-owned Gf component foundation
- [0112](0112-mobile-component-geometry-and-color-roles.md) — mobile geometry and derived color roles
- [0137](0137-five-posture-adaptive-duo-layout.md) — five-posture layout metrics and hinge signals
- [0138](0138-in-house-impeller-liquid-glass-engine.md) — Impeller glass engine, clarity modes and
  capability tiers
- [0047](0047-mobile-visual-acceptance.md) — real-simulator/device visual acceptance
- [0121](0121-visual-change-reconciliation.md) — per-surface visual change declaration and review
- [Mobile interaction standard: transient surfaces](../product/mobile-design-system.md#transient-surfaces-and-input)
- [Mobile experience: input and component surfaces](../product/mobile-experience.md#input-and-component-surfaces)
- [Overlay positioning solver](../../apps/mobile/packages/ui_kit/lib/src/components/surfaces/gf_overlay_positioning.dart)
- [Shared bottom sheet implementation](../../apps/mobile/packages/ui_kit/lib/src/components/surfaces/gf_bottom_sheet.dart)
- [Action sheet implementation](../../apps/mobile/packages/ui_kit/lib/src/components/surfaces/gf_action_sheet.dart)
- [Context menu implementation](../../apps/mobile/packages/ui_kit/lib/src/components/surfaces/gf_context_menu.dart)
- [Popover menu implementation](../../apps/mobile/packages/ui_kit/lib/src/components/surfaces/gf_popover_menu.dart)
- [Shared menu surface implementation](../../apps/mobile/packages/ui_kit/lib/src/components/surfaces/gf_menu_surface.dart)
- [Alert dialog implementation](../../apps/mobile/packages/ui_kit/lib/src/components/surfaces/gf_alert_dialog.dart)
- [Toast implementation](../../apps/mobile/packages/ui_kit/lib/src/components/surfaces/gf_toast.dart)
- [Floating status pill implementation](../../apps/mobile/packages/ui_kit/lib/src/components/surfaces/gf_floating_status_pill.dart)
- [Apple HIG: Popovers](https://developer.apple.com/design/human-interface-guidelines/popovers) —
  compact versus wide placement and edge anchoring; consulted 2026-12-10
- [Apple HIG: Materials](https://developer.apple.com/design/human-interface-guidelines/materials) —
  chrome-only translucency and legibility guidance; consulted 2026-12-10
- [WCAG 2.1 Contrast (Minimum)](https://www.w3.org/WAI/WCAG21/Understanding/contrast-minimum.html) —
  4.5:1 text and 3.0:1 graphical contrast floors
