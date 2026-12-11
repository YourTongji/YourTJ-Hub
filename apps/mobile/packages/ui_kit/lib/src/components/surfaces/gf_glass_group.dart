import 'package:flutter/material.dart';

import '../../theme/gf_glass_theme_extension.dart';

/// Inherited ambient configuration for Liquid Glass surfaces inside a
/// [GfGlassGroup] or [GfGlassScope].
///
/// Shares a single hoisted [backdropKey] across sibling floating chrome (top
/// glass orbs, floating dock, side thumb rail, floating composer) so Impeller
/// captures and pre-blurs the scene at most once per frame, and tracks
/// [insideGlassSurface] to prevent nested `BackdropFilter` glass-on-glass.
class GfGlassGroupScope extends InheritedWidget {
  const GfGlassGroupScope({
    super.key,
    required this.backdropKey,
    this.clarity,
    this.tier,
    this.reduceTransparency,
    this.usesFluidMotion,
    this.insideGlassSurface = false,
    required super.child,
  });

  /// Shared [BackdropKey] bound to the enclosing Flutter [BackdropGroup].
  final BackdropKey? backdropKey;

  /// Ambient user-selected glass clarity override (`null` defers to theme).
  final GfGlassClarity? clarity;

  /// Ambient optical hardware capability tier override (`null` defers to theme).
  final GfOpticalTier? tier;

  /// Whether system or app accessibility requested zero transparency.
  final bool? reduceTransparency;

  /// Whether fluid spring/lens motion is allowed (`null` defers to
  /// `!MediaQuery.disableAnimationsOf(context)`).
  final bool? usesFluidMotion;

  /// True when descending inside an active [GfGlassSurface] so nested surfaces
  /// automatically skip redundant `BackdropFilter` passes (Zero Glass-on-Glass).
  final bool insideGlassSurface;

  /// Looks up the nearest [GfGlassGroupScope], or `null` if none exists.
  static GfGlassGroupScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<GfGlassGroupScope>();
  }

  /// Whether [context] is currently inside another [GfGlassSurface].
  static bool isInsideGlassSurface(BuildContext context) {
    return maybeOf(context)?.insideGlassSurface ?? false;
  }

  @override
  bool updateShouldNotify(GfGlassGroupScope oldWidget) =>
      oldWidget.backdropKey != backdropKey ||
      oldWidget.clarity != clarity ||
      oldWidget.tier != tier ||
      oldWidget.reduceTransparency != reduceTransparency ||
      oldWidget.usesFluidMotion != usesFluidMotion ||
      oldWidget.insideGlassSurface != insideGlassSurface;
}

/// Hoisted [BackdropGroup] wrapper that shares one [BackdropKey] across
/// sibling floating glass controls (e.g. top bar orbs + dock/side rail +
/// floating composer), reducing offscreen GPU backdrop captures to 1 per frame.
///
/// For modal overlays (`OverlayEntry`, `Dialog`, `BottomSheet`, `Popover`),
/// mount a fresh [GfGlassGroup] with `isolated: true` so the overlay allocates
/// its own independent [BackdropKey] and never artifacts against underlying
/// shell chrome.
class GfGlassGroup extends StatefulWidget {
  const GfGlassGroup({
    super.key,
    required this.child,
    this.backdropKey,
    this.clarity,
    this.tier,
    this.reduceTransparency,
    this.usesFluidMotion,
    this.isolated = false,
  });

  final Widget child;

  /// Optional caller-owned [BackdropKey]; otherwise a stable key is created
  /// once in [State] and reused across rebuilds.
  final BackdropKey? backdropKey;

  /// Optional clarity override for descendants.
  final GfGlassClarity? clarity;

  /// Optional optical tier override for descendants.
  final GfOpticalTier? tier;

  /// Optional reduce-transparency override for descendants.
  final bool? reduceTransparency;

  /// Optional fluid-motion override for descendants.
  final bool? usesFluidMotion;

  /// When `true` (e.g., on an overlay/modal surface), resets nested-surface
  /// tracking and always uses a fresh isolated [BackdropKey].
  final bool isolated;

  @override
  State<GfGlassGroup> createState() => _GfGlassGroupState();
}

class _GfGlassGroupState extends State<GfGlassGroup> {
  late BackdropKey _ownedKey = widget.backdropKey ?? BackdropKey();

  @override
  void didUpdateWidget(GfGlassGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.backdropKey != null && widget.backdropKey != _ownedKey) {
      _ownedKey = widget.backdropKey!;
    }
  }

  @override
  Widget build(BuildContext context) {
    final GfGlassGroupScope? parent = GfGlassGroupScope.maybeOf(context);
    final BackdropKey key = widget.backdropKey ?? _ownedKey;
    return BackdropGroup(
      backdropKey: key,
      child: GfGlassGroupScope(
        backdropKey: key,
        clarity: widget.clarity ?? parent?.clarity,
        tier: widget.tier ?? parent?.tier,
        reduceTransparency:
            widget.reduceTransparency ?? parent?.reduceTransparency,
        usesFluidMotion: widget.usesFluidMotion ?? parent?.usesFluidMotion,
        insideGlassSurface: widget.isolated
            ? false
            : (parent?.insideGlassSurface ?? false),
        child: widget.child,
      ),
    );
  }
}

/// Internal scope wrapper placed around a [GfGlassSurface]'s child subtree to
/// mark that descendants sit inside an active glass surface.
class GfGlassSurfaceNestingGuard extends StatelessWidget {
  const GfGlassSurfaceNestingGuard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final GfGlassGroupScope? parent = GfGlassGroupScope.maybeOf(context);
    if (parent != null && parent.insideGlassSurface) {
      return child;
    }
    return GfGlassGroupScope(
      backdropKey: parent?.backdropKey,
      clarity: parent?.clarity,
      tier: parent?.tier,
      reduceTransparency: parent?.reduceTransparency,
      usesFluidMotion: parent?.usesFluidMotion,
      insideGlassSurface: true,
      child: child,
    );
  }
}
