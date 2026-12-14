import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../layout/foldable_layout_metrics.dart';
import '../theme/gf_theme.dart';
import 'atoms/gf_badged_glyph.dart';
import 'gf_bottom_navigation.dart';
import 'gf_dock_menu.dart';
import 'gf_glass_icon_button.dart';
import 'gf_symbol.dart';
import 'surfaces/gf_glass_lens.dart';
import 'surfaces/gf_glass_surface.dart';

/// Vertical floating Liquid Glass thumb rail for `DuoInnerLandscape` right/left
/// ergonomic edge corridors (replacing plain `TextButton`s in side-pocket nav).
///
/// - Vertical `56dp`-wide full-capsule [GfGlassSurface.regular] with interactive
///   vertical [GfGlassLens] drag/scrub, tap spring micro-dip, and
///   [HapticFeedback.selectionClick].
/// - Optional detached top circular [GfGlassIconButton] action slot (for `...`
///   or contextual actions seated below Duo's stacked radial status HUD) and
///   optional [composeAction] orb directly above the rail capsule.
/// - Mirrors cleanly across [FoldableLayoutMetrics.railEdge] (`trailing`
///   default, `leading` for left-hand preference / Split View left half).
/// - Softens opacity and disables hit testing during
///   [FoldableLayoutMetrics.isLandscapeKeyboardCrunch] while remaining visible
///   beneath the floating keyboard without causing split-view width jitter.
class GfSideThumbRail extends StatefulWidget {
  const GfSideThumbRail({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onSelected,
    this.topAction,
    this.onTopAction,
    this.topActionSymbol = 'ellipsis',
    this.topActionTooltip = 'More',
    this.topActionVariant = GfGlassVariant.regular,
    this.composeAction,
    this.metrics,
    this.edgeOverride,
    this.keyboardCrunchOverride,
    this.topClearance,
    this.outerEdgeMargin = 12.0,
    this.bottomMargin = 14.0,
    this.clarity,
    this.tier,
    this.enableHaptics = true,
  }) : assert(items.length >= 2, 'GfSideThumbRail requires at least 2 items');

  static const Key capsuleKey = ValueKey<String>('gf-side-thumb-rail-capsule');
  static const Key lensKey = ValueKey<String>('gf-side-thumb-rail-lens');
  static const Key topActionKey = ValueKey<String>(
    'gf-side-thumb-rail-top-action',
  );
  static const Key composeActionKey = ValueKey<String>(
    'gf-side-thumb-rail-compose-action',
  );
  static const Key dimmerKey = ValueKey<String>('gf-side-thumb-rail-dimmer');

  static Key itemKey(int index) =>
      ValueKey<String>('gf-side-thumb-rail-item-$index');

  /// Standard vertical capsule width matching Duo's 88dp corridor.
  static const double capsuleWidth = 56.0;

  /// Touch-safe height per icon destination inside the vertical capsule.
  static const double slotExtent = 48.0;

  /// Concentric inset between outer 28dp capsule and inner lens pill.
  static const double innerInset = 4.0;

  /// Dimmed opacity applied while the floating landscape keyboard is open.
  static const double keyboardCrunchOpacity = 0.36;

  static const double _overdragSlots = 0.30;
  static const double _maxStretch = 0.24;

  final List<GfBottomNavigationItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;

  /// Optional detached circular action orb placed beneath the top radial HUD.
  final Widget? topAction;

  /// Convenience callback that creates a circular [GfGlassIconButton] in the
  /// top action slot when [topAction] is `null`.
  final VoidCallback? onTopAction;
  final String topActionSymbol;
  final String topActionTooltip;
  final GfGlassVariant topActionVariant;

  /// Optional detached primary CTA orb (e.g., Compose `+`) anchored `14dp`
  /// directly above the vertical tab capsule inside the thumb arc.
  final Widget? composeAction;

  final FoldableLayoutMetrics? metrics;
  final GfVerticalBarEdge? edgeOverride;
  final bool? keyboardCrunchOverride;

  /// Vertical top clearance above [topAction] (defaults to status-bar / HUD
  /// clearance).
  final double? topClearance;

  /// Outer screen-edge buffer (`>= 10-12dp`) preventing accidental edge swipes.
  final double outerEdgeMargin;
  final double bottomMargin;

  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;
  final bool enableHaptics;

  @override
  State<GfSideThumbRail> createState() => _GfSideThumbRailState();
}

class _GfSideThumbRailState extends State<GfSideThumbRail>
    with TickerProviderStateMixin {
  final GlobalKey _capsuleSurfaceKey = GlobalKey();
  final List<GlobalKey> _itemKeys = <GlobalKey>[];

  late final AnimationController _slotController;
  late final AnimationController _liftController;
  late final AnimationController _tapScaleController;
  late final ValueNotifier<double> _liftNotifier;

  double _stretch = 0.0;
  bool _dragging = false;
  int _lastHapticSlot = 0;
  int? _pressedIndex;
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
    _tapScaleController = AnimationController.unbounded(
      vsync: this,
      value: 0.0,
    );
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
  void didUpdateWidget(GfSideThumbRail oldWidget) {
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
    _tapScaleController.dispose();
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

  void _pulseTapScale(int index) {
    if (!_usesFluidMotion(context)) return;
    setState(() => _pressedIndex = index);
    _tapScaleController.value = 1.0;
    _tapScaleController
        .animateWith(
          SpringSimulation(
            SpringDescription.withDampingRatio(
              mass: 1.0,
              stiffness: 340.0,
              ratio: 0.78,
            ),
            1.0,
            0.0,
            0.0,
          ),
        )
        .then((_) {
          if (mounted && _pressedIndex == index) {
            setState(() => _pressedIndex = null);
          }
        });
  }

  double _rubberBandSlot(double rawSlot) {
    final double maxIndex = (widget.items.length - 1).toDouble();
    if (rawSlot < 0.0) {
      final double excess = -rawSlot;
      return -(GfSideThumbRail._overdragSlots *
          (1.0 - math.exp(-excess * 2.0)));
    }
    if (rawSlot > maxIndex) {
      final double excess = rawSlot - maxIndex;
      return maxIndex +
          GfSideThumbRail._overdragSlots * (1.0 - math.exp(-excess * 2.0));
    }
    return rawSlot;
  }

  double _slotFromLocalDy(double localDy) {
    final double raw =
        (localDy -
            GfSideThumbRail.innerInset -
            GfSideThumbRail.slotExtent * 0.5) /
        GfSideThumbRail.slotExtent;
    return _rubberBandSlot(raw);
  }

  void _handleDragStart(DragStartDetails details) {
    _dragging = true;
    _slotController.stop();
    final double slot = _slotFromLocalDy(details.localPosition.dy);
    _slotController.value = slot;
    final int hovered = slot.round().clamp(0, widget.items.length - 1);
    if (hovered != _lastHapticSlot) {
      _lastHapticSlot = hovered;
      if (widget.enableHaptics) HapticFeedback.selectionClick();
    }
    _animateLiftTo(1.0);
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (!_dragging) return;
    final double slot = _slotFromLocalDy(details.localPosition.dy);
    final double deltaSlots = details.delta.dy / GfSideThumbRail.slotExtent;
    final double nextStretch = (deltaSlots * 0.65).clamp(
      -GfSideThumbRail._maxStretch,
      GfSideThumbRail._maxStretch,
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

  void _handleDragEnd(DragEndDetails details) {
    if (!_dragging) return;
    _dragging = false;
    final double slotVelocity =
        (details.primaryVelocity ?? 0.0) / GfSideThumbRail.slotExtent;
    final double projected = _slotController.value + slotVelocity * 0.08;
    final int target = projected.round().clamp(0, widget.items.length - 1);
    _lastHapticSlot = target;
    _stretch = 0.0;
    _animateLiftTo(0.0);
    _animateSlotTo(
      target.toDouble(),
      velocity: slotVelocity.clamp(-12.0, 12.0),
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
    _pulseTapScale(index);
    _animateSlotTo(index.toDouble());
    widget.onSelected(index);
  }

  void _openItemMenu(int index, bool fromSemantics) {
    if (_openMenuHandle != null) return;
    final surface = _capsuleSurfaceKey.currentContext?.findRenderObject();
    if (surface is! RenderBox) return;
    final frame = context.findRenderObject()! as RenderBox;
    final metrics = widget.metrics ?? FoldableLayoutMetrics.of(context);
    final edge = widget.edgeOverride ?? metrics.railEdge;
    final GfDockMenuHandle handle = _openMenuHandle = showGfTabMenu(
      context,
      items: widget.items,
      magnify: !fromSemantics,
      index: index,
      currentIndex: widget.currentIndex,
      onSelected: widget.onSelected,
      enableHaptics: widget.enableHaptics,
      reduceMotion: !_usesFluidMotion(context),
      boundsOf: (i) {
        final slot =
            _keyForItem(i).currentContext!.findRenderObject()! as RenderBox;
        return slot.localToGlobal(Offset.zero) & slot.size;
      },
      dock: RRect.fromRectAndRadius(
        surface.localToGlobal(Offset.zero) & surface.size,
        const Radius.circular(GfSideThumbRail.capsuleWidth / 2),
      ),
      placement: GfDockMenuPlacement.beside,
      expansionTop:
          frame.localToGlobal(Offset.zero).dy +
          _resolveTopClearance(context, metrics, edge),
    );
    handle.closed.whenComplete(() {
      if (identical(_openMenuHandle, handle)) _openMenuHandle = null;
    });
  }

  double _resolveTopClearance(
    BuildContext context,
    FoldableLayoutMetrics metrics,
    GfVerticalBarEdge edge,
  ) {
    if (widget.topClearance != null) return widget.topClearance!;
    double clearance = MediaQuery.paddingOf(context).top + GfSpace.md;
    for (final Rect rect in metrics.occlusionRects) {
      final bool matchesEdge = edge == GfVerticalBarEdge.trailing
          ? rect.right >= metrics.size.width - 120.0
          : rect.left <= 120.0;
      if (matchesEdge &&
          rect.top < 200.0 &&
          rect.bottom + GfSpace.sm > clearance) {
        clearance = rect.bottom + GfSpace.sm;
      }
    }
    return clearance;
  }

  @override
  Widget build(BuildContext context) {
    final FoldableLayoutMetrics effectiveMetrics =
        widget.metrics ?? FoldableLayoutMetrics.of(context);
    final GfVerticalBarEdge edge =
        widget.edgeOverride ?? effectiveMetrics.railEdge;
    final bool isKeyboardCrunch =
        widget.keyboardCrunchOverride ??
        effectiveMetrics.isLandscapeKeyboardCrunch(context);
    final bool fluidMotion = _usesFluidMotion(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final double capsuleHeight =
        widget.items.length * GfSideThumbRail.slotExtent +
        GfSideThumbRail.innerInset * 2;
    const double outerRadius = GfSideThumbRail.capsuleWidth / 2;
    final double innerRadius = GfRadius.concentric(
      outerRadius,
      GfSideThumbRail.innerInset,
    );
    final double topPad = _resolveTopClearance(context, effectiveMetrics, edge);
    final double bottomPad = math.max(
      MediaQuery.paddingOf(context).bottom,
      widget.bottomMargin,
    );

    final Widget? builtTopAction =
        widget.topAction ??
        (widget.onTopAction != null
            ? GfGlassIconButton(
                symbol: widget.topActionSymbol,
                tooltip: widget.topActionTooltip,
                onPressed: widget.onTopAction,
                variant: widget.topActionVariant,
                size: 44.0,
                clarity: widget.clarity,
                tier: widget.tier,
                enableHaptics: widget.enableHaptics,
              )
            : null);

    final Widget railCapsule = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: _handleDragStart,
      onVerticalDragUpdate: _handleDragUpdate,
      onVerticalDragEnd: _handleDragEnd,
      onVerticalDragCancel: _handleDragCancel,
      child: SizedBox(
        key: GfSideThumbRail.capsuleKey,
        width: GfSideThumbRail.capsuleWidth,
        height: capsuleHeight,
        child: Stack(
          key: _capsuleSurfaceKey,
          clipBehavior: Clip.none,
          children: <Widget>[
            Positioned.fill(
              child: GfGlassSurface.regular(
                shape: GfGlassShape.capsule,
                borderRadius: BorderRadius.circular(outerRadius),
                clarity: widget.clarity,
                tier: widget.tier,
                child: const SizedBox.expand(),
              ),
            ),
            AnimatedBuilder(
              animation: _slotController,
              builder: (BuildContext context, Widget? child) {
                final double top =
                    GfSideThumbRail.innerInset +
                    _slotController.value * GfSideThumbRail.slotExtent;
                return Positioned(
                  left: GfSideThumbRail.innerInset,
                  top: top,
                  width:
                      GfSideThumbRail.capsuleWidth -
                      GfSideThumbRail.innerInset * 2,
                  height: GfSideThumbRail.slotExtent,
                  child: IgnorePointer(
                    child: GfGlassLens(
                      key: GfSideThumbRail.lensKey,
                      axis: Axis.vertical,
                      liftListenable: _liftNotifier,
                      stretch: _stretch,
                      borderRadius: BorderRadius.circular(innerRadius),
                      clarity: widget.clarity,
                      tier: widget.tier,
                    ),
                  ),
                );
              },
            ),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: GfSideThumbRail.innerInset,
                ),
                child: AnimatedBuilder(
                  animation: Listenable.merge(<Listenable>[
                    _slotController,
                    _tapScaleController,
                  ]),
                  builder: (BuildContext context, Widget? _) {
                    final int activeVisual = _dragging
                        ? _slotController.value.round().clamp(
                            0,
                            widget.items.length - 1,
                          )
                        : _clampedIndex;
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        for (int i = 0; i < widget.items.length; i++)
                          SizedBox(
                            height: GfSideThumbRail.slotExtent,
                            width: GfSideThumbRail.capsuleWidth,
                            child: _SideRailDestinationButton(
                              key: GfSideThumbRail.itemKey(i),
                              targetKey: _keyForItem(i),
                              item: widget.items[i],
                              selected: activeVisual == i,
                              scale: _pressedIndex == i && fluidMotion
                                  ? 1.0 - 0.06 * _tapScaleController.value
                                  : 1.0,
                              colors: colors,
                              onTap: () => _handleTap(i),
                              onOpenMenu: (semantics) =>
                                  _openItemMenu(i, semantics),
                              onMoveMenu: (Offset p) =>
                                  _openMenuHandle?.track(p),
                              onReleaseMenu: (Offset p) =>
                                  _openMenuHandle?.release(p),
                              onCancelMenu: () => _openMenuHandle?.cancel(),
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
    );

    final Alignment horizontalAlignment = edge == GfVerticalBarEdge.leading
        ? Alignment.centerLeft
        : Alignment.centerRight;
    final EdgeInsets edgePadding = edge == GfVerticalBarEdge.leading
        ? EdgeInsets.only(
            left: widget.outerEdgeMargin,
            top: topPad,
            bottom: bottomPad,
          )
        : EdgeInsets.only(
            right: widget.outerEdgeMargin,
            top: topPad,
            bottom: bottomPad,
          );

    return Align(
      alignment: horizontalAlignment,
      child: Padding(
        padding: edgePadding,
        child: SizedBox(
          width: GfSideThumbRail.capsuleWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              if (builtTopAction != null)
                KeyedSubtree(
                  key: GfSideThumbRail.topActionKey,
                  child: builtTopAction,
                ),
              const Spacer(),
              IgnorePointer(
                ignoring: isKeyboardCrunch,
                child: AnimatedOpacity(
                  key: GfSideThumbRail.dimmerKey,
                  opacity: isKeyboardCrunch
                      ? GfSideThumbRail.keyboardCrunchOpacity
                      : 1.0,
                  duration: fluidMotion
                      ? const Duration(milliseconds: 180)
                      : Duration.zero,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (widget.composeAction != null) ...<Widget>[
                        KeyedSubtree(
                          key: GfSideThumbRail.composeActionKey,
                          child: widget.composeAction!,
                        ),
                        const SizedBox(height: 14),
                      ],
                      railCapsule,
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SideRailDestinationButton extends StatelessWidget {
  const _SideRailDestinationButton({
    super.key,
    required this.targetKey,
    required this.item,
    required this.selected,
    required this.scale,
    required this.colors,
    required this.onTap,
    required this.onOpenMenu,
    required this.onMoveMenu,
    required this.onReleaseMenu,
    required this.onCancelMenu,
  });

  final GlobalKey targetKey;
  final GfBottomNavigationItem item;
  final bool selected;
  final double scale;
  final GfColors colors;
  final VoidCallback onTap;
  final ValueChanged<bool> onOpenMenu;
  final ValueChanged<Offset> onMoveMenu;
  final ValueChanged<Offset> onReleaseMenu;
  final VoidCallback onCancelMenu;

  @override
  Widget build(BuildContext context) {
    final Color fg = selected ? colors.primary : colors.iconMuted;
    Widget glyph = GfBadgedGlyph(
      size: 24.0,
      maxTrailingExtent:
          GfSideThumbRail.capsuleWidth / 2 - GfSideThumbRail.innerInset,
      visible: item.badge,
      count: item.badgeCount,
      glyph: GfSymbol(
        selected ? item.selectedSymbol : item.symbol,
        size: 24.0,
        color: fg,
      ),
    );
    if (scale != 1.0) {
      glyph = Transform.scale(scale: scale, child: glyph);
    }

    return MergeSemantics(
      child: Semantics(
        label: item.semanticsLabel,
        button: true,
        enabled: true,
        selected: selected,
        onTap: onTap,
        onLongPress: item.menu == null ? null : () => onOpenMenu(true),
        hint: item.menuHint,
        child: GfDockMenuPress(
          enabled: true,
          onOpen: () => onOpenMenu(false),
          onMove: onMoveMenu,
          onRelease: onReleaseMenu,
          onCancel: onCancelMenu,
          child: TooltipVisibility(
            visible: item.menu == null,
            child: Tooltip(
              message: item.label,
              triggerMode: TooltipTriggerMode.manual,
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
                    child: Center(child: glyph),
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
