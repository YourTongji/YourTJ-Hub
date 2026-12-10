import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../layout/foldable_layout_metrics.dart';
import '../theme/gf_theme.dart';
import '../twemoji/twemoji_text.dart';
import 'atoms/gf_badged_glyph.dart';
import 'gf_bottom_navigation.dart';
import 'gf_dock_menu.dart';
import 'gf_glass_icon_button.dart';
import 'gf_symbol.dart';
import 'surfaces/gf_glass_lens.dart';
import 'surfaces/gf_glass_surface.dart';

/// Floating Liquid Glass capsule bottom TabBar for `CompactSlab`, `DuoCover`,
/// and `DuoInnerPortrait` postures.
///
/// Features an interactive horizontal [GfGlassLens] with spring snap, finger
/// drag-scrubbing with rubber-band overdrag, [HapticFeedback.selectionClick]
/// on slot crossings, [GfBadgedGlyph] unread badge parity, optional detached
/// trailing circular [GfGlassIconButton] orb (e.g. search or compose),
/// concentric pill radii, and Reduce-Motion / Tier C fallbacks.
class GfFloatingTabDock extends StatefulWidget {
  const GfFloatingTabDock({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onSelected,
    this.showLabels = true,
    this.compact,
    this.trailingOrb,
    this.onTrailingAction,
    this.trailingSymbol = 'search',
    this.trailingTooltip = 'Search',
    this.trailingVariant = GfGlassVariant.regular,
    this.clarity,
    this.tier,
    this.metrics,
    this.enableHaptics = true,
  }) : assert(items.length >= 2, 'GfFloatingTabDock requires at least 2 items');

  static const Key capsuleKey = ValueKey<String>('gf-floating-tab-dock-capsule');
  static const Key lensKey = ValueKey<String>('gf-floating-tab-dock-lens');
  static const Key trailingOrbKey = ValueKey<String>(
    'gf-floating-tab-dock-trailing-orb',
  );

  static Key itemKey(int index) =>
      ValueKey<String>('gf-floating-tab-dock-item-$index');

  /// Standard dock capsule height on `CompactSlab` and `DuoInnerPortrait`.
  static const double standardHeight = 56.0;

  /// Compact dock capsule height on `DuoCover` (`466×678`).
  static const double compactHeight = 52.0;

  /// Concentric inset between the outer glass capsule and the active lens pill.
  static const double innerInset = 5.0;

  static const double _maxSlotExtent = 80.0;
  static const double _overdragSlots = 0.30;
  static const double _maxStretch = 0.24;

  final List<GfBottomNavigationItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;
  final bool showLabels;

  /// Explicit compact mode (`52dp`); when `null`, follows
  /// `FoldableLayoutMetrics.windowClass == GfWindowClass.duoCover`.
  final bool? compact;

  /// Optional custom detached circular trailing widget (placed `12dp` after
  /// the dock capsule).
  final Widget? trailingOrb;

  /// Convenience callback that renders a detached [GfGlassIconButton] orb when
  /// [trailingOrb] is `null`.
  final VoidCallback? onTrailingAction;
  final String trailingSymbol;
  final String trailingTooltip;
  final GfGlassVariant trailingVariant;

  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;
  final FoldableLayoutMetrics? metrics;
  final bool enableHaptics;

  /// Resolves the painted capsule height for [metrics].
  static double heightFor(FoldableLayoutMetrics metrics) =>
      metrics.windowClass == GfWindowClass.duoCover
      ? compactHeight
      : standardHeight;

  /// Floating margin above the screen bottom edge.
  static double bottomMarginFor(
    double safeAreaBottom, {
    bool homeIndicator = false,
  }) => GfBottomNavigation.bottomMarginFor(
    safeAreaBottom,
    homeIndicator: homeIndicator,
  );

  @override
  State<GfFloatingTabDock> createState() => _GfFloatingTabDockState();
}

class _GfFloatingTabDockState extends State<GfFloatingTabDock>
    with TickerProviderStateMixin {
  final GlobalKey _capsuleSurfaceKey = GlobalKey();
  final List<GlobalKey> _itemKeys = <GlobalKey>[];

  late final AnimationController _slotController;
  late final AnimationController _liftController;
  late final ValueNotifier<double> _liftNotifier;

  double _stretch = 0.0;
  bool _dragging = false;
  int _lastHapticSlot = 0;
  GfDockMenuHandle? _openMenuHandle;

  GlobalKey _keyForItem(int index) {
    while (_itemKeys.length <= index) {
      _itemKeys.add(GlobalKey());
    }
    return _itemKeys[index];
  }

  int get _clampedIndex =>
      widget.currentIndex.clamp(0, widget.items.length - 1);

  @override
  void initState() {
    super.initState();
    _lastHapticSlot = _clampedIndex;
    _slotController = AnimationController.unbounded(
      vsync: this,
      value: _clampedIndex.toDouble(),
    );
    _liftController = AnimationController.unbounded(vsync: this, value: 0.0);
    _liftNotifier = ValueNotifier<double>(0.0);
    _liftController.addListener(_syncLiftNotifier);
  }

  void _syncLiftNotifier() {
    final double clamped = _liftController.value.clamp(0.0, 1.0);
    if (_liftNotifier.value != clamped) {
      _liftNotifier.value = clamped;
    }
  }

  @override
  void didUpdateWidget(GfFloatingTabDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    final int target = _clampedIndex;
    if (!_dragging &&
        (oldWidget.currentIndex != widget.currentIndex ||
            oldWidget.items.length != widget.items.length)) {
      _lastHapticSlot = target;
      _animateSlotTo(target.toDouble());
    }
  }

  @override
  void dispose() {
    final GfDockMenuHandle? handle = _openMenuHandle;
    if (handle != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => handle.close());
    }
    _liftController.removeListener(_syncLiftNotifier);
    _liftNotifier.dispose();
    _liftController.dispose();
    _slotController.dispose();
    super.dispose();
  }

  bool _usesFluidMotion(BuildContext context) {
    final FoldableLayoutMetrics? explicit = widget.metrics;
    if (explicit != null && !explicit.usesFluidMotion) return false;
    return GfGlassSurface.usesFluidMotion(context);
  }

  void _animateSlotTo(double target, {double velocity = 0.0}) {
    if (!mounted) return;
    if (!_usesFluidMotion(context)) {
      _slotController.value = target;
      if (_stretch != 0.0) setState(() => _stretch = 0.0);
      return;
    }
    _slotController
        .animateWith(
          SpringSimulation(
            SpringDescription.withDampingRatio(
              mass: 1.0,
              stiffness: 280.0,
              ratio: 0.78,
            ),
            _slotController.value,
            target,
            velocity,
          ),
        )
        .then((_) {
          if (mounted && !_dragging) {
            _slotController.value = target;
            if (_stretch != 0.0) setState(() => _stretch = 0.0);
          }
        });
  }

  void _animateLiftTo(double target) {
    if (!mounted) return;
    if (!_usesFluidMotion(context)) {
      _liftController.value = target;
      return;
    }
    _liftController
        .animateWith(
          SpringSimulation(
            SpringDescription.withDampingRatio(
              mass: 1.0,
              stiffness: target > 0.5 ? 420.0 : 280.0,
              ratio: target > 0.5 ? 0.72 : 0.80,
            ),
            _liftController.value,
            target,
            _liftController.velocity,
          ),
        )
        .then((_) {
          if (mounted) _liftController.value = target;
        });
  }

  double _rubberBandSlot(double rawSlot) {
    final double maxIndex = (widget.items.length - 1).toDouble();
    if (rawSlot < 0.0) {
      final double excess = -rawSlot;
      return -(GfFloatingTabDock._overdragSlots *
          (1.0 - math.exp(-excess * 2.0)));
    }
    if (rawSlot > maxIndex) {
      final double excess = rawSlot - maxIndex;
      return maxIndex +
          GfFloatingTabDock._overdragSlots * (1.0 - math.exp(-excess * 2.0));
    }
    return rawSlot;
  }

  double _slotFromLocalDx(double localDx, double trackWidth, bool isRtl) {
    final double innerWidth = math.max(
      1.0,
      trackWidth - GfFloatingTabDock.innerInset * 2,
    );
    final double slotWidth = innerWidth / widget.items.length;
    final double adjustedX = isRtl ? (trackWidth - localDx) : localDx;
    final double raw =
        (adjustedX - GfFloatingTabDock.innerInset - slotWidth * 0.5) /
        slotWidth;
    return _rubberBandSlot(raw);
  }

  void _handleDragStart(
    DragStartDetails details,
    double trackWidth,
    bool isRtl,
  ) {
    _dragging = true;
    _slotController.stop();
    final double slot = _slotFromLocalDx(
      details.localPosition.dx,
      trackWidth,
      isRtl,
    );
    _slotController.value = slot;
    final int hovered = slot.round().clamp(0, widget.items.length - 1);
    if (hovered != _lastHapticSlot) {
      _lastHapticSlot = hovered;
      if (widget.enableHaptics) HapticFeedback.selectionClick();
    }
    _animateLiftTo(1.0);
  }

  void _handleDragUpdate(
    DragUpdateDetails details,
    double trackWidth,
    bool isRtl,
  ) {
    if (!_dragging) return;
    final double slot = _slotFromLocalDx(
      details.localPosition.dx,
      trackWidth,
      isRtl,
    );
    final double innerWidth = math.max(
      1.0,
      trackWidth - GfFloatingTabDock.innerInset * 2,
    );
    final double slotWidth = innerWidth / widget.items.length;
    final double deltaSlots = details.delta.dx / math.max(1.0, slotWidth);
    final double nextStretch = (deltaSlots * 0.65).clamp(
      -GfFloatingTabDock._maxStretch,
      GfFloatingTabDock._maxStretch,
    );
    _slotController.value = slot;
    if ((nextStretch - _stretch).abs() > 0.01) {
      setState(() => _stretch = nextStretch);
    }
    final int hovered = slot.round().clamp(0, widget.items.length - 1);
    if (hovered != _lastHapticSlot) {
      _lastHapticSlot = hovered;
      if (widget.enableHaptics) HapticFeedback.selectionClick();
    }
  }

  void _handleDragEnd(DragEndDetails details, double trackWidth, bool isRtl) {
    if (!_dragging) return;
    _dragging = false;
    final double innerWidth = math.max(
      1.0,
      trackWidth - GfFloatingTabDock.innerInset * 2,
    );
    final double slotWidth = innerWidth / widget.items.length;
    final double directionalVelocity =
        (isRtl ? -details.primaryVelocity! : details.primaryVelocity ?? 0.0) /
        math.max(1.0, slotWidth);
    final double projected = _slotController.value + directionalVelocity * 0.08;
    final int target = projected.round().clamp(0, widget.items.length - 1);
    _lastHapticSlot = target;
    _stretch = 0.0;
    _animateLiftTo(0.0);
    _animateSlotTo(
      target.toDouble(),
      velocity: directionalVelocity.clamp(-12.0, 12.0),
    );
    if (target != widget.currentIndex) {
      widget.onSelected(target);
    }
  }

  void _handleDragCancel() {
    if (!_dragging) return;
    _dragging = false;
    _stretch = 0.0;
    _animateLiftTo(0.0);
    _animateSlotTo(_clampedIndex.toDouble());
  }

  void _handleTap(int index) {
    if (widget.enableHaptics) HapticFeedback.selectionClick();
    _lastHapticSlot = index;
    _animateSlotTo(index.toDouble());
    widget.onSelected(index);
  }

  void _openItemMenu(int index) {
    if (_openMenuHandle != null) return;
    final List<GfDockMenuEntry>? entries = widget.items[index].menu?.call();
    final RenderObject? source = _keyForItem(
      index,
    ).currentContext?.findRenderObject();
    final RenderObject? surface =
        _capsuleSurfaceKey.currentContext?.findRenderObject();
    if (entries == null ||
        entries.isEmpty ||
        source is! RenderBox ||
        surface is! RenderBox) {
      return;
    }
    if (widget.enableHaptics) HapticFeedback.mediumImpact();
    final double radius = surface.size.height / 2;
    final GfDockMenuHandle handle = _openMenuHandle = showGfDockMenu(
      context,
      entries: entries,
      source: source.localToGlobal(Offset.zero) & source.size,
      dock: RRect.fromRectAndRadius(
        surface.localToGlobal(Offset.zero) & surface.size,
        Radius.circular(radius),
      ),
      label: widget.items[index].label,
      placement: GfDockMenuPlacement.above,
    );
    handle.closed.whenComplete(() {
      if (identical(_openMenuHandle, handle)) _openMenuHandle = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final FoldableLayoutMetrics effectiveMetrics =
        widget.metrics ?? FoldableLayoutMetrics.of(context);
    final bool isCompact =
        widget.compact ??
        (effectiveMetrics.windowClass == GfWindowClass.duoCover);
    final double capsuleHeight = isCompact
        ? GfFloatingTabDock.compactHeight
        : GfFloatingTabDock.standardHeight;
    final bool renderLabels = widget.showLabels && !isCompact;
    final double orbSize = isCompact ? 48.0 : capsuleHeight;
    final bool hasTrailingOrb =
        widget.trailingOrb != null || widget.onTrailingAction != null;
    final bool isRtl = Directionality.of(context) == TextDirection.rtl;
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography typography = GfTheme.typographyOf(context);
    final GfGlassClarity? effectiveClarity = widget.clarity;
    final GfOpticalTier? effectiveTier = widget.tier;
    final double outerRadius = capsuleHeight / 2;
    final double innerRadius = GfRadius.concentric(
      outerRadius,
      GfFloatingTabDock.innerInset,
    );

    final Widget? builtTrailingOrb = widget.trailingOrb ??
        (widget.onTrailingAction != null
            ? GfGlassIconButton(
                symbol: widget.trailingSymbol,
                tooltip: widget.trailingTooltip,
                onPressed: widget.onTrailingAction,
                variant: widget.trailingVariant,
                size: orbSize,
                clarity: effectiveClarity,
                tier: effectiveTier,
                enableHaptics: widget.enableHaptics,
              )
            : null);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double maxAvailable = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final double orbAllowance = hasTrailingOrb ? orbSize + GfSpace.md : 0.0;
        final double maxCapsuleWidth = math.min(
          widget.items.length * GfFloatingTabDock._maxSlotExtent +
              GfFloatingTabDock.innerInset * 2,
          math.max(
            widget.items.length * GfControl.touch +
                GfFloatingTabDock.innerInset * 2,
            maxAvailable - GfSpace.lg * 2 - orbAllowance,
          ),
        );
        final double capsuleWidth = math.min(
          maxCapsuleWidth,
          math.max(120.0, maxAvailable - orbAllowance),
        );
        final double innerWidth = math.max(
          1.0,
          capsuleWidth - GfFloatingTabDock.innerInset * 2,
        );
        final double slotWidth = innerWidth / widget.items.length;
        final double lensHeight =
            capsuleHeight - GfFloatingTabDock.innerInset * 2;

        return Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (DragStartDetails details) =>
                    _handleDragStart(details, capsuleWidth, isRtl),
                onHorizontalDragUpdate: (DragUpdateDetails details) =>
                    _handleDragUpdate(details, capsuleWidth, isRtl),
                onHorizontalDragEnd: (DragEndDetails details) =>
                    _handleDragEnd(details, capsuleWidth, isRtl),
                onHorizontalDragCancel: _handleDragCancel,
                child: SizedBox(
                  key: GfFloatingTabDock.capsuleKey,
                  width: capsuleWidth,
                  height: capsuleHeight,
                  child: Stack(
                    key: _capsuleSurfaceKey,
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      Positioned.fill(
                        child: GfGlassSurface.regular(
                          shape: GfGlassShape.capsule,
                          borderRadius: BorderRadius.circular(outerRadius),
                          clarity: effectiveClarity,
                          tier: effectiveTier,
                          child: const SizedBox.expand(),
                        ),
                      ),
                      AnimatedBuilder(
                        animation: _slotController,
                        builder: (BuildContext context, Widget? child) {
                          final double visualSlot = isRtl
                              ? (widget.items.length -
                                    1 -
                                    _slotController.value)
                              : _slotController.value;
                          final double left =
                              GfFloatingTabDock.innerInset +
                              visualSlot * slotWidth;
                          return Positioned(
                            left: left,
                            top: GfFloatingTabDock.innerInset,
                            width: slotWidth,
                            height: lensHeight,
                            child: IgnorePointer(
                              child: GfGlassLens(
                                key: GfFloatingTabDock.lensKey,
                                axis: Axis.horizontal,
                                liftListenable: _liftNotifier,
                                stretch: _stretch,
                                borderRadius: BorderRadius.circular(
                                  innerRadius,
                                ),
                                clarity: effectiveClarity,
                                tier: effectiveTier,
                              ),
                            ),
                          );
                        },
                      ),
                      Positioned.fill(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: GfFloatingTabDock.innerInset,
                          ),
                          child: AnimatedBuilder(
                            animation: _slotController,
                            builder: (BuildContext context, Widget? _) {
                              final int activeVisual = _dragging
                                  ? _slotController.value.round().clamp(
                                      0,
                                      widget.items.length - 1,
                                    )
                                  : _clampedIndex;
                              return Row(
                                children: <Widget>[
                                  for (
                                    int i = 0;
                                    i < widget.items.length;
                                    i++
                                  )
                                    Expanded(
                                      child: _DockDestinationButton(
                                        key: GfFloatingTabDock.itemKey(i),
                                        targetKey: _keyForItem(i),
                                        item: widget.items[i],
                                        selected: activeVisual == i,
                                        showLabel: renderLabels,
                                        colors: colors,
                                        typography: typography,
                                        onTap: () => _handleTap(i),
                                        onOpenMenu:
                                            widget.items[i].menu == null
                                            ? null
                                            : () => _openItemMenu(i),
                                        onMoveMenu: (Offset p) =>
                                            _openMenuHandle?.track(p),
                                        onReleaseMenu: (Offset p) =>
                                            _openMenuHandle?.release(p),
                                        onCancelMenu: () =>
                                            _openMenuHandle?.cancel(),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (builtTrailingOrb != null) ...<Widget>[
                const SizedBox(width: GfSpace.md),
                KeyedSubtree(
                  key: GfFloatingTabDock.trailingOrbKey,
                  child: builtTrailingOrb,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _DockDestinationButton extends StatelessWidget {
  const _DockDestinationButton({
    super.key,
    required this.targetKey,
    required this.item,
    required this.selected,
    required this.showLabel,
    required this.colors,
    required this.typography,
    required this.onTap,
    required this.onOpenMenu,
    required this.onMoveMenu,
    required this.onReleaseMenu,
    required this.onCancelMenu,
  });

  final GlobalKey targetKey;
  final GfBottomNavigationItem item;
  final bool selected;
  final bool showLabel;
  final GfColors colors;
  final GfTypography typography;
  final VoidCallback onTap;
  final VoidCallback? onOpenMenu;
  final ValueChanged<Offset> onMoveMenu;
  final ValueChanged<Offset> onReleaseMenu;
  final VoidCallback onCancelMenu;

  @override
  Widget build(BuildContext context) {
    final Color fg = selected ? colors.primary : colors.iconMuted;
    final double iconSize = showLabel ? 21.0 : 24.0;
    final Widget glyph = GfBadgedGlyph(
      size: iconSize,
      visible: item.badge,
      count: item.badgeCount,
      glyph: GfSymbol(
        selected ? item.selectedSymbol : item.symbol,
        size: iconSize,
        color: fg,
      ),
    );

    return MergeSemantics(
      child: Semantics(
        label: item.semanticsLabel,
        button: true,
        enabled: true,
        selected: selected,
        onTap: onTap,
        onLongPress: onOpenMenu,
        hint: item.menuHint,
        child: GfDockMenuPress(
          enabled: onOpenMenu != null,
          onOpen: onOpenMenu ?? () {},
          onMove: onMoveMenu,
          onRelease: onReleaseMenu,
          onCancel: onCancelMenu,
          child: TooltipVisibility(
            visible: !showLabel && onOpenMenu == null,
            child: Tooltip(
              message: item.label,
              excludeFromSemantics: true,
              child: ExcludeSemantics(
                child: FocusableActionDetector(
                  shortcuts: const <ShortcutActivator, Intent>{
                    SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
                    SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
                  },
                  actions: <Type, Action<Intent>>{
                    ActivateIntent: CallbackAction<ActivateIntent>(
                      onInvoke: (_) {
                        onTap();
                        return null;
                      },
                    ),
                  },
                  child: GestureDetector(
                    key: targetKey,
                    behavior: HitTestBehavior.opaque,
                    onTap: onTap,
                    child: Center(
                      child: showLabel
                          ? Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                glyph,
                                const SizedBox(height: 2),
                                GfText(
                                  item.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: typography.label.copyWith(
                                    fontSize: 10.5,
                                    height: 1.15,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: fg,
                                  ),
                                ),
                              ],
                            )
                          : glyph,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
