part of 'gf_dock_menu.dart';

/// All finger and destination geometry stays in window coordinates, including
/// when a dev status strip moves the root overlay below the top of the window.
class _MagnifierLayout {
  _MagnifierLayout(_DockMenu menu, this.window, MediaQueryData media)
    : vertical = menu.placement == GfDockMenuPlacement.beside,
      dock = menu.dock.outerRect,
      targets = menu.targets {
    final bottom =
        window.bottom - math.max(media.padding.bottom, media.viewInsets.bottom);
    if (vertical) {
      // The free column can end at a system obstruction rather than the edge
      // of the display. Keep the last target anchored in the thumb's reach.
      final top = math.max(
        menu.expansionTop ?? 0,
        window.top + media.padding.top,
      );
      final end = math.min(math.max(bottom, dock.bottom), dock.bottom + 8);
      final width = math.min(window.width, math.max(dock.width + 12, 74.0));
      final height = math.min(
        end - top,
        math.max(dock.height, 76.0 + (targets.length - 1) * 58),
      );
      final left = (dock.center.dx - width / 2).clamp(
        window.left,
        window.right - width,
      );
      // A tall rail already fits its labels. Any unused expansion below it
      // must not shift the capsule down and expose the resting top edge.
      final start = math.max(top, math.min(end - height, dock.top));
      frame = Rect.fromLTWH(left, start, width, height);
    } else {
      final width = math.min(window.width, dock.width + 20);
      final height = math.max(76.0, dock.height + 12);
      final end = math.min(math.max(bottom, dock.bottom), dock.bottom + 6);
      final left = (dock.center.dx - width / 2).clamp(
        window.left,
        window.right - width,
      );
      frame = Rect.fromLTWH(left, end - height, width, height);
    }
  }

  final bool vertical;
  final Rect dock;
  final Rect window;
  final List<GfDockMenuTarget> targets;
  late final Rect frame;

  // Large, scrollable rails can have nonuniform or partially visible slots.
  // Preserve those centers instead of spacing them by the number mounted.
  Offset center(GfDockMenuTarget target) {
    if (!vertical) {
      return Offset(target.bounds.center.dx, frame.center.dy);
    }
    if (targets.length == 1 || dock.height >= frame.height) {
      return Offset(frame.center.dx, target.bounds.center.dy);
    }
    return Offset(
      frame.center.dx,
      frame.top + 38 + targets.indexOf(target) * slotHeight,
    );
  }

  double slotWidth(GfDockMenuTarget target) =>
      vertical ? frame.width : target.bounds.width;

  double get slotHeight {
    if (!vertical || targets.length < 2) return 76;
    if (dock.height >= frame.height) return dock.height / targets.length;
    return (frame.height - 76) / (targets.length - 1);
  }

  double _distance(GfDockMenuTarget target, Offset point) {
    final expanded = center(target);
    if (!vertical) return (point.dx - expanded.dx).abs();
    // Treat the path between the resting and expanded centers as one
    // continuous target. A separate hit circle around the old center would
    // briefly reselect the previous tab during a steady one-way slide.
    final resting = target.bounds.center.dy;
    final nearest = point.dy.clamp(
      math.min(resting, expanded.dy),
      math.max(resting, expanded.dy),
    );
    return (point.dy - nearest).abs();
  }

  GfDockMenuTarget? targetAt(Offset point) {
    if (!frame.contains(point)) return null;
    if (vertical &&
        dock.height >= frame.height &&
        (point.dy < targets.first.bounds.top ||
            point.dy > targets.last.bounds.bottom)) {
      return null;
    }
    return targets.reduce(
      (a, b) => _distance(a, point) <= _distance(b, point) ? a : b,
    );
  }

  bool isDeliberate(GfDockMenuTarget target, Offset point) {
    // A diagonal reach for a shortcut can graze the adjacent destination.
    final delta = point - center(target);
    return (vertical ? delta.dx : delta.dy).abs() < 22;
  }

  bool reachesContent(Offset point) => vertical
      ? (dock.center.dx < window.center.dx
            ? point.dx > frame.right
            : point.dx < frame.left)
      : point.dy < frame.top;
}

/// The capsule grows over the resting navigation. A single moving lens is
/// behind all of the labels, leaving the page itself sharp and undimmed.
class _DockMagnifier extends StatelessWidget {
  const _DockMagnifier({
    required this.layout,
    required this.focused,
    required this.animation,
    required this.reduced,
  });

  final _MagnifierLayout layout;
  final GfDockMenuTarget focused;
  final Animation<double> animation;
  final bool reduced;

  // Choose at the largest focus size, once per layout. Crossing a slot
  // boundary should not change its name midway through the animation.
  String _name(BuildContext context, GfDockMenuTarget target) {
    final compact = target.compactLabel;
    if (compact == null || compact == target.label) return target.label;
    final fullWidth = TextPainter.computeWidth(
      text: TextSpan(
        text: target.label,
        style: GfTheme.typographyOf(context).label.copyWith(fontSize: 14),
      ),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: Directionality.of(context),
      maxLines: 1,
    );
    return fullWidth + _labelPadding.horizontal <= layout.slotWidth(target)
        ? target.label
        : compact;
  }

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final duration = reduced ? Duration.zero : GfMotion.press;
    final vertical = layout.vertical;
    final origin = layout.window.topLeft;
    final frame = layout.frame;
    final border = BorderRadius.circular(math.min(36, frame.shortestSide / 2));
    const lensSize = 76.0;
    final names = {
      for (final target in layout.targets) target: _name(context, target),
    };
    return Semantics(
      container: true,
      liveRegion: true,
      excludeSemantics: true,
      label: focused.semanticsLabel ?? focused.label,
      child: AbsorbPointer(
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            final t = GfMotion.enterCurve.transform(animation.value);
            final body = Rect.lerp(layout.dock, frame, t)!.shift(-origin);
            Offset position(GfDockMenuTarget target) =>
                Offset.lerp(target.bounds.center, layout.center(target), t)! -
                origin -
                body.topLeft;
            return Stack(
              children: [
                Positioned.fromRect(
                  rect: body,
                  child: Stack(
                    key: const ValueKey('gf-dock-magnifier'),
                    fit: StackFit.expand,
                    clipBehavior: Clip.none,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.base100,
                          borderRadius: border,
                          border: Border.all(
                            color: colors.separator,
                            width: gfPhysicalHairline(context),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: colors.isDark ? 0.32 : 0.10,
                              ),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                      ),
                      AnimatedPositioned.fromRect(
                        duration: duration,
                        curve: GfMotion.enterCurve,
                        rect: Rect.fromCenter(
                          center: position(focused),
                          width: vertical
                              ? lensSize
                              : math.min(lensSize, focused.bounds.width + 10),
                          height: lensSize,
                        ),
                        child: Opacity(
                          opacity: t,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.base100,
                              borderRadius: BorderRadius.circular(lensSize / 2),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: colors.isDark ? 0.30 : 0.12,
                                  ),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: GfGlassLens(
                              axis: vertical ? Axis.vertical : Axis.horizontal,
                              lifted: true,
                              magnifyScale: 1,
                              liftedColor: colors.primary.withValues(
                                alpha: colors.isDark ? 0.22 : 0.06,
                              ),
                            ),
                          ),
                        ),
                      ),
                      for (final target in layout.targets)
                        Positioned.fromRect(
                          rect: Rect.fromCenter(
                            center: position(target),
                            width: layout.slotWidth(target),
                            height: lensSize,
                          ),
                          child: _MagnifiedDestination(
                            target: target,
                            label: names[target]!,
                            focused: target == focused,
                            duration: duration,
                            progress: t,
                            slotHeight: layout.slotHeight,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

const _labelPadding = EdgeInsets.symmetric(horizontal: 3);

class _MagnifiedDestination extends StatelessWidget {
  const _MagnifiedDestination({
    required this.target,
    required this.label,
    required this.focused,
    required this.duration,
    required this.progress,
    required this.slotHeight,
  });

  final GfDockMenuTarget target;
  final String label;
  final bool focused;
  final Duration duration;
  final double progress;
  final double slotHeight;

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    // Keep the committed selection visible while the lens tracks the finger.
    final active = focused || target.selected;
    final color = active ? colors.primary : colors.baseContent;
    return TweenAnimationBuilder<double>(
      duration: duration,
      curve: GfMotion.enterCurve,
      tween: Tween(end: focused ? 1 : 0),
      builder: (context, focus, _) {
        final size = 24 + 12 * focus * progress;
        // Leave room for a neighboring unread badge. Scale the whole group
        // down only if the enlarged system label outgrows this physical slot.
        final extent = (slotHeight - 13 + focus * 13).clamp(38.0, 76.0);
        final content = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GfBadgedGlyph(
              visible: target.badge,
              count: target.badgeCount,
              size: size,
              maxTrailingExtent: 30,
              glyph: GfSymbol(
                active ? target.symbol : target.restingSymbol ?? target.symbol,
                size: size,
                color: color,
              ),
            ),
            SizedBox(height: 3 * progress),
            ClipRect(
              child: Align(
                heightFactor: progress,
                child: Opacity(
                  opacity: progress,
                  child: Padding(
                    padding: _labelPadding,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        softWrap: false,
                        style: GfTheme.typographyOf(context).label.copyWith(
                          color: color,
                          fontSize: 13 + focus,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
        return LayoutBuilder(
          builder: (context, bounds) => Center(
            key: focused ? const ValueKey('gf-dock-menu-preview') : null,
            child: SizedBox(
              height: extent,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(width: bounds.maxWidth, child: content),
              ),
            ),
          ),
        );
      },
    );
  }
}
